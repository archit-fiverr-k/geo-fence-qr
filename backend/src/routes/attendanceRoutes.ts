import { Router } from 'express';
import {
  startAttendanceSession,
  scanAttendanceQr,
  endAttendanceSession,
  getLiveSession,
} from '../controllers/attendanceController';
import { authenticateToken, requireRole } from '../middleware/auth';

const router = Router();

router.use(authenticateToken);

// Professor: Start attendance session & generate first QR
router.post('/session/start', requireRole('PROFESSOR'), startAttendanceSession);

// Student: Scan and consume dynamic single-use QR token
router.post('/scan', requireRole('STUDENT'), scanAttendanceQr);

// Professor: End attendance session and invalidate active QR
router.post('/session/end', requireRole('PROFESSOR'), endAttendanceSession);

// Professor: Get live session status, active QR, and attendees
router.get('/session/:id/live', requireRole('PROFESSOR'), getLiveSession);

export default router;
