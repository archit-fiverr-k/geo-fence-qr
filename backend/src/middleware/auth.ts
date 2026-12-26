import { NextFunction, Request, Response } from 'express';
import jwt from 'jsonwebtoken';
import { env } from '../config/env';
import { query } from '../config/db';
import { sendError } from '../utils/http';

export type AppRole = 'STUDENT' | 'PROFESSOR';
/** Where a session was opened. Each channel has its own token version, so a laptop never signs out a phone. */
export type Channel = 'app' | 'web';

export const WEB_COOKIE = 'att_session';
export const WEB_SESSION_MS = 12 * 60 * 60 * 1000;

export interface AuthUser {
  id: string;
  email: string;
  fullName: string;
  role: AppRole;
  studentId: string | null;
  professorId: string | null;
  departmentId: string | null;
  isHod: boolean;
  mustChangePassword: boolean;
  channel: Channel;
}

declare global {
  namespace Express {
    interface Request {
      user?: AuthUser;
    }
  }
}

interface TokenClaims {
  sub: string;
  tv: number;
  role: AppRole;
  /** Absent on phone tokens. */
  ch?: 'web';
}

/** Maps database roles onto the two roles the system supports. */
export function toAppRole(dbRole: string): AppRole | null {
  if (dbRole === 'STUDENT') return 'STUDENT';
  if (dbRole === 'FACULTY' || dbRole === 'PROFESSOR') return 'PROFESSOR';
  return null;
}

export function signAccessToken(userId: string, tokenVersion: number, role: AppRole, channel: Channel = 'app'): string {
  return jwt.sign({ tv: tokenVersion, role, ...(channel === 'web' ? { ch: 'web' } : {}) }, env.jwtSecret, {
    subject: userId,
    algorithm: 'HS256',
    issuer: env.jwtIssuer,
    audience: env.jwtAudience,
    expiresIn: channel === 'web' ? WEB_SESSION_MS / 1000 : (env.jwtExpiresIn as jwt.SignOptions['expiresIn']),
  });
}

export function setWebCookie(res: Response, token: string): void {
  res.cookie(WEB_COOKIE, token, {
    httpOnly: true,
    secure: env.isProduction,
    sameSite: 'strict',
    path: '/api',
    maxAge: WEB_SESSION_MS,
  });
}

export function clearWebCookie(res: Response): void {
  res.clearCookie(WEB_COOKIE, { httpOnly: true, secure: env.isProduction, sameSite: 'strict', path: '/api' });
}

export async function loadAuthUser(userId: string, channel: Channel = 'app'): Promise<(AuthUser & { tokenVersion: number }) | null> {
  const res = await query(
    `SELECT u.id, u.email, u.full_name, u.role::text AS role, u.status::text AS status,
            COALESCE(u.is_active, true) AS is_active, 
            CASE WHEN $2 = 'web' THEN u.web_token_version ELSE u.token_version END AS token_version,
            u.must_change_password, s.id AS student_id, p.id::text AS professor_id,
            COALESCE(p.department_id, s.department_id) AS department_id, COALESCE(p.is_hod, false) AS is_hod
       FROM users u
       LEFT JOIN students s ON s.user_id = u.id
       LEFT JOIN professors p ON p.user_id = u.id
      WHERE u.id = $1`,
    [userId, channel],
  );
  const row = res.rows[0];
  if (!row || !row.is_active || row.status !== 'ACTIVE') return null;
  const role = toAppRole(row.role);
  if (!role) return null;
  if (role === 'STUDENT' && !row.student_id) return null;
  if (role === 'PROFESSOR' && !row.professor_id) return null;
  return {
    id: row.id,
    email: row.email,
    fullName: row.full_name,
    role,
    studentId: row.student_id,
    professorId: row.professor_id,
    departmentId: row.department_id,
    isHod: role === 'PROFESSOR' && row.is_hod && !!row.department_id,
    mustChangePassword: row.must_change_password,
    channel,
    tokenVersion: row.token_version,
  };
}

export function readCookie(req: Request, name: string): string | null {
  for (const part of (req.headers.cookie ?? '').split(';')) {
    const i = part.indexOf('=');
    if (i > 0 && part.slice(0, i).trim() === name) return part.slice(i + 1).trim() || null;
  }
  return null;
}

export const hasPortalHeader = (req: Request) => req.headers['x-attendence-portal'] === '1';

/**
 * Verifies the JWT and re-checks the user in the database on every request, so
 * deactivated accounts, logouts and logins on another device take effect at once.
 */
const authenticate = (allowTemporaryPassword: boolean) => (req: Request, res: Response, next: NextFunction): void => {
  const header = req.headers.authorization;
  const bearer = header && header.startsWith('Bearer ') ? header.slice(7).trim() : null;
  const token = bearer ?? readCookie(req, WEB_COOKIE);
  const channel: Channel = bearer ? 'app' : 'web';
  if (!token) {
    sendError(res, 401, 'AUTH_REQUIRED', 'Authentication required');
    return;
  }

  // Browsers attach the cookie by themselves, so changes also need a header another site cannot send.
  if (channel === 'web' && req.method !== 'GET' && !hasPortalHeader(req)) {
    sendError(res, 403, 'CSRF_REJECTED', 'This request did not come from the attendance website.');
    return;
  }

  let claims: TokenClaims;
  try {
    claims = jwt.verify(token, env.jwtSecret, {
      algorithms: ['HS256'],
      issuer: env.jwtIssuer,
      audience: env.jwtAudience,
    }) as unknown as TokenClaims;
  } catch {
    sendError(res, 401, 'TOKEN_INVALID', 'Your session has expired. Please log in again.');
    return;
  }

  // A web token only works as a cookie and a phone token only as a bearer header.
  if ((claims.ch ?? 'app') !== channel) {
    sendError(res, 401, 'TOKEN_INVALID', 'Your session has expired. Please log in again.');
    return;
  }

  loadAuthUser(claims.sub, channel)
    .then((user) => {
      if (!user || user.tokenVersion !== claims.tv) {
        sendError(res, 401, 'SESSION_REVOKED', 'Your session is no longer valid. Please log in again.');
        return;
      }
      const { tokenVersion: _tv, ...authUser } = user;
      if (authUser.mustChangePassword && !allowTemporaryPassword) {
        sendError(res, 403, 'PASSWORD_CHANGE_REQUIRED', 'Choose a new password before you continue.');
        return;
      }
      req.user = authUser;
      next();
    })
    .catch(next);
};

export const authenticateToken = authenticate(false);
/** For the few routes someone with a temporary password may still use. */
export const authenticateAllowingTemporaryPassword = authenticate(true);

export const requireHod = (req: Request, res: Response, next: NextFunction): void => {
  if (!req.user?.isHod) {
    sendError(res, 403, 'FORBIDDEN', 'Only the head of department can do this.');
    return;
  }
  next();
};

/** Refuses browser sessions, for actions that only make sense on a phone. */
export const requireApp = (req: Request, res: Response, next: NextFunction): void => {
  if (req.user?.channel !== 'app') {
    sendError(res, 403, 'APP_ONLY', 'Use the Attendence app on your phone for this.');
    return;
  }
  next();
};

export const requireRole =
  (...roles: AppRole[]) =>
  (req: Request, res: Response, next: NextFunction): void => {
    if (!req.user) {
      sendError(res, 401, 'AUTH_REQUIRED', 'Authentication required');
      return;
    }
    if (!roles.includes(req.user.role)) {
      sendError(res, 403, 'FORBIDDEN', 'You do not have access to this resource');
      return;
    }
    next();
  };
