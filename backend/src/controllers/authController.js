import crypto from 'node:crypto';
import User from '../models/User.js';
import { HttpError } from '../utils/httpError.js';
import { mailer } from '../utils/mailer.js';
import { signToken } from '../utils/token.js';
import { EMAIL_PATTERN, requireString } from '../utils/validation.js';

export async function register(req, res) {
  const { name, email, password } = req.body;
  // Types are checked so an object can't be smuggled in as a query operator.
  for (const [field, value] of Object.entries({ name, email, password })) {
    if (value !== undefined && typeof value !== 'string') throw new HttpError(400, `${field} must be a string`);
  }
  const user = await User.create({ name, email, password });
  res.status(201).json({ success: true, data: { user, token: signToken(user) } });
}

export async function login(req, res) {
  const email = requireString(req.body.email, 'Email');
  const password = requireString(req.body.password, 'Password');

  const user = await User.findOne({ email: email.trim().toLowerCase() }).select('+password +tokenVersion');
  if (!user || !(await user.comparePassword(password))) throw new HttpError(401, 'Invalid email or password');

  res.json({ success: true, data: { user, token: signToken(user) } });
}

export function me(req, res) {
  res.json({ success: true, data: { user: req.user } });
}

// ---- Password reset -------------------------------------------------------------------------

const RESET_TTL_MS = 15 * 60 * 1000;
const RESEND_COOLDOWN_MS = 60 * 1000;
const MAX_RESET_ATTEMPTS = 5;
// No 0/O, 1/I/L: easy to read from an email and type on a phone. 31^8 ≈ 2^39 codes.
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const RESET_SENT_MESSAGE =
  'If an account exists for that email, we have sent a reset code. It expires in 15 minutes.';

const newResetCode = () =>
  Array.from({ length: 8 }, () => CODE_ALPHABET[crypto.randomInt(CODE_ALPHABET.length)]).join('');

// Keyed with the server secret and bound to the user, so a leaked database alone can't be
// brute-forced for the short code.
const hashResetCode = (userId, code) =>
  crypto.createHmac('sha256', process.env.JWT_SECRET).update(`password-reset:${userId}:${code}`).digest();

const normalizeCode = (code) => code.toUpperCase().replace(/[^A-Z0-9]/g, '');

async function issueResetCode(email) {
  const user = await User.findOne({ email }).select('+resetCodeExpires');
  if (!user) return;
  // At most one code a minute per account, so this endpoint can't flood an inbox.
  const issuedAt = user.resetCodeExpires ? user.resetCodeExpires.getTime() - RESET_TTL_MS : 0;
  if (Date.now() - issuedAt < RESEND_COOLDOWN_MS) return;

  const code = newResetCode();
  user.resetCodeHash = hashResetCode(user._id, code).toString('hex');
  user.resetCodeExpires = new Date(Date.now() + RESET_TTL_MS);
  user.resetCodeAttempts = 0;
  await user.save();

  await mailer.send({
    to: user.email,
    subject: 'Your Paceify password reset code',
    text: [
      `Hi ${user.name},`,
      '',
      `Your Paceify password reset code is: ${code.slice(0, 4)}-${code.slice(4)}`,
      '',
      'Enter it in the app within 15 minutes. It works once.',
      "If you didn't ask to reset your password, ignore this email: your password stays the same.",
    ].join('\n'),
  });
}

export async function forgotPassword(req, res) {
  const email = requireString(req.body.email, 'Email').trim().toLowerCase();
  if (email.length > 254 || !EMAIL_PATTERN.test(email)) throw new HttpError(400, 'Enter a valid email address');

  // Reply before any lookup: the same answer, in the same time, whether or not the account exists.
  res.json({ success: true, message: RESET_SENT_MESSAGE });
  issueResetCode(email).catch((err) => console.error('Password reset email failed:', err.message));
}

export async function resetPassword(req, res) {
  const email = requireString(req.body.email, 'Email').trim().toLowerCase();
  const code = normalizeCode(requireString(req.body.code, 'Reset code'));
  const password = requireString(req.body.password, 'Password');
  if (password.length < 8 || password.length > 72) {
    throw new HttpError(400, 'Validation failed', { password: 'Password must be 8 to 72 characters' });
  }

  // Every guess spends one attempt atomically before comparing, so parallel requests can't
  // exceed the limit. Unknown email, expired code and wrong code all get the same answer.
  const user = await User.findOneAndUpdate(
    { email, resetCodeExpires: { $gt: new Date() }, resetCodeAttempts: { $lt: MAX_RESET_ATTEMPTS } },
    { $inc: { resetCodeAttempts: 1 } },
    { returnDocument: 'after' },
  ).select('+password +tokenVersion +resetCodeHash');
  const expected = user?.resetCodeHash ? Buffer.from(user.resetCodeHash, 'hex') : null;
  const given = user ? hashResetCode(user._id, code) : null;
  if (!expected || expected.length !== given.length || !crypto.timingSafeEqual(expected, given)) {
    throw new HttpError(400, 'This reset code is invalid or has expired. Request a new one.');
  }

  // The pre-save hook hashes the password, clears the code and bumps tokenVersion,
  // which signs out every existing session.
  user.password = password;
  await user.save();
  res.json({ success: true, message: 'Password updated. Sign in with your new password.' });
}
