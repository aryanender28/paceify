import User from '../models/User.js';
import { HttpError } from '../utils/httpError.js';
import { signToken } from '../utils/token.js';
import { pick, requireString } from '../utils/validation.js';

const PROFILE_FIELDS = ['name', 'email', 'dailyCapacityMinutes'];

export async function updateProfile(req, res) {
  const updates = pick(req.body, PROFILE_FIELDS);
  if (!Object.keys(updates).length) throw new HttpError(400, `Provide at least one of: ${PROFILE_FIELDS.join(', ')}`);
  if (updates.email !== undefined && typeof updates.email !== 'string') throw new HttpError(400, 'email must be a string');

  Object.assign(req.user, updates);
  await req.user.save();
  res.json({ success: true, data: { user: req.user } });
}

export async function changePassword(req, res) {
  const currentPassword = requireString(req.body.currentPassword, 'Current password');
  const newPassword = requireString(req.body.newPassword, 'New password');

  const user = await User.findById(req.user._id).select('+password +tokenVersion');
  if (!(await user.comparePassword(currentPassword))) throw new HttpError(400, 'Current password is incorrect');

  user.password = newPassword;
  await user.save();
  // Older tokens are now rejected by authMiddleware, so hand back a fresh one.
  res.json({ success: true, message: 'Password updated', data: { token: signToken(user) } });
}
