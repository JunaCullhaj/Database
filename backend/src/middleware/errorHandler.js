export function errorHandler(err, req, res, next) {
  // Centralized error handling so routes can throw errors or pass them via next(err).
  // In production you may want to hide stack traces and log to a file/monitoring system.
  if (res.headersSent) {
    return next(err);
  }

  const status = err.status || 500;
  const message = err.message || "Internal Server Error";

  // eslint-disable-next-line no-console
  console.error("[ERROR]", status, message, err.stack || "");

  res.status(status).json({
    error: {
      message,
      // Only include details in non-production environments
      ...(process.env.NODE_ENV !== "production" ? { details: err.details } : {}),
    },
  });
}
