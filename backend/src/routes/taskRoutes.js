import { Router } from 'express';
import {
  createTask,
  deleteTask,
  getTask,
  listTasks,
  setTaskCompletion,
  updateTask,
} from '../controllers/taskController.js';
import { protect } from '../middleware/authMiddleware.js';
import { HttpError } from '../utils/httpError.js';
import { OBJECT_ID } from '../utils/validation.js';

const router = Router();

router.use(protect);
router.param('id', (_req, _res, next, id) => next(OBJECT_ID.test(id) ? undefined : new HttpError(400, 'Invalid task id')));

router.route('/').get(listTasks).post(createTask);
router.route('/:id').get(getTask).put(updateTask).delete(deleteTask);
router.patch('/:id/complete', setTaskCompletion);

export default router;
