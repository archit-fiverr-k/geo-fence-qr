import { query } from '../config/db';

/** Year groups in the department. Classes are scheduled to one of these. */
export const YEARS = ['1st Year', '2nd Year', '3rd Year', '4th Year'] as const;
export type Year = (typeof YEARS)[number];

/**
 * SQL condition: student `s` belongs to the audience of lecture `l`.
 * A lecture is scheduled to a year (and optionally one section) of the
 * department that owns the course. Classes held before the student joined
 * (`attendance_from`, set when the HOD approves them) never count. Older
 * lectures without a target year fall back to course enrollment.
 */
export const ELIGIBLE = (s: string, l: string) => `((${s}.attendance_from IS NULL OR ${l}.class_date >= ${s}.attendance_from) AND (
  (${l}.target_year IS NOT NULL
     AND ${s}.year = ${l}.target_year
     AND (${l}.target_section IS NULL OR ${s}.section = ${l}.target_section)
     AND EXISTS (SELECT 1 FROM courses ec WHERE ec.id = ${l}.course_id AND ec.department_id = ${s}.department_id))
  OR (${l}.target_year IS NULL
     AND EXISTS (SELECT 1 FROM enrollments en WHERE en.student_id = ${s}.id AND en.course_id = ${l}.course_id))
))`;

/**
 * A class counts toward attendance once the professor has closed attendance for it.
 * While attendance is still open it only counts if the student is already marked,
 * so a student is never shown as absent for a class they can still scan into.
 * Expects `lectures l` and a left-joined `attendance a`.
 */
export const HELD = `(l.status = 'COMPLETED' OR (l.status = 'ATTENDANCE_OPEN' AND a.id IS NOT NULL))`;

/** Active student accounts only. */
export const ACTIVE_STUDENT = (s: string) =>
  `EXISTS (SELECT 1 FROM users su WHERE su.id = ${s}.user_id AND COALESCE(su.is_active, true) AND su.status = 'ACTIVE')`;

export async function eligibleCount(lectureId: string): Promise<number> {
  const r = await query(
    `SELECT COUNT(*)::int AS n
       FROM students s, lectures l
      WHERE l.id = $1 AND ${ELIGIBLE('s', 'l')} AND ${ACTIVE_STUDENT('s')}`,
    [lectureId],
  );
  return r.rows[0].n;
}

export const audienceLabel = (year: string | null, section: string | null) =>
  year ? (section ? `${year} · Section ${section}` : year) : 'Enrolled students';
