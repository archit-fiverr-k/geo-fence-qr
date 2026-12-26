import { Router } from 'express';
import { getRegistrationOptions, register } from '../controllers/registrationController';
import { registrationLimiter } from '../middleware/rateLimit';
import { asyncHandler } from '../utils/http';

const router = Router();

router.get('/options', asyncHandler(getRegistrationOptions));
router.post('/', registrationLimiter, asyncHandler(register));

export default router;
