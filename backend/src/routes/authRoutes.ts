import { Router } from 'express';
import { changePassword, getMe, login, logout, webLogin } from '../controllers/authController';
import { authenticateAllowingTemporaryPassword } from '../middleware/auth';
import { loginIdentifierLimiter, loginIpLimiter, passwordLimiter, userLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.post('/login', loginIpLimiter, loginIdentifierLimiter, asyncHandler(login));
router.post('/web/login', loginIpLimiter, loginIdentifierLimiter, asyncHandler(webLogin));
router.get('/me', authenticateAllowingTemporaryPassword, userLimiter, asyncHandler(getMe));
router.post('/logout', authenticateAllowingTemporaryPassword, asyncHandler(logout));
router.post('/change-password', authenticateAllowingTemporaryPassword, passwordLimiter, asyncHandler(changePassword));

export default router;
