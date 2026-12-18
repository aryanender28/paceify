import User from '../models/User.js';
import { HttpError } from '../utils/httpError.js';
import { verifyToken } from '../utils/token.js';
import { OBJECT_ID } from '../utils/validation.js';

// Verifies the Bearer JWT and loads the user. All ownership checks use req.user, never client input.
export async function protect(req, _res, next) {
  const [scheme, token] = (req.headers.authorization || '').split(' ');
  if (scheme !== 'Bearer' || !token) throw new HttpError(401, 'Authentication required');

  let payload;
  try {
    payload = verifyToken(token);
  } catch {
    throw new HttpError(401, 'Invalid or expired token');
  }
  if (!OBJECT_ID.test(payload.sub ?? '')) throw new HttpError(401, 'Invalid or expired token');

  const user = await User.findById(payload.sub).select('+tokenVersion');
  if (!user) throw new HttpError(401, 'User no longer exists');
  if (payload.tv !== user.tokenVersion) throw new HttpError(401, 'Session expired, please log in again');

  req.user = user;
  next();
}
