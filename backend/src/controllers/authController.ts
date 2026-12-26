import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { env } from '../config/env';
import { query } from '../config/db';
import {
  AuthUser,
  Channel,
  clearWebCookie,
  hasPortalHeader,
  loadAuthUser,
  setWebCookie,
  signAccessToken,
  toAppRole,
} from '../middleware/auth';
import { passwordSchema } from '../utils/passwords';
import { AppError, parse } from '../utils/http';

// Used to keep response time constant when the account does not exist.
const DUMMY_HASH = bcrypt.hashSync('timing-equalizer-not-a-real-password', 10);

const loginSchema = z.object({
  identifier: z.string().trim().min(3).max(254),
  password: z.string().min(1).max(128),
});

async function buildProfile(user: AuthUser) {
  const base = { id: user.id, email: user.email, fullName: user.fullName, role: user.role, isHod: user.isHod, mustChangePassword: user.mustChangePassword };

  if (user.role === 'STUDENT') {
    const r = await query(
      `SELECT s.id AS student_id, COALESCE(s.roll_number, s.student_id_number) AS roll_number,
              s.year, s.section, d.name AS department_name
         FROM students s LEFT JOIN departments d ON d.id = s.department_id
        WHERE s.id = $1`,
      [user.studentId],
    );
    const s = r.rows[0] ?? {};
    return {
      ...base,
      universityId: s.roll_number ?? user.email,
      student_id: s.student_id,
      roll_number: s.roll_number,
      year_name: s.year,
      section_name: s.section,
      department_name: s.department_name,
    };
  }

  const r = await query(
    `SELECT p.id::text AS professor_id, p.employee_id, d.name AS department_name
       FROM professors p LEFT JOIN departments d ON d.id = p.department_id
      WHERE p.id = $1`,
    [user.professorId],
  );
  const p = r.rows[0] ?? {};
  return {
    ...base,
    universityId: p.employee_id ?? user.email,
    professor_id: p.professor_id,
    employee_id: p.employee_id,
    department_name: p.department_name,
  };
}

const INVALID = new AppError(401, 'INVALID_CREDENTIALS', 'Invalid email/ID or password');

/** Someone who registered but has no account yet: say where their request stands, but only for the right password. */
async function checkRegistration(identifier: string, password: string): Promise<void> {
  const r = await query(
    `SELECT password_hash, status, reject_reason FROM student_registrations
      WHERE LOWER(email) = LOWER($1) OR LOWER(roll_number) = LOWER($1)
      ORDER BY created_at DESC LIMIT 1`,
    [identifier],
  );
  const reg = r.rows[0];
  const ok = await bcrypt.compare(password, reg?.password_hash ?? DUMMY_HASH);
  // The latest request decides; an approved one means the account's sign-in name has since changed.
  if (!reg || !ok || reg.status === 'APPROVED') throw INVALID;
  if (reg.status === 'PENDING') {
    throw new AppError(403, 'REGISTRATION_PENDING', 'Your registration is waiting for your head of department to approve it.');
  }
  throw new AppError(
    403,
    'REGISTRATION_REJECTED',
    `Your registration was not approved${reg.reject_reason ? `: ${reg.reject_reason}` : '.'} You can register again with the right details.`,
  );
}

const signIn = (channel: Channel) => async (req: Request, res: Response): Promise<void> => {
  if (channel === 'web' && !hasPortalHeader(req)) {
    throw new AppError(403, 'CSRF_REJECTED', 'This request did not come from the attendance website.');
  }
  const { identifier, password } = parse(loginSchema, req.body);

  // Users may sign in with email, student roll/ID number, or professor employee ID.
  const found = await query(
    `SELECT u.id, u.password_hash, u.role::text AS role, u.status::text AS status,
            COALESCE(u.is_active, true) AS is_active, u.must_change_password,
            (u.locked_until IS NOT NULL AND u.locked_until > now()) AS is_locked
       FROM users u
      WHERE LOWER(u.email) = LOWER($1)
         OR u.id IN (
              SELECT user_id FROM students
               WHERE LOWER(student_id_number) = LOWER($1) OR LOWER(roll_number) = LOWER($1)
              UNION
              SELECT user_id FROM professors WHERE LOWER(employee_id) = LOWER($1)
            )
      LIMIT 2`,
    [identifier],
  );

  // Zero or ambiguous matches: spend the same bcrypt time, then fail generically.
  if (found.rows.length === 0) {
    await checkRegistration(identifier, password);
  }
  if (found.rows.length !== 1) {
    await bcrypt.compare(password, DUMMY_HASH);
    throw INVALID;
  }
  const row = found.rows[0];

  if (row.is_locked) {
    await bcrypt.compare(password, DUMMY_HASH);
    throw new AppError(429, 'ACCOUNT_LOCKED', `Too many failed attempts. Try again in ${env.lockoutMinutes} minutes.`);
  }

  const ok = row.password_hash ? await bcrypt.compare(password, row.password_hash) : false;
  if (!ok) {
    await query(
      `UPDATE users
          SET failed_login_attempts = failed_login_attempts + 1,
              locked_until = CASE WHEN failed_login_attempts + 1 >= $2
                                  THEN now() + make_interval(mins => $3) ELSE locked_until END
        WHERE id = $1`,
      [row.id, env.maxFailedLogins, env.lockoutMinutes],
    );
    throw INVALID;
  }

  // Password is correct: only now reveal account-state problems.
  if (!row.is_active || row.status !== 'ACTIVE') {
    throw new AppError(403, 'ACCOUNT_DISABLED', 'This account is disabled. Please contact administration.');
  }
  const role = toAppRole(row.role);
  if (!role) {
    throw new AppError(403, 'ROLE_NOT_SUPPORTED', 'This account type cannot sign in here.');
  }

  if (channel === 'app' && row.must_change_password) {
    throw new AppError(
      403,
      'PASSWORD_CHANGE_REQUIRED',
      'This is a temporary password. Sign in on the attendance website to choose your own, then use it here.',
    );
  }

  // Bumping the version signs out other sessions of the same kind: phones for the app, browsers for the web.
  const versionColumn = channel === 'web' ? 'web_token_version' : 'token_version';
  const updated = await query(
    `UPDATE users
        SET failed_login_attempts = 0, locked_until = NULL, last_login_at = now(),
            ${versionColumn} = ${versionColumn} + 1
      WHERE id = $1
      RETURNING ${versionColumn} AS version`,
    [row.id],
  );

  const user = await loadAuthUser(row.id, channel);
  if (!user) {
    throw new AppError(403, 'PROFILE_INCOMPLETE', 'Your account profile is incomplete. Please contact administration.');
  }

  const token = signAccessToken(user.id, updated.rows[0].version, role, channel);
  const profile = await buildProfile(user);
  if (channel === 'web') {
    setWebCookie(res, token);
    res.json({ success: true, user: profile });
    return;
  }
  res.json({ success: true, token, user: profile });
};

export const login = signIn('app');
export const webLogin = signIn('web');

const changePasswordSchema = z.object({ currentPassword: z.string().min(1).max(128), newPassword: passwordSchema });

/** Changes the password and signs out every other session. */
export const changePassword = async (req: Request, res: Response): Promise<void> => {
  const { currentPassword, newPassword } = parse(changePasswordSchema, req.body);
  const user = req.user!;
  const r = await query(`SELECT password_hash FROM users WHERE id = $1`, [user.id]);
  if (!(await bcrypt.compare(currentPassword, r.rows[0]?.password_hash ?? DUMMY_HASH))) {
    throw new AppError(400, 'WRONG_PASSWORD', 'Your current password is not right.');
  }
  if (currentPassword === newPassword) {
    throw new AppError(400, 'SAME_PASSWORD', 'Choose a password different from the current one.');
  }
  const updated = await query(
    `UPDATE users
        SET password_hash = $2, must_change_password = false, updated_at = now(),
            token_version = token_version + 1, web_token_version = web_token_version + 1
      WHERE id = $1
      RETURNING token_version, web_token_version`,
    [user.id, await bcrypt.hash(newPassword, 10)],
  );
  const v = updated.rows[0];
  const token = signAccessToken(user.id, user.channel === 'web' ? v.web_token_version : v.token_version, user.role, user.channel);
  if (user.channel === 'web') {
    setWebCookie(res, token);
    res.json({ success: true });
    return;
  }
  res.json({ success: true, token });
};

export const getMe = async (req: Request, res: Response): Promise<void> => {
  res.json({ success: true, user: await buildProfile(req.user!) });
};

export const logout = async (req: Request, res: Response): Promise<void> => {
  // Ends sessions of this kind only: signing out of a laptop leaves the phone signed in.
  const column = req.user!.channel === 'web' ? 'web_token_version' : 'token_version';
  await query(`UPDATE users SET ${column} = ${column} + 1 WHERE id = $1`, [req.user!.id]);
  if (req.user!.channel === 'web') clearWebCookie(res);
  res.json({ success: true, message: 'Logged out successfully' });
};
