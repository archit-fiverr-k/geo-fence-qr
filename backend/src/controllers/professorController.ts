import { Request, Response } from 'express';
import { query } from '../config/db';

export const getProfessorDashboard = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;

    // Get professor record
    const profRes = await query(
      `SELECT p.id as professor_id, p.employee_id, u.full_name, d.name as department_name
       FROM professors p
       JOIN users u ON p.user_id = u.id
       LEFT JOIN departments d ON p.department_id = d.id
       WHERE p.user_id = $1`,
      [userId]
    );

    if (profRes.rows.length === 0) {
      res.status(404).json({ success: false, message: 'Professor profile not found' });
      return;
    }

    const professor = profRes.rows[0];

    // Fetch today's lectures assigned to this professor
    const lecturesRes = await query(
      `SELECT l.id as lecture_id, l.class_date, l.start_time, l.end_time, l.classroom, l.status,
              c.id as course_id, c.course_code, c.course_name, c.year, c.semester,
              COUNT(a.id) as total_submitted,
              COUNT(CASE WHEN a.status = 'PRESENT' THEN 1 END) as approved_count
       FROM lectures l
       JOIN courses c ON l.course_id = c.id
       LEFT JOIN attendance a ON a.lecture_id = l.id
       WHERE l.professor_id = $1 AND l.class_date = CURRENT_DATE
       GROUP BY l.id, c.id, c.course_code, c.course_name, c.year, c.semester
       ORDER BY l.start_time ASC`,
      [professor.professor_id]
    );

    const todayClasses = lecturesRes.rows.map((row) => {
      const isAttendanceOpen = row.status === 'ATTENDANCE_OPEN';
      return {
        lectureId: row.lecture_id,
        courseCode: row.course_code,
        courseName: row.course_name,
        sectionName: `${row.year || '1st Year'} - ${row.semester || 'Semester 1'}`,
        academicYear: row.year || '1st Year',
        classroom: row.classroom,
        startTime: row.start_time.substring(0, 5),
        endTime: row.end_time.substring(0, 5),
        attendanceOpensAt: row.start_time.substring(0, 5),
        attendanceState: isAttendanceOpen ? 'ACTIVE' : 'UPCOMING',
        status: row.status,
        counts: {
          submitted: parseInt(row.total_submitted, 10) || 0,
          pending: 0,
          approved: parseInt(row.approved_count, 10) || 0,
          rejected: 0,
        },
      };
    });

    res.json({
      success: true,
      professor: {
        id: professor.professor_id,
        name: professor.full_name,
        employeeId: professor.employee_id,
        department: professor.department_name,
      },
      todayClasses,
    });
  } catch (error: any) {
    console.error('Error fetching professor dashboard:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const scheduleClass = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;
    const { courseId, classDate, startTime, endTime, classroom } = req.body;

    const profRes = await query(`SELECT id FROM professors WHERE user_id = $1`, [userId]);
    if (profRes.rows.length === 0) {
      res.status(403).json({ success: false, message: 'Unauthorized' });
      return;
    }
    const profId = profRes.rows[0].id;

    const newLecture = await query(
      `INSERT INTO lectures (course_id, professor_id, class_date, start_time, end_time, classroom, status)
       VALUES ($1, $2, $3, $4, $5, $6, 'SCHEDULED')
       RETURNING *`,
      [courseId, profId, classDate, startTime, endTime, classroom || 'Lab 3']
    );

    res.status(201).json({ success: true, lecture: newLecture.rows[0] });
  } catch (error: any) {
    console.error('Error scheduling class:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const cancelClass = async (req: Request, res: Response): Promise<void> => {
  try {
    const { id } = req.params;
    await query(`UPDATE lectures SET status = 'CANCELLED' WHERE id = $1`, [id]);
    res.json({ success: true, message: 'Class cancelled' });
  } catch (error: any) {
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const getClassAttendance = async (req: Request, res: Response): Promise<void> => {
  try {
    const { id } = req.params;
    const attendanceRes = await query(
      `SELECT a.id, a.status, a.marked_at, s.roll_number, u.full_name as student_name
       FROM attendance a
       JOIN students s ON a.student_id = s.id
       JOIN users u ON s.user_id = u.id
       WHERE a.lecture_id = $1
       ORDER BY a.marked_at DESC`,
      [id]
    );

    res.json({
      success: true,
      submissions: attendanceRes.rows.map((r) => ({
        id: r.id,
        rollNumber: r.roll_number,
        studentName: r.student_name,
        status: r.status,
        submittedAt: r.marked_at,
      })),
      counts: {
        submitted: attendanceRes.rows.length,
        approved: attendanceRes.rows.length,
        pending: 0,
        rejected: 0,
      },
    });
  } catch (error: any) {
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};
