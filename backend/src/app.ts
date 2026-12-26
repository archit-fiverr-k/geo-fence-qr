import express, { Application, Request, Response } from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { env } from './config/env';
import { query } from './config/db';
import authRoutes from './routes/authRoutes';
import studentRoutes from './routes/studentRoutes';
import professorRoutes from './routes/professorRoutes';
import attendanceRoutes from './routes/attendanceRoutes';
import notificationRoutes from './routes/notificationRoutes';
import registrationRoutes from './routes/registrationRoutes';
import hodRoutes from './routes/hodRoutes';
import { globalIpLimiter } from './middleware/rateLimit';
import { asyncHandler, errorHandler, sendError } from './utils/http';

export const createApp = (): Application => {
  const app = express();

  // Behind the Vercel proxy: trust exactly one hop when reading req.ip.
  app.set('trust proxy', 1);
  app.disable('x-powered-by');

  app.use(helmet());

  // The mobile app does not need CORS; browsers are allowed only from configured origins.
  app.use(
    cors({
      origin: env.corsOrigins.length > 0 ? env.corsOrigins : false,
      methods: ['GET', 'POST'],
      allowedHeaders: ['Content-Type', 'Authorization'],
      maxAge: 600,
    }),
  );

  app.use(express.json({ limit: '20kb' }));

  // Responses carry personal data and live QR tokens, so they must never be cached.
  app.use('/api', (_req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });
  app.use('/api', globalIpLimiter);

  app.get('/', (_req: Request, res: Response) => {
    res.json({ status: 'ok', service: 'University Attendance API' });
  });
  app.get(
    '/api/health',
    asyncHandler(async (_req, res) => {
      await query('SELECT 1');
      res.json({ status: 'ok', database: 'ok', timestamp: new Date().toISOString() });
    }),
  );

  app.use('/api/auth', authRoutes);
  app.use('/api/student', studentRoutes);
  app.use('/api/professor', professorRoutes);
  app.use('/api/attendance', attendanceRoutes);
  app.use('/api/notifications', notificationRoutes);
  app.use('/api/registrations', registrationRoutes);
  app.use('/api/hod', hodRoutes);

  app.use((_req: Request, res: Response) => {
    sendError(res, 404, 'NOT_FOUND', 'Endpoint not found');
  });
  app.use(errorHandler);

  return app;
};
