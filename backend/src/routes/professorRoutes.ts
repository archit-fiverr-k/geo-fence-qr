import { Router } from 'express';
import {
  getProfessorDashboard,
  scheduleClass,
  cancelClass,
  getClassAttendance,
} from '../controllers/professorController';
import { authenticateToken, requireRole } from '../middleware/auth';

const router = Router();

router.use(authenticateToken);
router.use(requireRole('PROFESSOR'));

router.get('/dashboard', getProfessorDashboard);
router.post('/classes', scheduleClass);
router.post('/classes/:id/cancel', cancelClass);
router.get('/classes/:id/attendance', getClassAttendance);

export default router;
