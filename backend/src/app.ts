import express, { Application, Request, Response, NextFunction } from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import authRoutes from './routes/authRoutes';
import studentRoutes from './routes/studentRoutes';
import professorRoutes from './routes/professorRoutes';
import attendanceRoutes from './routes/attendanceRoutes';
import notificationRoutes from './routes/notificationRoutes';

// Global API Rate Limiter (Protects against DDoS / brute force)
const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 500, // 500 requests per 15 minutes per IP
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error_code: 'RATE_LIMIT_EXCEEDED',
    message: 'Too many requests from this IP. Please try again after 15 minutes.',
  },
});

// Strict Rate Limiter for Authentication (prevents credential brute-forcing)
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 30, // 30 attempts per 15 minutes
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error_code: 'AUTH_RATE_LIMIT_EXCEEDED',
    message: 'Too many login attempts. Please try again in 15 minutes.',
  },
});

// Strict Rate Limiter for QR Scans (prevents token spray attacks)
const scanLimiter = rateLimit({
  windowMs: 1 * 60 * 1000, // 1 minute
  max: 20, // max 20 scan attempts per minute
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error_code: 'SCAN_RATE_LIMIT_EXCEEDED',
    message: 'Scan frequency too high. Please slow down.',
  },
});

export const createApp = (): Application => {
  const app = express();

  // 1. Security Headers (Google / OWASP Standard)
  app.use(
    helmet({
      contentSecurityPolicy: false, // Flutter mobile / web compatible
      crossOriginEmbedderPolicy: false,
    })
  );

  // 2. CORS configuration
  app.use(
    cors({
      origin: '*', // For development; configure specific origins in production
      methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization'],
    })
  );

  // 3. Body Parser with Size Limits (Prevents payload inflation / memory DoS)
  app.use(express.json({ limit: '100kb' }));
  app.use(express.urlencoded({ extended: true, limit: '100kb' }));

  // 4. Global Rate Limiter
  app.use('/api', apiLimiter);

  // 5. Health Check Endpoint
  app.get('/api/health', (req: Request, res: Response) => {
    res.json({
      status: 'ok',
      service: 'University Dynamic QR Attendance Core Service',
      version: '1.0.0-enterprise',
      timestamp: new Date().toISOString(),
    });
  });

  // 6. API Route Handlers with targeted rate limits
  app.use('/api/auth', authLimiter, authRoutes);
  app.use('/api/student', studentRoutes);
  app.use('/api/professor', professorRoutes);
  app.use('/api/attendance/scan', scanLimiter);
  app.use('/api/attendance', attendanceRoutes);
  app.use('/api/notifications', notificationRoutes);

  // 7. 404 Handler
  app.use((req: Request, res: Response) => {
    res.status(404).json({
      success: false,
      error_code: 'NOT_FOUND',
      message: `The endpoint ${req.method} ${req.path} was not found on this server.`,
    });
  });

  // 8. Centralized Global Error Handler (Hides internal stack traces in production)
  app.use((err: any, req: Request, res: Response, next: NextFunction) => {
    console.error('🔥 [Unhandled Server Exception]:', err);
    res.status(err.status || 500).json({
      success: false,
      error_code: err.code || 'INTERNAL_SERVER_ERROR',
      message: process.env.NODE_ENV === 'production'
        ? 'An unexpected error occurred. Please try again later.'
        : err.message || 'Internal server error',
    });
  });

  return app;
};

