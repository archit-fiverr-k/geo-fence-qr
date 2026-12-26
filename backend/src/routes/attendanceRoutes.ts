import { Router } from 'express';
import {
  endAttendanceSession,
  getLiveSession,
  rotateQrToken,
  scanAttendanceQr,
  startAttendanceSession,
} from '../controllers/attendanceController';
import { authenticateToken, requireApp, requireRole } from '../middleware/auth';
import { scanUserLimiter, userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.use(authenticateToken);

// Student: scan a single-use QR code
router.post('/scan', requireRole('STUDENT'), requireApp, scanUserLimiter, asyncHandler(scanAttendanceQr));

// Professor: session lifecycle
router.post('/session/start', requireRole('PROFESSOR'), userLimiter, asyncHandler(startAttendanceSession));
router.post('/session/rotate', requireRole('PROFESSOR'), userLimiter, asyncHandler(rotateQrToken));
router.post('/session/end', requireRole('PROFESSOR'), userLimiter, asyncHandler(endAttendanceSession));
// Long-poll used by the professor's live screen (about one request per scan).
router.get('/session/:id/live', requireRole('PROFESSOR'), asyncHandler(getLiveSession));

export default router;
