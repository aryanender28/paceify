import { HttpError } from '../utils/httpError.js';

export function notFound(req, _res, next) {
  next(new HttpError(404, `Route not found: ${req.method} ${req.originalUrl}`));
}

// Every error leaves as { success: false, message, errors? }.
export function errorHandler(err, _req, res, _next) {
  let status = err.status || err.statusCode || 500;
  let message = err.message;
  let errors = err instanceof HttpError ? err.errors : undefined;

  if (err.name === 'ValidationError') {
    status = 400;
    message = 'Validation failed';
    errors = Object.fromEntries(
      Object.values(err.errors).map((e) => [e.path, e.name === 'CastError' ? `Invalid value for ${e.path}` : e.message]),
    );
  } else if (err.name === 'CastError') {
    status = 400;
    message = `Invalid value for ${err.path}`;
  } else if (err.code === 11000) {
    status = 409;
    const field = Object.keys(err.keyValue ?? { value: 1 })[0];
    message = `${field[0].toUpperCase()}${field.slice(1)} is already in use`;
  } else if (err.type === 'entity.parse.failed') {
    message = 'Malformed JSON body';
  }

  if (status >= 500) {
    console.error(err);
    message = 'Internal server error';
    errors = undefined;
  }

  res.status(status).json({ success: false, message, ...(errors && { errors }) });
}
