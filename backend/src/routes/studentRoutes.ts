import { Router } from 'express';
import { getAttendanceHistory, getAttendanceSummary, getStudentDashboard } from '../controllers/studentController';
import { authenticateToken, requireRole } from '../middleware/auth';
import { userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.use(authenticateToken, requireRole('STUDENT'), userLimiter);

router.get('/dashboard', asyncHandler(getStudentDashboard));
router.get('/attendance/history', asyncHandler(getAttendanceHistory));
router.get('/attendance/summary', asyncHandler(getAttendanceSummary));

export default router;
