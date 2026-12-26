import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { PoolClient } from 'pg';
import { z } from 'zod';
import { env } from '../config/env';
import { NOW_UTC, query, withTransaction } from '../config/db';
import { ACTIVE_STUDENT, ELIGIBLE, HELD, YEARS, Year, audienceLabel } from '../services/eligibility';
import { AppError, parse } from '../utils/http';
import { temporaryPassword } from '../utils/passwords';
import { emailSchema, fullNameSchema, idNumberSchema, sectionSchema, signInNameTaken, yearSchema } from '../utils/people';

/*
 * Every query here is limited to the HOD's own department, read from their
 * account and never from the request.
 */
const deptOf = (req: Request): string => req.user!.departmentId!;

const ACTIVE = `(COALESCE(u.is_active, true) AND u.status = 'ACTIVE')`;

async function audit(
  client: PoolClient,
  req: Request,
  action: string,
  entityType: string,
  entityId: string,
  metadata: Record<string, unknown> = {},
) {
  await client.query(
    `INSERT INTO audit_logs (id, performed_by_user_id, action, entity_type, entity_id, metadata, ip_address, user_agent, created_at)
     VALUES (gen_random_uuid()::text, $1, $2, $3, $4, $5, $6, $7, ${NOW_UTC})`,
    [req.user!.id, action, entityType, entityId, JSON.stringify(metadata), req.ip ?? null, (req.headers['user-agent'] ?? '').slice(0, 300)],
  );
}

export const getSummary = async (req: Request, res: Response): Promise<void> => {
  const r = await query(
    `SELECT d.name AS department,
            (SELECT COUNT(*)::int FROM student_registrations r WHERE r.department_id = d.id AND r.status = 'PENDING') AS pending
       FROM departments d WHERE d.id = $1`,
    [deptOf(req)],
  );
  res.json({ success: true, department: r.rows[0]?.department ?? null, pendingRegistrations: r.rows[0]?.pending ?? 0 });
};

// ── Registrations ───────────────────────────────────────────────────────────

const idsSchema = z.array(z.guid()).min(1).max(200);

export const getRegistrations = async (req: Request, res: Response): Promise<void> => {
  const status = parse(z.enum(['PENDING', 'REJECTED']).default('PENDING'), req.query.status);
  const r = await query(
    `SELECT id, full_name AS "fullName", email, roll_number AS "rollNumber", year, section, status,
            reject_reason AS "rejectReason", created_at AS "createdAt", reviewed_at AS "reviewedAt"
       FROM student_registrations
      WHERE department_id = $1 AND status = $2
      ORDER BY created_at ${status === 'PENDING' ? 'ASC' : 'DESC'}
      LIMIT 500`,
    [deptOf(req), status],
  );
  res.json({ success: true, registrations: r.rows });
};

/** The admission year for someone now in `year`; college years start in July. */
function admissionYear(year: Year, now = new Date()): string {
  const academicYear = now.getMonth() >= 6 ? now.getFullYear() : now.getFullYear() - 1;
  return String(academicYear - YEARS.indexOf(year));
}

async function approveOne(req: Request, id: string) {
  return withTransaction(async (client) => {
    const found = await client.query(
      `SELECT * FROM student_registrations WHERE id = $1 AND department_id = $2 FOR UPDATE`,
      [id, deptOf(req)],
    );
    const reg = found.rows[0];
    if (!reg) throw new AppError(404, 'NOT_FOUND', 'Registration not found.');
    if (reg.status !== 'PENDING') throw new AppError(409, 'ALREADY_REVIEWED', 'This registration was already handled.');
    if (await signInNameTaken(client, [reg.email, reg.roll_number])) {
      throw new AppError(409, 'ALREADY_REGISTERED', 'An account already uses this email or roll number.');
    }

    const user = await client.query(
      `INSERT INTO users (id, university_id, email, full_name, password_hash, role, status, is_active, created_at, updated_at)
       SELECT gen_random_uuid()::text, d.university_id, $2, $3, $4, 'STUDENT', 'ACTIVE', true, ${NOW_UTC}, ${NOW_UTC}
         FROM departments d WHERE d.id = $1
       RETURNING id`,
      [reg.department_id, reg.email, reg.full_name, reg.password_hash],
    );
    const year = reg.year as Year;
    const student = await client.query(
      `INSERT INTO students (id, user_id, department_id, student_id_number, roll_number, current_semester, batch_year,
                             year, section, attendance_from, created_at, updated_at)
       VALUES (gen_random_uuid()::text, $1, $2, $3::text, $3::text, $4, $5, $6, $7, (now() AT TIME ZONE $8)::date, ${NOW_UTC}, ${NOW_UTC})
       RETURNING id`,
      [user.rows[0].id, reg.department_id, reg.roll_number, YEARS.indexOf(year) * 2 + 1, admissionYear(year), year, reg.section, env.appTimezone],
    );
    await client.query(
      `UPDATE student_registrations SET status = 'APPROVED', reviewed_by = $2, reviewed_at = now() WHERE id = $1`,
      [id, req.user!.id],
    );
    await audit(client, req, 'REGISTRATION_APPROVED', 'student', student.rows[0].id, { registrationId: id });
  });
}

/** Approves each one on its own, so one bad row never blocks the rest. */
export const approveRegistrations = async (req: Request, res: Response): Promise<void> => {
  const { ids } = parse(z.object({ ids: idsSchema }), req.body);
  const failed: Array<{ id: string; message: string }> = [];
  for (const id of new Set(ids)) {
    try {
      await approveOne(req, id);
    } catch (err: any) {
      if (err instanceof AppError) failed.push({ id, message: err.message });
      // Two accounts created in the same instant: the unique index lets only one through.
      else if (err?.code === '23505') failed.push({ id, message: 'An account already uses this email or roll number.' });
      else throw err;
    }
  }
  res.json({ success: true, approved: new Set(ids).size - failed.length, failed });
};

export const rejectRegistrations = async (req: Request, res: Response): Promise<void> => {
  const { ids, reason } = parse(
    z.object({ ids: idsSchema, reason: z.string().trim().min(3, 'give a reason').max(200) }),
    req.body,
  );
  const rejected = await withTransaction(async (client) => {
    const r = await client.query(
      `UPDATE student_registrations
          SET status = 'REJECTED', reject_reason = $3, reviewed_by = $4, reviewed_at = now()
        WHERE id = ANY($1::uuid[]) AND department_id = $2 AND status = 'PENDING'
        RETURNING id`,
      [ids, deptOf(req), reason, req.user!.id],
    );
    for (const row of r.rows) await audit(client, req, 'REGISTRATION_REJECTED', 'student_registration', row.id, { reason });
    return r.rows.length;
  });
  res.json({ success: true, rejected });
};

// ── Accounts (shared by students and professors) ────────────────────────────

/** Switching an account off also ends its sessions. */
async function setActive(client: PoolClient, userId: string, active: boolean) {
  await client.query(
    `UPDATE users
        SET is_active = $2, status = (CASE WHEN $2 THEN 'ACTIVE' ELSE 'INACTIVE' END)::"UserStatus", updated_at = ${NOW_UTC},
            token_version = token_version + CASE WHEN $2 THEN 0 ELSE 1 END,
            web_token_version = web_token_version + CASE WHEN $2 THEN 0 ELSE 1 END
      WHERE id = $1`,
    [userId, active],
  );
}

async function setTemporaryPassword(client: PoolClient, userId: string): Promise<string> {
  const password = temporaryPassword();
  await client.query(
    `UPDATE users
        SET password_hash = $2, must_change_password = true, failed_login_attempts = 0, locked_until = NULL,
            token_version = token_version + 1, web_token_version = web_token_version + 1, updated_at = ${NOW_UTC}
      WHERE id = $1`,
    [userId, await bcrypt.hash(password, 10)],
  );
  return password;
}

// ── Students ────────────────────────────────────────────────────────────────

export const getStudents = async (req: Request, res: Response): Promise<void> => {
  const r = await query(
    `SELECT s.id, u.full_name AS "fullName", u.email, COALESCE(s.roll_number, s.student_id_number) AS "rollNumber",
            s.year, s.section, ${ACTIVE} AS active
       FROM students s JOIN users u ON u.id = s.user_id
      WHERE s.department_id = $1
      ORDER BY s.year, s.section, "rollNumber"
      LIMIT 5000`,
    [deptOf(req)],
  );
  res.json({ success: true, students: r.rows });
};

async function lockStudent(client: PoolClient, req: Request) {
  const r = await client.query(
    `SELECT s.id, s.user_id, s.year, s.section, COALESCE(s.roll_number, s.student_id_number) AS roll_number
       FROM students s WHERE s.id = $1 AND s.department_id = $2 FOR UPDATE`,
    [req.params.id, deptOf(req)],
  );
  if (!r.rows[0]) throw new AppError(404, 'NOT_FOUND', 'Student not found.');
  return r.rows[0];
}

const studentSchema = z.object({
  fullName: fullNameSchema,
  rollNumber: idNumberSchema,
  year: yearSchema,
  section: sectionSchema,
  active: z.boolean(),
});

export const updateStudent = async (req: Request, res: Response): Promise<void> => {
  const body = parse(studentSchema, req.body);
  await withTransaction(async (client) => {
    const before = await lockStudent(client, req);
    if (await signInNameTaken(client, [body.rollNumber], before.user_id)) {
      throw new AppError(409, 'ALREADY_REGISTERED', 'Another account already uses this roll number.');
    }
    await client.query(`UPDATE users SET full_name = $2, updated_at = ${NOW_UTC} WHERE id = $1`, [before.user_id, body.fullName]);
    await client.query(
      `UPDATE students
          SET student_id_number = $2::text, roll_number = $2::text, year = $3::varchar, section = $4, updated_at = ${NOW_UTC},
              current_semester = CASE WHEN year IS DISTINCT FROM $3::varchar THEN $5 ELSE current_semester END
        WHERE id = $1`,
      [before.id, body.rollNumber, body.year, body.section, YEARS.indexOf(body.year) * 2 + 1],
    );
    await setActive(client, before.user_id, body.active);
    await audit(client, req, 'STUDENT_UPDATED', 'student', before.id, {
      before: { rollNumber: before.roll_number, year: before.year, section: before.section },
      after: body,
    });
  });
  res.json({ success: true });
};

export const resetStudentPassword = async (req: Request, res: Response): Promise<void> => {
  const password = await withTransaction(async (client) => {
    const student = await lockStudent(client, req);
    await audit(client, req, 'PASSWORD_RESET', 'student', student.id);
    return setTemporaryPassword(client, student.user_id);
  });
  res.json({ success: true, temporaryPassword: password });
};

// ── Professors ──────────────────────────────────────────────────────────────

export const getProfessors = async (req: Request, res: Response): Promise<void> => {
  const r = await query(
    `SELECT p.id::text AS id, u.full_name AS "fullName", u.email, p.employee_id AS "employeeId", p.is_hod AS "isHod",
            ${ACTIVE} AS active,
            COALESCE((SELECT array_agg(ca.course_id) FROM course_assignments ca WHERE ca.professor_id = p.id), '{}') AS "courseIds"
       FROM professors p JOIN users u ON u.id = p.user_id
      WHERE p.department_id = $1
      ORDER BY u.full_name`,
    [deptOf(req)],
  );
  res.json({ success: true, professors: r.rows });
};

async function lockProfessor(client: PoolClient, req: Request, allowHod = false) {
  const id = parse(z.guid(), req.params.id);
  const r = await client.query(
    `SELECT id::text AS id, user_id, employee_id, is_hod FROM professors WHERE id = $1 AND department_id = $2 FOR UPDATE`,
    [id, deptOf(req)],
  );
  if (!r.rows[0]) throw new AppError(404, 'NOT_FOUND', 'Professor not found.');
  if (r.rows[0].is_hod && !allowHod) {
    throw new AppError(403, 'HOD_PROTECTED', "A head of department's account can't be changed here.");
  }
  return r.rows[0];
}

const professorSchema = z.object({ fullName: fullNameSchema, email: emailSchema, employeeId: idNumberSchema });

export const createProfessor = async (req: Request, res: Response): Promise<void> => {
  const body = parse(professorSchema, req.body);
  const taken = new AppError(409, 'ALREADY_REGISTERED', 'An account already uses this email or employee ID.');
  const result = await withTransaction(async (client) => {
    if (await signInNameTaken(client, [body.email, body.employeeId])) throw taken;
    const user = await client.query(
      `INSERT INTO users (id, university_id, email, full_name, role, status, is_active, created_at, updated_at)
       SELECT gen_random_uuid()::text, d.university_id, $2, $3, 'FACULTY', 'ACTIVE', true, ${NOW_UTC}, ${NOW_UTC}
         FROM departments d WHERE d.id = $1
       RETURNING id`,
      [deptOf(req), body.email, body.fullName],
    );
    const prof = await client.query(
      `INSERT INTO professors (user_id, employee_id, department_id) VALUES ($1, $2, $3) RETURNING id::text AS id`,
      [user.rows[0].id, body.employeeId, deptOf(req)],
    );
    await audit(client, req, 'PROFESSOR_CREATED', 'professor', prof.rows[0].id, body);
    return { id: prof.rows[0].id, password: await setTemporaryPassword(client, user.rows[0].id) };
  }).catch((err) => {
    throw err?.code === '23505' ? taken : err;
  });
  res.status(201).json({ success: true, id: result.id, temporaryPassword: result.password });
};

export const updateProfessor = async (req: Request, res: Response): Promise<void> => {
  const body = parse(z.object({ fullName: fullNameSchema, employeeId: idNumberSchema, active: z.boolean() }), req.body);
  await withTransaction(async (client) => {
    const prof = await lockProfessor(client, req);
    if (await signInNameTaken(client, [body.employeeId], prof.user_id)) {
      throw new AppError(409, 'ALREADY_REGISTERED', 'Another account already uses this employee ID.');
    }
    await client.query(`UPDATE users SET full_name = $2, updated_at = ${NOW_UTC} WHERE id = $1`, [prof.user_id, body.fullName]);
    await client.query(`UPDATE professors SET employee_id = $2, updated_at = now() WHERE id = $1`, [prof.id, body.employeeId]);
    await setActive(client, prof.user_id, body.active);
    await audit(client, req, 'PROFESSOR_UPDATED', 'professor', prof.id, { before: { employeeId: prof.employee_id }, after: body });
  });
  res.json({ success: true });
};

export const resetProfessorPassword = async (req: Request, res: Response): Promise<void> => {
  const password = await withTransaction(async (client) => {
    const prof = await lockProfessor(client, req);
    await audit(client, req, 'PASSWORD_RESET', 'professor', prof.id);
    return setTemporaryPassword(client, prof.user_id);
  });
  res.json({ success: true, temporaryPassword: password });
};

export const setProfessorSubjects = async (req: Request, res: Response): Promise<void> => {
  const { courseIds } = parse(z.object({ courseIds: z.array(z.string().min(1).max(64)).max(100) }), req.body);
  await withTransaction(async (client) => {
    const prof = await lockProfessor(client, req, true);
    // Only this department's subjects are touched; ones from other departments stay as they are.
    await client.query(
      `DELETE FROM course_assignments ca USING courses c
        WHERE c.id = ca.course_id AND c.department_id = $2 AND ca.professor_id = $1 AND NOT (ca.course_id = ANY($3))`,
      [prof.id, deptOf(req), courseIds],
    );
    await client.query(
      `INSERT INTO course_assignments (course_id, professor_id)
       SELECT c.id, $1 FROM courses c WHERE c.department_id = $2 AND c.id = ANY($3)
       ON CONFLICT (course_id, professor_id) DO NOTHING`,
      [prof.id, deptOf(req), courseIds],
    );
    await audit(client, req, 'PROFESSOR_SUBJECTS_SET', 'professor', prof.id, { courseIds });
  });
  res.json({ success: true });
};

export const getCourses = async (req: Request, res: Response): Promise<void> => {
  const r = await query(
    `SELECT id, course_code AS "courseCode", course_name AS "courseName", year, semester
       FROM courses WHERE department_id = $1 ORDER BY year NULLS LAST, course_code`,
    [deptOf(req)],
  );
  res.json({ success: true, courses: r.rows });
};

// ── Report ──────────────────────────────────────────────────────────────────

const date = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'expected YYYY-MM-DD');
const reportSchema = z.object({
  from: date.optional(),
  to: date.optional(),
  year: yearSchema.optional(),
  section: sectionSchema.optional(),
  courseId: z.string().min(1).max(64).optional(),
});

const percent = (attended: number, total: number) => (total > 0 ? Math.round((attended / total) * 100) : null);

/** Uses the same rules as the student's own summary (HELD, ELIGIBLE), so both always show the same percentage. */
export const getReport = async (req: Request, res: Response): Promise<void> => {
  const f = parse(reportSchema, req.query);
  const params = [deptOf(req), f.from ?? null, f.to ?? null, f.year ?? null, f.section ?? null, f.courseId ?? null];
  const lectureFilter = `($2::date IS NULL OR l.class_date >= $2::date) AND ($3::date IS NULL OR l.class_date <= $3::date)
        AND ($6::text IS NULL OR l.course_id = $6)`;

  const [rows, classes] = await Promise.all([
    query(
      `SELECT s.id, u.full_name, COALESCE(s.roll_number, s.student_id_number) AS roll_number, s.year, s.section,
              c.id AS course_id, c.course_code, c.course_name,
              COUNT(l.id) FILTER (WHERE ${HELD})::int AS total, COUNT(a.id) FILTER (WHERE a.status = 'PRESENT')::int AS attended
         FROM students s
         JOIN users u ON u.id = s.user_id AND ${ACTIVE}
         LEFT JOIN (lectures l JOIN courses c ON c.id = l.course_id) ON ${ELIGIBLE('s', 'l')} AND ${lectureFilter}
         LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
        WHERE s.department_id = $1 AND ($4::text IS NULL OR s.year = $4) AND ($5::text IS NULL OR s.section = $5)
        GROUP BY s.id, u.full_name, c.id
        ORDER BY s.year, s.section, roll_number`,
      params,
    ),
    query(
      `SELECT l.id, to_char(l.class_date, 'YYYY-MM-DD') AS class_date, to_char(l.start_time, 'HH24:MI') AS start_time,
              c.course_code, c.course_name, u.full_name AS professor_name, l.target_year, l.target_section,
              (SELECT COUNT(*)::int FROM attendance x WHERE x.lecture_id = l.id AND x.status = 'PRESENT') AS present,
              (SELECT COUNT(*)::int FROM students s WHERE ${ELIGIBLE('s', 'l')} AND ${ACTIVE_STUDENT('s')}) AS eligible,
              EXISTS (SELECT 1 FROM attendance_sessions z WHERE z.lecture_id = l.id AND z.geofence_lat IS NOT NULL) AS location_checked
         FROM lectures l
         JOIN courses c ON c.id = l.course_id
         JOIN professors p ON p.id = l.professor_id
         JOIN users u ON u.id = p.user_id
        WHERE c.department_id = $1 AND l.status = 'COMPLETED' AND ${lectureFilter}
          AND ($4::text IS NULL OR l.target_year = $4) AND ($5::text IS NULL OR l.target_section IS NULL OR l.target_section = $5)
        ORDER BY l.class_date DESC, l.start_time DESC
        LIMIT 1000`,
      params,
    ),
  ]);

  type Tally = { total: number; attended: number };
  const add = (t: Tally, r: any) => {
    t.total += r.total;
    t.attended += r.attended;
  };
  const students = new Map<string, any>();
  const subjects = new Map<string, any>();
  const groups = new Map<string, any>();
  for (const r of rows.rows) {
    let s = students.get(r.id);
    if (!s) {
      s = { id: r.id, fullName: r.full_name, rollNumber: r.roll_number, year: r.year, section: r.section, total: 0, attended: 0, subjects: [] };
      students.set(r.id, s);
    }
    const key = `${r.year}|${r.section}`;
    const g = groups.get(key) ?? { year: r.year, section: r.section, ids: new Set(), total: 0, attended: 0 };
    groups.set(key, g);
    g.ids.add(r.id);
    if (r.total === 0) continue;
    s.subjects.push({ courseCode: r.course_code, total: r.total, attended: r.attended, percentage: percent(r.attended, r.total) });
    const c = subjects.get(r.course_id) ?? { courseCode: r.course_code, courseName: r.course_name, total: 0, attended: 0 };
    subjects.set(r.course_id, c);
    add(s, r);
    add(g, r);
    add(c, r);
  }
  const withPercent = (x: Tally) => ({ ...x, percentage: percent(x.attended, x.total) });

  res.json({
    success: true,
    students: [...students.values()].map(withPercent),
    subjects: [...subjects.values()].map(withPercent).sort((a: any, b: any) => a.courseCode.localeCompare(b.courseCode)),
    groups: [...groups.values()].map(({ ids, ...g }) => ({ ...withPercent(g), students: ids.size })),
    classes: classes.rows.map((r) => ({
      id: r.id,
      classDate: r.class_date,
      startTime: r.start_time,
      courseCode: r.course_code,
      courseName: r.course_name,
      professorName: r.professor_name,
      audience: audienceLabel(r.target_year, r.target_section),
      present: r.present,
      eligible: r.eligible,
      locationChecked: r.location_checked,
    })),
    timezone: env.appTimezone,
  });
};
