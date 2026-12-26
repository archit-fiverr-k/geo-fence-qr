import { Router } from 'express';
import { getNotifications, markAllRead, markRead } from '../controllers/notificationController';
import { authenticateToken } from '../middleware/auth';
import { userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.use(authenticateToken, userLimiter);

router.get('/', asyncHandler(getNotifications));
router.post('/read-all', asyncHandler(markAllRead));
router.post('/:id/read', asyncHandler(markRead));

export default router;
