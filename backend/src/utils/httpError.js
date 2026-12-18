// An error with an HTTP status; errorMiddleware turns it into a JSON response.
export class HttpError extends Error {
  constructor(status, message, errors) {
    super(message);
    this.status = status;
    this.errors = errors;
  }
}
