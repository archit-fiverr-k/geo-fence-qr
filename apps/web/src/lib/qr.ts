import crypto from 'crypto';

export const DEFAULT_QR_EXPIRATION_SECONDS = 20;

export function getQrExpirationSeconds(): number {
  const envVal = process.env.QR_EXPIRATION_SECONDS;
  if (envVal) {
    const parsed = parseInt(envVal, 10);
    if (!isNaN(parsed) && parsed > 5) {
      return parsed;
    }
  }
  return DEFAULT_QR_EXPIRATION_SECONDS;
}

export function generateSecureToken(): { token: string; tokenHash: string } {
  // 32 cryptographically random bytes = 64 characters hex (256-bit entropy)
  const token = crypto.randomBytes(32).toString('hex');
  const tokenHash = hashToken(token);
  return { token, tokenHash };
}

export function hashToken(token: string): string {
  return crypto.createHash('sha256').update(token).digest('hex');
}
