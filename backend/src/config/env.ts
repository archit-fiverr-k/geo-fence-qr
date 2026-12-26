import crypto from 'crypto';
import dotenv from 'dotenv';

dotenv.config();

const isProduction = process.env.NODE_ENV === 'production' || !!process.env.VERCEL;

function required(name: string): string {
  const value = process.env[name];
  if (!value || value.trim() === '') {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value.trim();
}

function int(name: string, fallback: number, min: number, max: number): number {
  const raw = process.env[name];
  const parsed = raw ? parseInt(raw, 10) : fallback;
  if (Number.isNaN(parsed)) return fallback;
  return Math.min(Math.max(parsed, min), max);
}

function bool(name: string, fallback: boolean): boolean {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  return ['1', 'true', 'yes', 'on'].includes(raw.toLowerCase());
}

const jwtSecret = required('JWT_SECRET');
if (jwtSecret.length < 32) {
  throw new Error('JWT_SECRET must be at least 32 characters long.');
}

export const env = {
  isProduction,
  port: int('PORT', 5000, 1, 65535),
  databaseUrl: required('DATABASE_URL'),
  dbPoolMax: int('DB_POOL_MAX', process.env.VERCEL ? 3 : 10, 1, 50),

  jwtSecret,
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '7d',
  jwtIssuer: 'university-attendance-api',
  jwtAudience: 'university-attendance-app',

  // Secret used to derive QR tokens. Only token hashes are stored in the DB,
  // so a database leak alone never reveals a scannable token.
  qrSecret:
    process.env.QR_TOKEN_SECRET && process.env.QR_TOKEN_SECRET.length >= 32
      ? process.env.QR_TOKEN_SECRET
      : crypto.createHmac('sha256', jwtSecret).update('qr-token-secret-v1').digest('hex'),

  // How long a QR code stays valid if nobody scans it.
  qrTtlSeconds: int('QR_EXPIRATION_SECONDS', 20, 5, 120),

  // Geofence settings
  geofenceRequired: bool('GEOFENCE_REQUIRED', true),
  geofenceDefaultRadiusM: int('GEOFENCE_RADIUS_M', 100, 20, 1000),
  geofenceMinRadiusM: 20,
  geofenceMaxRadiusM: 1000,
  maxLocationAccuracyM: int('MAX_LOCATION_ACCURACY_M', 100, 10, 1000),

  // Institution timezone, used to decide what "today" means for lectures.
  appTimezone: process.env.APP_TIMEZONE || 'Asia/Kolkata',

  // Login lockout
  maxFailedLogins: int('MAX_FAILED_LOGINS', 5, 3, 20),
  lockoutMinutes: int('LOCKOUT_MINUTES', 15, 1, 1440),

  // Comma-separated list of allowed browser origins. Mobile apps don't need CORS.
  corsOrigins: (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean),
};
