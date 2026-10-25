import { Request, Response } from 'express';
import crypto from 'crypto';
import { pool, query } from '../config/db';

const QR_EXPIRY_SECONDS = parseInt(process.env.QR_EXPIRATION_SECONDS || '15', 10);

function generateSecureToken(): string {
  return crypto.randomBytes(32).toString('hex');
}

/**
 * 1. Start / Create Attendance Session (Professor)
 * POST /api/attendance/session/start
 */
export const startAttendanceSession = async (req: Request, res: Response): Promise<void> => {
  const client = await pool.connect();
  try {
    const userId = req.user?.id;
    const { lectureId } = req.body;

    if (!lectureId) {
      res.status(400).json({ success: false, message: 'lectureId is required' });
      return;
    }

    // Verify professor identity
    const profRes = await client.query(
      `SELECT id FROM professors WHERE user_id = $1`,
      [userId]
    );
    if (profRes.rows.length === 0) {
      res.status(403).json({ success: false, message: 'User is not a professor' });
      return;
    }
    const profId = profRes.rows[0].id;

    // Verify lecture ownership
    const lectureRes = await client.query(
      `SELECT * FROM lectures WHERE id = $1 AND professor_id = $2`,
      [lectureId, profId]
    );
    if (lectureRes.rows.length === 0) {
      res.status(403).json({ success: false, message: 'Lecture not found or unauthorized' });
      return;
    }

    await client.query('BEGIN');

    // Check if an ACTIVE session already exists
    const sessionRes = await client.query(
      `SELECT * FROM attendance_sessions WHERE lecture_id = $1 AND status = 'ACTIVE' LIMIT 1 FOR UPDATE`,
      [lectureId]
    );

    let sessionId: string;
    let tokenId: string;
    let tokenStr: string;
    let seqNumber = 1;
    let expiresAt: Date;

    if (sessionRes.rows.length > 0) {
      // Existing session
      sessionId = sessionRes.rows[0].id;

      // Get latest active token
      const tokenRes = await client.query(
        `SELECT * FROM qr_tokens 
         WHERE attendance_session_id = $1 AND status = 'ACTIVE'
         ORDER BY sequence_number DESC LIMIT 1`,
        [sessionId]
      );

      if (tokenRes.rows.length > 0 && new Date() < new Date(tokenRes.rows[0].expires_at)) {
        tokenId = tokenRes.rows[0].id;
        tokenStr = tokenRes.rows[0].token;
        seqNumber = tokenRes.rows[0].sequence_number;
        expiresAt = new Date(tokenRes.rows[0].expires_at);
      } else {
        // Expired or none, generate new token
        seqNumber = (tokenRes.rows[0]?.sequence_number || 0) + 1;
        tokenStr = generateSecureToken();
        expiresAt = new Date(Date.now() + QR_EXPIRY_SECONDS * 1000);

        const newTokenRes = await client.query(
          `INSERT INTO qr_tokens (attendance_session_id, token, sequence_number, status, expires_at)
           VALUES ($1, $2, $3, 'ACTIVE', $4) RETURNING id`,
          [sessionId, tokenStr, seqNumber, expiresAt]
        );
        tokenId = newTokenRes.rows[0].id;

        await client.query(
          `UPDATE attendance_sessions SET current_token_id = $1 WHERE id = $2`,
          [tokenId, sessionId]
        );
      }
    } else {
      // Create new attendance session
      await client.query(
        `UPDATE lectures SET status = 'ATTENDANCE_OPEN', updated_at = NOW() WHERE id = $1`,
        [lectureId]
      );

      const newSessionRes = await client.query(
        `INSERT INTO attendance_sessions (lecture_id, status, started_at)
         VALUES ($1, 'ACTIVE', NOW()) RETURNING id`,
        [lectureId]
      );
      sessionId = newSessionRes.rows[0].id;

      tokenStr = generateSecureToken();
      expiresAt = new Date(Date.now() + QR_EXPIRY_SECONDS * 1000);

      const newTokenRes = await client.query(
        `INSERT INTO qr_tokens (attendance_session_id, token, sequence_number, status, expires_at)
         VALUES ($1, $2, 1, 'ACTIVE', $3) RETURNING id`,
        [sessionId, tokenStr, expiresAt]
      );
      tokenId = newTokenRes.rows[0].id;

      await client.query(
        `UPDATE attendance_sessions SET current_token_id = $1 WHERE id = $2`,
        [tokenId, sessionId]
      );

      // Audit log
      await client.query(
        `INSERT INTO attendance_logs (action, performed_by, metadata)
         VALUES ('SESSION_STARTED', $1, $2)`,
        [userId, JSON.stringify({ lectureId, sessionId, tokenId })]
      );
    }

    await client.query('COMMIT');

    res.json({
      success: true,
      session_id: sessionId,
      token_id: tokenId,
      token: tokenStr,
      sequence_number: seqNumber,
      expires_at: expiresAt,
    });
  } catch (error: any) {
    await client.query('ROLLBACK');
    console.error('Error starting attendance session:', error);
    res.status(500).json({ success: false, message: 'Internal server error', error: error.message });
  } finally {
    client.release();
  }
};

/**
 * 2. Scan Attendance QR (Student)
 * POST /api/attendance/scan
 * ATOMIC SINGLE-USE TRANSACTION WITH ROW-LEVEL LOCKING
 */
export const scanAttendanceQr = async (req: Request, res: Response): Promise<void> => {
  const client = await pool.connect();
  try {
    const userId = req.user?.id;
    let { token } = req.body;

    if (!token) {
      res.status(400).json({ success: false, error_code: 'INVALID_QR', message: 'QR token is required' });
      return;
    }

    // Strip scheme if present (e.g. attendance://scan?token=xxx)
    if (token.includes('token=')) {
      token = token.split('token=').pop()?.split('&')[0] || token;
    }

    // 1. Verify student identity
    const studentRes = await client.query(
      `SELECT s.id, u.full_name FROM students s JOIN users u ON s.user_id = u.id WHERE s.user_id = $1`,
      [userId]
    );
    if (studentRes.rows.length === 0) {
      res.status(403).json({ success: false, error_code: 'FORBIDDEN', message: 'Student profile not found' });
      return;
    }
    const student = studentRes.rows[0];

    // BEGIN ATOMIC TRANSACTION
    await client.query('BEGIN');

    // 2. Lock and fetch QR token
    const tokenRes = await client.query(
      `SELECT * FROM qr_tokens WHERE token = $1 FOR UPDATE`,
      [token]
    );

    if (tokenRes.rows.length === 0) {
      await client.query('ROLLBACK');
      res.status(400).json({ success: false, error_code: 'INVALID_QR', message: 'This QR code is invalid.' });
      return;
    }
    const qrToken = tokenRes.rows[0];

    // 3. Single-use validation
    if (qrToken.status === 'USED') {
      await client.query('ROLLBACK');
      res.status(400).json({
        success: false,
        error_code: 'QR_ALREADY_USED',
        message: 'This QR code has already been scanned and consumed.',
      });
      return;
    }

    // 4. Expiration check
    if (qrToken.status === 'EXPIRED' || new Date() > new Date(qrToken.expires_at)) {
      await client.query(`UPDATE qr_tokens SET status = 'EXPIRED' WHERE id = $1`, [qrToken.id]);
      await client.query('COMMIT');
      res.status(400).json({
        success: false,
        error_code: 'QR_EXPIRED',
        message: 'This QR code has expired. Please scan the current QR code on the screen.',
      });
      return;
    }

    // 5. Session validation
    const sessionRes = await client.query(
      `SELECT s.*, l.course_id, c.course_name, c.course_code
       FROM attendance_sessions s
       JOIN lectures l ON s.lecture_id = l.id
       JOIN courses c ON l.course_id = c.id
       WHERE s.id = $1`,
      [qrToken.attendance_session_id]
    );

    if (sessionRes.rows.length === 0 || sessionRes.rows[0].status !== 'ACTIVE') {
      await client.query('ROLLBACK');
      res.status(400).json({
        success: false,
        error_code: 'ATTENDANCE_ENDED',
        message: 'Attendance session has ended or is not active.',
      });
      return;
    }
    const session = sessionRes.rows[0];

    // 6. Check enrollment
    const enrollmentRes = await client.query(
      `SELECT 1 FROM enrollments WHERE student_id = $1 AND course_id = $2`,
      [student.id, session.course_id]
    );
    if (enrollmentRes.rows.length === 0) {
      await client.query('ROLLBACK');
      res.status(403).json({
        success: false,
        error_code: 'NOT_ENROLLED',
        message: `You are not enrolled in ${session.course_name}.`,
      });
      return;
    }

    // 7. Check duplicate attendance
    const attendanceCheckRes = await client.query(
      `SELECT 1 FROM attendance WHERE lecture_id = $1 AND student_id = $2`,
      [session.lecture_id, student.id]
    );
    if (attendanceCheckRes.rows.length > 0) {
      await client.query('ROLLBACK');
      res.status(400).json({
        success: false,
        error_code: 'ALREADY_MARKED',
        message: 'You have already marked attendance for this class.',
      });
      return;
    }

    // 8. Atomically consume token
    await client.query(
      `UPDATE qr_tokens SET status = 'USED', used_at = NOW(), used_by = $1 WHERE id = $2`,
      [student.id, qrToken.id]
    );

    // 9. Insert attendance record
    const attendanceRes = await client.query(
      `INSERT INTO attendance (lecture_id, student_id, attendance_session_id, qr_token_id, status, marked_at)
       VALUES ($1, $2, $3, $4, 'PRESENT', NOW())
       RETURNING id, marked_at`,
      [session.lecture_id, student.id, session.id, qrToken.id]
    );
    const attendanceRecord = attendanceRes.rows[0];

    // 10. Atomically generate NEXT QR token
    const nextSeq = qrToken.sequence_number + 1;
    const nextTokenStr = generateSecureToken();
    const nextExpiresAt = new Date(Date.now() + QR_EXPIRY_SECONDS * 1000);

    const nextTokenRes = await client.query(
      `INSERT INTO qr_tokens (attendance_session_id, token, sequence_number, status, expires_at)
       VALUES ($1, $2, $3, 'ACTIVE', $4)
       RETURNING id`,
      [session.id, nextTokenStr, nextSeq, nextExpiresAt]
    );
    const nextTokenId = nextTokenRes.rows[0].id;

    // Point session to new token
    await client.query(
      `UPDATE attendance_sessions SET current_token_id = $1 WHERE id = $2`,
      [nextTokenId, session.id]
    );

    // 11. Audit log
    await client.query(
      `INSERT INTO attendance_logs (attendance_id, action, performed_by, metadata)
       VALUES ($1, 'ATTENDANCE_CREATED', $2, $3)`,
      [
        attendanceRecord.id,
        userId,
        JSON.stringify({
          tokenConsumed: qrToken.token,
          nextSequence: nextSeq,
          studentName: student.full_name,
        }),
      ]
    );

    await client.query('COMMIT');

    res.json({
      success: true,
      attendance_id: attendanceRecord.id,
      course_name: session.course_name,
      course_code: session.course_code,
      student_name: student.full_name,
      marked_at: attendanceRecord.marked_at,
      next_sequence_number: nextSeq,
    });
  } catch (error: any) {
    await client.query('ROLLBACK');
    console.error('Error scanning QR:', error);
    res.status(500).json({ success: false, error_code: 'SERVER_ERROR', message: error.message });
  } finally {
    client.release();
  }
};

/**
 * 3. End Attendance Session (Professor)
 * POST /api/attendance/session/end
 */
export const endAttendanceSession = async (req: Request, res: Response): Promise<void> => {
  const client = await pool.connect();
  try {
    const userId = req.user?.id;
    const { sessionId } = req.body;

    if (!sessionId) {
      res.status(400).json({ success: false, message: 'sessionId is required' });
      return;
    }

    await client.query('BEGIN');

    const sessionRes = await client.query(
      `SELECT s.*, l.professor_id, p.user_id as prof_user_id
       FROM attendance_sessions s
       JOIN lectures l ON s.lecture_id = l.id
       JOIN professors p ON l.professor_id = p.id
       WHERE s.id = $1 FOR UPDATE`,
      [sessionId]
    );

    if (sessionRes.rows.length === 0) {
      await client.query('ROLLBACK');
      res.status(404).json({ success: false, message: 'Session not found' });
      return;
    }

    const session = sessionRes.rows[0];
    if (session.prof_user_id !== userId) {
      await client.query('ROLLBACK');
      res.status(403).json({ success: false, message: 'Unauthorized' });
      return;
    }

    // End session
    await client.query(
      `UPDATE attendance_sessions SET status = 'ENDED', ended_at = NOW() WHERE id = $1`,
      [sessionId]
    );

    // Invalidate active tokens
    await client.query(
      `UPDATE qr_tokens SET status = 'EXPIRED' WHERE attendance_session_id = $1 AND status = 'ACTIVE'`,
      [sessionId]
    );

    // Complete lecture
    await client.query(
      `UPDATE lectures SET status = 'COMPLETED', updated_at = NOW() WHERE id = $1`,
      [session.lecture_id]
    );

    await client.query(
      `INSERT INTO attendance_logs (action, performed_by, metadata)
       VALUES ('SESSION_ENDED', $1, $2)`,
      [userId, JSON.stringify({ sessionId, lectureId: session.lecture_id })]
    );

    await client.query('COMMIT');

    res.json({ success: true, message: 'Attendance session successfully ended' });
  } catch (error: any) {
    await client.query('ROLLBACK');
    console.error('Error ending attendance session:', error);
    res.status(500).json({ success: false, message: 'Internal server error', error: error.message });
  } finally {
    client.release();
  }
};

/**
 * 4. Fetch Active QR & Attendees for Session (Professor Poll/Live View)
 * GET /api/attendance/session/:id/live
 */
export const getLiveSession = async (req: Request, res: Response): Promise<void> => {
  try {
    const { id: sessionId } = req.params;

    const sessionRes = await query(
      `SELECT s.*, l.course_id, c.course_name, c.course_code
       FROM attendance_sessions s
       JOIN lectures l ON s.lecture_id = l.id
       JOIN courses c ON l.course_id = c.id
       WHERE s.id = $1`,
      [sessionId]
    );

    if (sessionRes.rows.length === 0) {
      res.status(404).json({ success: false, message: 'Session not found' });
      return;
    }
    const session = sessionRes.rows[0];

    // Current active token check & auto-rotation on expiration
    let tokenRes = await query(
      `SELECT id, token, sequence_number, status, expires_at
       FROM qr_tokens
       WHERE attendance_session_id = $1 AND status = 'ACTIVE'
       ORDER BY sequence_number DESC LIMIT 1`,
      [sessionId]
    );

    let activeToken = tokenRes.rows[0];

    // Check if the session is ACTIVE and current token is expired (or missing)
    if (session.status === 'ACTIVE') {
      const isExpired = !activeToken || new Date() >= new Date(activeToken.expires_at);

      if (isExpired) {
        // Expire the old token if exists
        if (activeToken) {
          await query(
            `UPDATE qr_tokens SET status = 'EXPIRED' WHERE id = $1`,
            [activeToken.id]
          );
        }

        // Generate next sequence token automatically
        const nextSeq = (activeToken?.sequence_number || 0) + 1;
        const nextTokenStr = generateSecureToken();
        const nextExpiresAt = new Date(Date.now() + QR_EXPIRY_SECONDS * 1000);

        const newTokenRes = await query(
          `INSERT INTO qr_tokens (attendance_session_id, token, sequence_number, status, expires_at)
           VALUES ($1, $2, $3, 'ACTIVE', $4)
           RETURNING id, token, sequence_number, status, expires_at`,
          [sessionId, nextTokenStr, nextSeq, nextExpiresAt]
        );

        activeToken = newTokenRes.rows[0];

        // Update attendance_session current_token_id
        await query(
          `UPDATE attendance_sessions SET current_token_id = $1 WHERE id = $2`,
          [activeToken.id, sessionId]
        );
      }
    }

    // Attendees list
    const attendeesRes = await query(
      `SELECT a.id, a.status, a.marked_at, s.id as student_id, s.roll_number, u.full_name
       FROM attendance a
       JOIN students s ON a.student_id = s.id
       JOIN users u ON s.user_id = u.id
       WHERE a.attendance_session_id = $1
       ORDER BY a.marked_at DESC`,
      [sessionId]
    );

    res.json({
      success: true,
      session: {
        id: session.id,
        lectureId: session.lecture_id,
        status: session.status,
        courseName: session.course_name,
        courseCode: session.course_code,
      },
      currentToken: activeToken || null,
      presentStudents: attendeesRes.rows,
      presentCount: attendeesRes.rows.length,
    });
  } catch (error: any) {
    console.error('Error getting live session:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};
