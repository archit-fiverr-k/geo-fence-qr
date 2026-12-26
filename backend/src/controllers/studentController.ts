import { Request, Response } from 'express';
import { env } from '../config/env';
import { query } from '../config/db';
import { ELIGIBLE, HELD, audienceLabel } from '../services/eligibility';

export const getStudentDashboard = async (req: Request, res: Response): Promise<void> => {
  const studentId = req.user!.studentId!;

  const profile = await query(
    `SELECT COALESCE(s.roll_number, s.student_id_number) AS roll_number, s.year, s.section,
            d.name AS department_name
       FROM students s LEFT JOIN departments d ON d.id = s.department_id
      WHERE s.id = $1`,
    [studentId],
  );

  // Every class scheduled for this student's year (and section), from today to a week ahead.
  const lectures = await query(
    `SELECT l.id AS lecture_id, to_char(l.class_date, 'YYYY-MM-DD') AS class_date,
            to_char(l.start_time, 'HH24:MI') AS start_time, to_char(l.end_time, 'HH24:MI') AS end_time,
            l.classroom, l.status AS lecture_status, l.target_year, l.target_section,
            (l.class_date = (now() AT TIME ZONE $2)::date) AS is_today,
            c.course_code, c.course_name, u.full_name AS professor_name,
            a.id AS attendance_id, a.status AS attendance_status, a.marked_at
       FROM students s
       JOIN lectures l ON ${ELIGIBLE('s', 'l')}
       JOIN courses c ON c.id = l.course_id
       JOIN professors p ON p.id = l.professor_id
       JOIN users u ON u.id = p.user_id
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
      WHERE s.id = $1
        AND (l.status = 'ATTENDANCE_OPEN'
             OR l.class_date BETWEEN (now() AT TIME ZONE $2)::date AND (now() AT TIME ZONE $2)::date + 7)
      ORDER BY l.class_date, l.start_time`,
    [studentId, env.appTimezone],
  );

  const stats = await query(
    `SELECT COUNT(*)::int AS total,
            COUNT(a.id) FILTER (WHERE a.status = 'PRESENT')::int AS attended
       FROM students s
       JOIN lectures l ON ${ELIGIBLE('s', 'l')}
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
      WHERE s.id = $1 AND ${HELD}`,
    [studentId],
  );
  const total: number = stats.rows[0].total;
  const attended: number = stats.rows[0].attended;
  const p = profile.rows[0] ?? {};

  res.json({
    success: true,
    student: {
      id: studentId,
      name: req.user!.fullName,
      rollNumber: p.roll_number,
      year: p.year,
      section: p.section,
      department: p.department_name,
    },
    stats: {
      totalClasses: total,
      attendedClasses: attended,
      overallPercentage: total > 0 ? Math.round((attended / total) * 100) : null,
    },
    classes: lectures.rows.map((r) => ({
      lectureId: r.lecture_id,
      courseCode: r.course_code,
      courseName: r.course_name,
      professorName: r.professor_name,
      classroom: r.classroom,
      audience: audienceLabel(r.target_year, r.target_section),
      classDate: r.class_date,
      isToday: r.is_today,
      startTime: r.start_time,
      endTime: r.end_time,
      status: r.lecture_status,
      attendance: r.attendance_id
        ? { id: r.attendance_id, status: r.attendance_status, markedAt: r.marked_at }
        : null,
    })),
  });
};

export const getAttendanceHistory = async (req: Request, res: Response): Promise<void> => {
  // Every held class for this student, present or absent, newest first.
  const history = await query(
    `SELECT l.id AS lecture_id, COALESCE(a.status, 'ABSENT') AS status, a.marked_at,
            to_char(l.class_date, 'YYYY-MM-DD') AS class_date,
            to_char(l.start_time, 'HH24:MI') AS start_time, to_char(l.end_time, 'HH24:MI') AS end_time,
            l.classroom, c.course_code, c.course_name, u.full_name AS professor_name
       FROM students s
       JOIN lectures l ON ${ELIGIBLE('s', 'l')}
       JOIN courses c ON c.id = l.course_id
       JOIN professors p ON p.id = l.professor_id
       JOIN users u ON u.id = p.user_id
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
      WHERE s.id = $1 AND ${HELD}
      ORDER BY l.class_date DESC, l.start_time DESC
      LIMIT 500`,
    [req.user!.studentId],
  );
  res.json({
    success: true,
    history: history.rows.map((r) => ({
      lectureId: r.lecture_id,
      courseName: r.course_name,
      courseCode: r.course_code,
      professorName: r.professor_name,
      date: r.class_date,
      startTime: r.start_time,
      endTime: r.end_time,
      classroom: r.classroom,
      status: r.status,
      markedAt: r.marked_at,
    })),
  });
};

export const getAttendanceSummary = async (req: Request, res: Response): Promise<void> => {
  const summary = await query(
    `SELECT c.course_code, c.course_name,
            COUNT(l.id)::int AS total,
            COUNT(a.id) FILTER (WHERE a.status = 'PRESENT')::int AS attended
       FROM students s
       JOIN lectures l ON ${ELIGIBLE('s', 'l')}
       JOIN courses c ON c.id = l.course_id
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = s.id
      WHERE s.id = $1 AND ${HELD}
      GROUP BY c.id, c.course_code, c.course_name
      ORDER BY c.course_code`,
    [req.user!.studentId],
  );
  res.json({
    success: true,
    summary: summary.rows.map((r) => ({
      courseCode: r.course_code,
      courseName: r.course_name,
      total: r.total,
      attended: r.attended,
      percentage: r.total > 0 ? Math.round((r.attended / r.total) * 100) : null,
    })),
  });
};
