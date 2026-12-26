import { Request, Response } from 'express';
import { z } from 'zod';
import { env } from '../config/env';
import { NOW_UTC, query, withTransaction } from '../config/db';
import { AppError, parse } from '../utils/http';
import { ACTIVE_STUDENT, ELIGIBLE, YEARS, audienceLabel } from '../services/eligibility';

const TODAY = `(now() AT TIME ZONE $TZ)::date`;
const today = (sql: string, tzParam: number) => sql.replace(/\$TZ/g, `$${tzParam}`);

const lectureIdSchema = z.guid();
const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/, 'expected HH:MM');

const scheduleSchema = z.object({
  courseId: z.string().trim().min(1).max(64),
  targetYear: z.enum(YEARS),
  targetSection: z
    .string()
    .trim()
    .toUpperCase()
    .regex(/^[A-Z0-9]{1,5}$/, 'expected a section like A or B')
    .nullish(),
  classDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'expected YYYY-MM-DD'),
  startTime: time,
  endTime: time,
  classroom: z.string().trim().min(1).max(60),
});

const toMinutes = (t: string) => {
  const [h, m] = t.split(':').map(Number);
  return h * 60 + m;
};

/** Closes sessions a professor forgot to end on previous days. */
async function closeStaleSessions(professorId: string) {
  await withTransaction(async (client) => {
    const stale = await client.query(
      today(
        `UPDATE attendance_sessions s SET status = 'ENDED', ended_at = ${NOW_UTC}, updated_at = ${NOW_UTC}
           FROM lectures l
          WHERE s.lecture_id = l.id AND s.status = 'ACTIVE'
            AND l.professor_id = $1 AND l.class_date < ${TODAY}
          RETURNING s.id, s.lecture_id`,
        2,
      ),
      [professorId, env.appTimezone],
    );
    if (stale.rows.length === 0) return;
    const sessionIds = stale.rows.map((r) => r.id);
    const lectureIds = stale.rows.map((r) => r.lecture_id);
    await client.query(`UPDATE qr_tokens SET status = 'EXPIRED' WHERE session_id = ANY($1) AND status = 'ACTIVE'`, [sessionIds]);
    await client.query(`UPDATE lectures SET status = 'COMPLETED', updated_at = now() WHERE id = ANY($1::uuid[])`, [lectureIds]);
  });
}

const lectureColumns = (tzParam: number) =>
  today(
    `l.id AS lecture_id, to_char(l.class_date, 'YYYY-MM-DD') AS class_date,
     to_char(l.start_time, 'HH24:MI') AS start_time, to_char(l.end_time, 'HH24:MI') AS end_time,
     l.classroom, l.status, l.target_year, l.target_section, (l.class_date = ${TODAY}) AS is_today,
     c.id AS course_id, c.course_code, c.course_name,
     (SELECT COUNT(*)::int FROM attendance a WHERE a.lecture_id = l.id) AS present_count,
     (SELECT COUNT(*)::int FROM students s WHERE ${ELIGIBLE('s', 'l')} AND ${ACTIVE_STUDENT('s')}) AS eligible_count`,
    tzParam,
  );

const mapLecture = (r: any) => ({
  lectureId: r.lecture_id,
  courseId: r.course_id,
  courseCode: r.course_code,
  courseName: r.course_name,
  targetYear: r.target_year,
  targetSection: r.target_section,
  audience: audienceLabel(r.target_year, r.target_section),
  classDate: r.class_date,
  isToday: r.is_today,
  classroom: r.classroom,
  startTime: r.start_time,
  endTime: r.end_time,
  status: r.status,
  presentCount: r.present_count,
  eligibleCount: r.eligible_count,
});

export const getProfessorDashboard = async (req: Request, res: Response): Promise<void> => {
  const professorId = req.user!.professorId!;
  await closeStaleSessions(professorId);

  const prof = await query(
    `SELECT p.employee_id, d.name AS department_name
       FROM professors p LEFT JOIN departments d ON d.id = p.department_id
      WHERE p.id = $1`,
    [professorId],
  );

  // Open sessions, today's classes, the next 14 days, and the last 7 days (for records).
  const lectures = await query(
    `SELECT ${lectureColumns(2)}
       FROM lectures l
       JOIN courses c ON c.id = l.course_id
      WHERE l.professor_id = $1
        AND (l.status = 'ATTENDANCE_OPEN'
             OR l.class_date BETWEEN ${TODAY.replace('$TZ', '$2')} - 7 AND ${TODAY.replace('$TZ', '$2')} + 14)
      ORDER BY l.class_date, l.start_time`,
    [professorId, env.appTimezone],
  );

  res.json({
    success: true,
    professor: {
      id: professorId,
      name: req.user!.fullName,
      employeeId: prof.rows[0]?.employee_id,
      department: prof.rows[0]?.department_name,
    },
    classes: lectures.rows.map(mapLecture),
  });
};

/** Subjects a professor can schedule: their assigned courses first, then the rest of the catalogue. */
export const getProfessorCourses = async (req: Request, res: Response): Promise<void> => {
  const courses = await query(
    `SELECT c.id, c.course_code, c.course_name, c.year, c.semester, c.credits,
            EXISTS (SELECT 1 FROM course_assignments ca WHERE ca.course_id = c.id AND ca.professor_id = $1) AS assigned
       FROM courses c
      ORDER BY assigned DESC, c.course_code`,
    [req.user!.professorId],
  );
  res.json({
    success: true,
    courses: courses.rows.map((r) => ({
      id: r.id,
      courseCode: r.course_code,
      courseName: r.course_name,
      year: r.year,
      semester: r.semester,
      credits: r.credits,
      assigned: r.assigned,
    })),
  });
};

/** Year groups with their sections and student counts, for the scheduling form. */
export const getYearGroups = async (req: Request, res: Response): Promise<void> => {
  // Counts are for the department of the chosen subject, or the professor's own until one is chosen.
  const courseId = typeof req.query.courseId === 'string' ? req.query.courseId : null;
  const rows = await query(
    `SELECT s.year, s.section, COUNT(*)::int AS n
       FROM students s
      WHERE ${ACTIVE_STUDENT('s')} AND s.year = ANY($1)
        AND s.department_id = COALESCE((SELECT department_id FROM courses WHERE id = $2), $3)
      GROUP BY s.year, s.section`,
    [YEARS, courseId, req.user!.departmentId],
  );
  res.json({
    success: true,
    years: YEARS.map((year) => {
      const sections = rows.rows
        .filter((r) => r.year === year)
        .map((r) => ({ section: r.section, studentCount: r.n }))
        .sort((a, b) => String(a.section).localeCompare(String(b.section)));
      return {
        year,
        studentCount: sections.reduce((sum, s) => sum + s.studentCount, 0),
        sections,
      };
    }),
  });
};

export const scheduleClass = async (req: Request, res: Response): Promise<void> => {
  const body = parse(scheduleSchema, req.body);
  const professorId = req.user!.professorId!;
  const section = body.targetSection || null;

  if (toMinutes(body.endTime) <= toMinutes(body.startTime)) {
    throw new AppError(400, 'INVALID_TIME_RANGE', 'End time must be after start time.');
  }

  const dateCheck = await query(
    `SELECT $1::date < (now() AT TIME ZONE $2)::date AS in_past,
            $1::date > (now() AT TIME ZONE $2)::date + 180 AS too_far`,
    [body.classDate, env.appTimezone],
  ).catch(() => {
    throw new AppError(400, 'VALIDATION_ERROR', 'Invalid class date.');
  });
  if (dateCheck.rows[0].in_past) throw new AppError(400, 'DATE_IN_PAST', 'Classes cannot be scheduled in the past.');
  if (dateCheck.rows[0].too_far) throw new AppError(400, 'DATE_TOO_FAR', 'Classes can be scheduled at most 180 days ahead.');

  const course = await query(`SELECT id FROM courses WHERE id = $1`, [body.courseId]);
  if (course.rows.length === 0) throw new AppError(400, 'COURSE_NOT_FOUND', 'Select a valid subject.');

  const mine = await query(
    `SELECT 1 FROM lectures
      WHERE professor_id = $1 AND class_date = $2::date AND status <> 'CANCELLED'
        AND start_time < $4::time AND end_time > $3::time
      LIMIT 1`,
    [professorId, body.classDate, body.startTime, body.endTime],
  );
  if (mine.rows.length > 0) {
    throw new AppError(409, 'SCHEDULE_CONFLICT', 'You already have a class at this time.');
  }

  // A year group (or section) of a department can only be in one class at a time.
  const batch = await query(
    `SELECT c.course_code, to_char(l.start_time, 'HH24:MI') AS start_time, u.full_name
       FROM lectures l
       JOIN courses c ON c.id = l.course_id
       JOIN professors p ON p.id = l.professor_id
       JOIN users u ON u.id = p.user_id
      WHERE l.target_year = $1 AND l.class_date = $2::date AND l.status <> 'CANCELLED'
        AND c.department_id = (SELECT department_id FROM courses WHERE id = $6)
        AND ($5::text IS NULL OR l.target_section IS NULL OR l.target_section = $5)
        AND l.start_time < $4::time AND l.end_time > $3::time
      LIMIT 1`,
    [body.targetYear, body.classDate, body.startTime, body.endTime, section, body.courseId],
  );
  if (batch.rows.length > 0) {
    const b = batch.rows[0];
    throw new AppError(
      409,
      'BATCH_CONFLICT',
      `${audienceLabel(body.targetYear, section)} already has ${b.course_code} with ${b.full_name} at ${b.start_time}.`,
    );
  }

  const created = await query(
    `INSERT INTO lectures (course_id, professor_id, class_date, start_time, end_time, classroom, status, target_year, target_section)
     VALUES ($1, $2, $3::date, $4::time, $5::time, $6, 'SCHEDULED', $7, $8)
     RETURNING id`,
    [body.courseId, professorId, body.classDate, body.startTime, body.endTime, body.classroom, body.targetYear, section],
  );

  await query(
    `INSERT INTO course_assignments (course_id, professor_id) VALUES ($1, $2)
     ON CONFLICT (course_id, professor_id) DO NOTHING`,
    [body.courseId, professorId],
  );

  const lecture = await query(
    `SELECT ${lectureColumns(2)} FROM lectures l JOIN courses c ON c.id = l.course_id WHERE l.id = $1`,
    [created.rows[0].id, env.appTimezone],
  );
  res.status(201).json({ success: true, message: 'Class scheduled', lecture: mapLecture(lecture.rows[0]) });
};

export const cancelClass = async (req: Request, res: Response): Promise<void> => {
  const lectureId = parse(lectureIdSchema, req.params.id);
  const updated = await query(
    `UPDATE lectures SET status = 'CANCELLED', updated_at = now()
      WHERE id = $1 AND professor_id = $2 AND status = 'SCHEDULED'
      RETURNING id`,
    [lectureId, req.user!.professorId],
  );
  if (updated.rows.length === 0) {
    throw new AppError(409, 'CANNOT_CANCEL', 'Only your own classes that have not started can be cancelled.');
  }
  res.json({ success: true, message: 'Class cancelled' });
};

/** Full roster for a lecture: every student in the target year with present/absent status. */
export const getClassAttendance = async (req: Request, res: Response): Promise<void> => {
  const lectureId = parse(lectureIdSchema, req.params.id);

  const lecture = await query(
    `SELECT ${lectureColumns(3)}
       FROM lectures l JOIN courses c ON c.id = l.course_id
      WHERE l.id = $1 AND l.professor_id = $2`,
    [lectureId, req.user!.professorId, env.appTimezone],
  );
  if (lecture.rows.length === 0) throw new AppError(404, 'LECTURE_NOT_FOUND', 'Class not found');

  const roster = await query(
    `SELECT s.id AS student_id, COALESCE(s.roll_number, s.student_id_number) AS roll_number, u.full_name,
            s.year, s.section, a.id AS attendance_id, COALESCE(a.status, 'ABSENT') AS status, a.marked_at
       FROM lectures l
       JOIN students s ON ${ELIGIBLE('s', 'l')}
       JOIN users u ON u.id = s.user_id
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
      WHERE l.id = $1 AND (a.id IS NOT NULL OR ${ACTIVE_STUDENT('s')})
      ORDER BY roll_number NULLS LAST, u.full_name`,
    [lectureId],
  );
  const present = roster.rows.filter((r) => r.status === 'PRESENT').length;

  res.json({
    success: true,
    lecture: mapLecture(lecture.rows[0]),
    roster: roster.rows,
    presentCount: present,
    eligibleCount: roster.rows.length,
  });
};
