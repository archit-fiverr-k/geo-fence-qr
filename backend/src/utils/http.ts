import { NextFunction, Request, RequestHandler, Response } from 'express';
import { ZodError, ZodSchema } from 'zod';

/** An error that is safe to show to the client. */
export class AppError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export const asyncHandler =
  (fn: (req: Request, res: Response, next: NextFunction) => Promise<unknown>): RequestHandler =>
  (req, res, next) => {
    fn(req, res, next).catch(next);
  };

export function parse<T>(schema: ZodSchema<T>, data: unknown): T {
  const result = schema.safeParse(data);
  if (!result.success) {
    const first = result.error.issues[0];
    const field = first?.path.join('.') || 'request';
    throw new AppError(400, 'VALIDATION_ERROR', `Invalid ${field}: ${first?.message ?? 'bad value'}`);
  }
  return result.data;
}

export function sendError(res: Response, status: number, code: string, message: string): void {
  res.status(status).json({ success: false, error_code: code, message });
}

export function errorHandler(err: any, _req: Request, res: Response, _next: NextFunction): void {
  if (err instanceof AppError) {
    sendError(res, err.status, err.code, err.message);
    return;
  }
  if (err instanceof ZodError) {
    sendError(res, 400, 'VALIDATION_ERROR', 'Invalid request');
    return;
  }
  if (err?.type === 'entity.parse.failed') {
    sendError(res, 400, 'INVALID_JSON', 'Request body is not valid JSON');
    return;
  }
  if (err?.type === 'entity.too.large') {
    sendError(res, 413, 'PAYLOAD_TOO_LARGE', 'Request body is too large');
    return;
  }
  // Postgres: invalid input syntax (e.g. malformed uuid) -> treat as bad request
  if (err?.code === '22P02') {
    sendError(res, 400, 'VALIDATION_ERROR', 'Invalid identifier');
    return;
  }
  console.error('[Unhandled error]', err?.message, err?.stack);
  sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'An unexpected error occurred. Please try again.');
}
