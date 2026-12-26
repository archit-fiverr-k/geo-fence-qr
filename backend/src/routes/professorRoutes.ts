import { Router } from 'express';
import {
  cancelClass,
  getClassAttendance,
  getProfessorCourses,
  getProfessorDashboard,
  getYearGroups,
  scheduleClass,
} from '../controllers/professorController';
import { authenticateToken, requireRole } from '../middleware/auth';
import { userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.use(authenticateToken, requireRole('PROFESSOR'), userLimiter);

router.get('/dashboard', asyncHandler(getProfessorDashboard));
router.get('/courses', asyncHandler(getProfessorCourses));
router.get('/years', asyncHandler(getYearGroups));
router.post('/classes', asyncHandler(scheduleClass));
router.post('/classes/:id/cancel', asyncHandler(cancelClass));
router.get('/classes/:id/attendance', asyncHandler(getClassAttendance));

export default router;
