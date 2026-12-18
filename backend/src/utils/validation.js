import { HttpError } from './httpError.js';

// Date-times must carry an explicit timezone (Z or ±hh:mm) so the server never guesses one.
const ISO_DATETIME = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})$/;

export const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export const OBJECT_ID = /^[a-f\d]{24}$/i;

export function parseIsoDate(value, field) {
  if (typeof value !== 'string' || !ISO_DATETIME.test(value) || Number.isNaN(Date.parse(value)) || !isRealDate(value)) {
    throw new HttpError(400, `${field} must be an ISO 8601 date-time with timezone, e.g. 2026-12-20T09:30:00Z`);
  }
  return new Date(value);
}

// JS rolls impossible dates over (Feb 31 -> Mar 3) instead of rejecting them.
function isRealDate(value) {
  const [y, m, d] = value.slice(0, 10).split('-').map(Number);
  const date = new Date(Date.UTC(y, m - 1, d));
  return date.getUTCMonth() === m - 1 && date.getUTCDate() === d;
}

// Copies only whitelisted keys, so clients can never set fields like `user` or `password`.
export const pick = (obj, keys) =>
  Object.fromEntries(keys.filter((k) => Object.hasOwn(obj, k)).map((k) => [k, obj[k]]));

export function requireString(value, field) {
  if (typeof value !== 'string' || !value.trim()) throw new HttpError(400, `${field} is required`);
  return value;
}

export const escapeRegex = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
