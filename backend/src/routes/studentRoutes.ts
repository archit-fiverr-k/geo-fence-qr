import { Router } from 'express';
import {
  getStudentDashboard,
  getAttendanceHistory,
  getAttendanceSummary,
} from '../controllers/studentController';
import { authenticateToken, requireRole } from '../middleware/auth';

const router = Router();

router.use(authenticateToken);
router.use(requireRole('STUDENT'));

router.get('/dashboard', getStudentDashboard);
router.get('/attendance/history', getAttendanceHistory);
router.get('/attendance/summary', getAttendanceSummary);

export default router;
