import { Request, Response } from 'express';
import { query } from '../config/db';

export const getStudentDashboard = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;

    // 1. Get student record
    const studentRes = await query(
      `SELECT s.id as student_id, s.roll_number, s.year, s.section, u.full_name, d.name as department_name
       FROM students s
       JOIN users u ON s.user_id = u.id
       LEFT JOIN departments d ON s.department_id = d.id
       WHERE s.user_id = $1`,
      [userId]
    );

    if (studentRes.rows.length === 0) {
      res.status(404).json({ success: false, message: 'Student profile not found' });
      return;
    }

    const student = studentRes.rows[0];

    // 2. Fetch today's lectures for enrolled courses
    const lecturesRes = await query(
      `SELECT l.id as lecture_id, l.class_date, l.start_time, l.end_time, l.classroom, l.status as lecture_status,
              c.course_code, c.course_name,
              u.full_name as professor_name,
              a.id as attendance_id, a.status as attendance_status, a.marked_at
       FROM lectures l
       JOIN courses c ON l.course_id = c.id
       JOIN enrollments e ON e.course_id = c.id AND e.student_id = $1
       JOIN professors p ON l.professor_id = p.id
       JOIN users u ON p.user_id = u.id
       LEFT JOIN attendance a ON a.lecture_id = l.id AND a.student_id = $1
       WHERE l.class_date = CURRENT_DATE AND l.status != 'CANCELLED'
       ORDER BY l.start_time ASC`,
      [student.student_id]
    );

    const classes = lecturesRes.rows.map((row) => {
      const isAttendanceOpen = row.lecture_status === 'ATTENDANCE_OPEN';
      const isClosed = row.lecture_status === 'COMPLETED';

      return {
        lectureId: row.lecture_id,
        courseCode: row.course_code,
        courseName: row.course_name,
        professorName: row.professor_name,
        classroom: row.classroom,
        startTime: row.start_time.substring(0, 5),
        endTime: row.end_time.substring(0, 5),
        attendanceStartTime: row.start_time.substring(0, 5),
        windowStatus: isAttendanceOpen ? 'OPEN' : (isClosed ? 'CLOSED' : 'LOCKED'),
        remainingSeconds: 0,
        attendance: row.attendance_id
          ? {
              id: row.attendance_id,
              status: row.attendance_status,
              submittedAt: row.marked_at,
            }
          : null,
      };
    });

    // Calculate overall attendance stats for this specific student's enrolled courses
    const totalCountRes = await query(
      `SELECT COUNT(l.id) as total 
       FROM lectures l
       JOIN enrollments e ON e.course_id = l.course_id
       WHERE e.student_id = $1 AND l.class_date <= CURRENT_DATE`,
      [student.student_id]
    );
    const attendedCountRes = await query(
      `SELECT COUNT(id) as attended FROM attendance WHERE student_id = $1 AND status = 'PRESENT'`,
      [student.student_id]
    );

    const total = parseInt(totalCountRes.rows[0]?.total || '0', 10);
    const attended = parseInt(attendedCountRes.rows[0]?.attended || '0', 10);
    const percentage = total > 0 ? Math.round((attended / total) * 100) : 0;

    res.json({
      success: true,
      student: {
        id: student.student_id,
        name: student.full_name,
        rollNumber: student.roll_number,
        year: student.year,
        section: student.section,
        department: student.department_name,
      },
      stats: {
        totalClasses: total,
        attendedClasses: attended,
        pendingClasses: 0,
        overallPercentage: percentage,
      },
      todayClasses: classes,
    });
  } catch (error: any) {
    console.error('Error fetching student dashboard:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const getAttendanceHistory = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;
    const studentRes = await query(`SELECT id FROM students WHERE user_id = $1`, [userId]);
    if (studentRes.rows.length === 0) {
      res.status(404).json({ success: false, message: 'Student profile not found' });
      return;
    }
    const studentId = studentRes.rows[0].id;

    const historyRes = await query(
      `SELECT a.id, a.status, a.marked_at, l.class_date, l.start_time, l.end_time, l.classroom,
              c.course_code, c.course_name
       FROM attendance a
       JOIN lectures l ON a.lecture_id = l.id
       JOIN courses c ON l.course_id = c.id
       WHERE a.student_id = $1
       ORDER BY a.marked_at DESC`,
      [studentId]
    );

    res.json({
      success: true,
      history: historyRes.rows.map((r) => ({
        id: r.id,
        courseName: r.course_name,
        courseCode: r.course_code,
        date: r.class_date,
        time: `${r.start_time.substring(0, 5)} - ${r.end_time.substring(0, 5)}`,
        classroom: r.classroom,
        status: r.status,
        markedAt: r.marked_at,
      })),
    });
  } catch (error: any) {
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const getAttendanceSummary = async (req: Request, res: Response): Promise<void> => {
  res.json({
    success: true,
    summary: [
      {
        courseCode: 'CS101',
        courseName: 'Programming Fundamentals',
        total: 24,
        attended: 22,
        percentage: 92,
      },
      {
        courseCode: 'CS201',
        courseName: 'Data Structures & Algorithms',
        total: 20,
        attended: 18,
        percentage: 90,
      },
    ],
  });
};
