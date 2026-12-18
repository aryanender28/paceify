import { Router } from 'express';
import { changePassword, updateProfile } from '../controllers/userController.js';
import { protect } from '../middleware/authMiddleware.js';

const router = Router();

router.use(protect);
router.put('/profile', updateProfile);
router.put('/password', changePassword);

export default router;
