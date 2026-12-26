import { Router } from 'express';
import {
  approveRegistrations,
  createProfessor,
  getCourses,
  getProfessors,
  getRegistrations,
  getReport,
  getStudents,
  getSummary,
  rejectRegistrations,
  resetProfessorPassword,
  resetStudentPassword,
  setProfessorSubjects,
  updateProfessor,
  updateStudent,
} from '../controllers/hodController';
import { authenticateToken, requireHod, requireRole } from '../middleware/auth';
import { userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.use(authenticateToken, requireRole('PROFESSOR'), requireHod, userLimiter);

router.get('/summary', asyncHandler(getSummary));

router.get('/registrations', asyncHandler(getRegistrations));
router.post('/registrations/approve', asyncHandler(approveRegistrations));
router.post('/registrations/reject', asyncHandler(rejectRegistrations));

router.get('/students', asyncHandler(getStudents));
router.post('/students/:id', asyncHandler(updateStudent));
router.post('/students/:id/reset-password', asyncHandler(resetStudentPassword));

router.get('/professors', asyncHandler(getProfessors));
router.post('/professors', asyncHandler(createProfessor));
router.post('/professors/:id', asyncHandler(updateProfessor));
router.post('/professors/:id/reset-password', asyncHandler(resetProfessorPassword));
router.post('/professors/:id/subjects', asyncHandler(setProfessorSubjects));

router.get('/courses', asyncHandler(getCourses));
router.get('/report', asyncHandler(getReport));

export default router;
