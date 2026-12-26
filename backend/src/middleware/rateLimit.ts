import { Request } from 'express';
import rateLimit, { ipKeyGenerator } from 'express-rate-limit';
import { WEB_COOKIE, readCookie } from './auth';

/*
 * A whole classroom usually shares one campus Wi-Fi IP address, so per-IP limits
 * must be generous. Tight limits are applied per authenticated user instead.
 * Note: the in-memory store is per server instance; account lockout in the
 * database is the authoritative brute-force protection for logins.
 */

const ipKey = (req: Request) => ipKeyGenerator(req.ip ?? '0.0.0.0');
const userKey = (req: Request) => (req.user ? `u:${req.user.id}` : `ip:${ipKey(req)}`);

const common = {
  standardHeaders: 'draft-7' as const,
  legacyHeaders: false,
};

/**
 * Coarse protection against unauthenticated floods from a single network.
 * Requests carrying a session token are skipped here: a whole class shares one
 * campus IP, so they are limited per user after authentication instead (a forged
 * token is rejected by signature check before any database work).
 */
export const globalIpLimiter = rateLimit({
  ...common,
  windowMs: 60 * 1000,
  limit: 1000,
  keyGenerator: ipKey,
  skip: (req: Request) =>
    (typeof req.headers.authorization === 'string' && req.headers.authorization.startsWith('Bearer ')) ||
    readCookie(req, WEB_COOKIE) !== null,
  message: { success: false, error_code: 'RATE_LIMIT_EXCEEDED', message: 'Too many requests. Please slow down.' },
});

/** Login attempts per network (a class of 150 logging in at once must pass). */
export const loginIpLimiter = rateLimit({
  ...common,
  windowMs: 15 * 60 * 1000,
  limit: 600,
  keyGenerator: ipKey,
  message: { success: false, error_code: 'AUTH_RATE_LIMIT_EXCEEDED', message: 'Too many login attempts. Please try again later.' },
});

/** Login attempts per identifier + network. */
export const loginIdentifierLimiter = rateLimit({
  ...common,
  windowMs: 15 * 60 * 1000,
  limit: 10,
  keyGenerator: (req: Request) => {
    const id = typeof req.body?.identifier === 'string' ? req.body.identifier.trim().toLowerCase().slice(0, 100) : '';
    return `${ipKey(req)}|${id}`;
  },
  message: { success: false, error_code: 'AUTH_RATE_LIMIT_EXCEEDED', message: 'Too many login attempts. Please try again in 15 minutes.' },
});

/** Per-student scan attempts. Retries on "QR changed" are expected, so allow bursts. */
export const scanUserLimiter = rateLimit({
  ...common,
  windowMs: 60 * 1000,
  limit: 120,
  keyGenerator: userKey,
  message: { success: false, error_code: 'SCAN_RATE_LIMIT_EXCEEDED', message: 'Too many scan attempts. Please wait a moment.' },
});

/** Wrong guesses at the current password. */
export const passwordLimiter = rateLimit({
  ...common,
  windowMs: 15 * 60 * 1000,
  limit: 10,
  keyGenerator: userKey,
  message: { success: false, error_code: 'RATE_LIMIT_EXCEEDED', message: 'Too many attempts. Please try again in 15 minutes.' },
});

/** Registrations per network: several classes may register from one campus address. */
export const registrationLimiter = rateLimit({
  ...common,
  windowMs: 60 * 60 * 1000,
  limit: 400,
  keyGenerator: ipKey,
  message: { success: false, error_code: 'RATE_LIMIT_EXCEEDED', message: 'Too many registrations from this network. Please try again later.' },
});

/** General per-user API budget. */
export const userLimiter = rateLimit({
  ...common,
  windowMs: 60 * 1000,
  limit: 240,
  keyGenerator: userKey,
  message: { success: false, error_code: 'RATE_LIMIT_EXCEEDED', message: 'Too many requests. Please slow down.' },
});
