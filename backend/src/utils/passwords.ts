import crypto from 'crypto';
import { z } from 'zod';

/** bcrypt only reads the first 72 bytes, so longer passwords are refused rather than silently cut. */
export const passwordSchema = z
  .string()
  .min(8, 'use at least 8 characters')
  .refine((p) => Buffer.byteLength(p, 'utf8') <= 72, 'use at most 72 characters');

// No 0/O, 1/l/I: these get read aloud and typed by hand.
const ALPHABET = 'abcdefghjkmnpqrstuvwxyz23456789';

export function temporaryPassword(): string {
  const chars = Array.from({ length: 12 }, () => ALPHABET[crypto.randomInt(ALPHABET.length)]).join('');
  return `${chars.slice(0, 4)}-${chars.slice(4, 8)}-${chars.slice(8)}`;
}
