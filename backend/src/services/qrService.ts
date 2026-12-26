import crypto from 'crypto';
import { PoolClient } from 'pg';
import { env } from '../config/env';
import { NOW_UTC, query, withTransaction } from '../config/db';

export const QR_URI_PREFIX = 'attendance://scan?token=';
const TOKEN_PATTERN = /^[A-Za-z0-9_-]{43}$/;

export interface ActiveToken {
  id: string;
  token: string;
  generation: number;
  expiresInMs: number;
}

/**
 * The scannable token is an HMAC of the token row id. The database stores only
 * sha256(token), so neither a DB dump nor the audit log can be replayed.
 */
export function deriveToken(tokenId: string): string {
  return crypto.createHmac('sha256', env.qrSecret).update(tokenId).digest('base64url');
}

export function hashToken(token: string): string {
  return crypto.createHash('sha256').update(token).digest('hex');
}

/** Accepts either the bare token or the full `attendance://scan?token=...` URI. */
export function extractToken(raw: string): string | null {
  let value = raw.trim();
  const idx = value.indexOf('token=');
  if (idx >= 0) value = value.slice(idx + 6).split('&')[0];
  try {
    value = decodeURIComponent(value);
  } catch {
    return null;
  }
  return TOKEN_PATTERN.test(value) ? value : null;
}

/**
 * Inserts a new ACTIVE token. A partial unique index guarantees one ACTIVE token
 * per session; if another request already issued one, this returns null.
 */
export async function issueToken(client: PoolClient, sessionId: string, generation: number): Promise<ActiveToken | null> {
  const id = crypto.randomUUID();
  const token = deriveToken(id);
  const hash = hashToken(token);
  const res = await client.query(
    `INSERT INTO qr_tokens (id, session_id, attendance_session_id, token, token_hash, generation, sequence_number, status, expires_at, created_at)
     VALUES ($1, $2, $2, $3, $3, $4, $4, 'ACTIVE', ${NOW_UTC} + make_interval(secs => $5), ${NOW_UTC})
     ON CONFLICT (session_id) WHERE status = 'ACTIVE' DO NOTHING
     RETURNING id, generation, (EXTRACT(EPOCH FROM (expires_at - ${NOW_UTC})) * 1000)::int AS expires_in_ms`,
    [id, sessionId, hash, generation, env.qrTtlSeconds],
  );
  if (res.rows.length === 0) return null;
  return { id, token, generation: res.rows[0].generation, expiresInMs: res.rows[0].expires_in_ms };
}

async function readActiveToken(sessionId: string) {
  const res = await query(
    `SELECT id, generation,
            (EXTRACT(EPOCH FROM (expires_at - ${NOW_UTC})) * 1000)::int AS expires_in_ms
       FROM qr_tokens
      WHERE session_id = $1 AND status = 'ACTIVE'`,
    [sessionId],
  );
  return res.rows[0] as { id: string; generation: number; expires_in_ms: number } | undefined;
}

/**
 * Returns the session's current token, replacing it first if it has expired.
 * Returns null when the session is no longer ACTIVE.
 */
export async function getOrRotateToken(sessionId: string): Promise<ActiveToken | null> {
  const current = await readActiveToken(sessionId);
  if (current && current.expires_in_ms > 0) {
    return { id: current.id, token: deriveToken(current.id), generation: current.generation, expiresInMs: current.expires_in_ms };
  }
  return rotateToken(sessionId, false);
}

/**
 * Replaces the active token. With `force = false` only an expired (or missing)
 * token is replaced. Serialised per session via the session row lock.
 */
export async function rotateToken(sessionId: string, force: boolean): Promise<ActiveToken | null> {
  return withTransaction(async (client) => {
    const session = await client.query(
      `SELECT status::text AS status FROM attendance_sessions WHERE id = $1 FOR UPDATE`,
      [sessionId],
    );
    if (session.rows[0]?.status !== 'ACTIVE') return null;

    await client.query(
      `UPDATE qr_tokens SET status = 'EXPIRED'
        WHERE session_id = $1 AND status = 'ACTIVE' ${force ? '' : `AND expires_at <= ${NOW_UTC}`}`,
      [sessionId],
    );

    // A student scan may have issued a fresh token while we waited for locks.
    const existing = await client.query(
      `SELECT id, generation, (EXTRACT(EPOCH FROM (expires_at - ${NOW_UTC})) * 1000)::int AS expires_in_ms
         FROM qr_tokens WHERE session_id = $1 AND status = 'ACTIVE'`,
      [sessionId],
    );
    if (existing.rows[0]) {
      const r = existing.rows[0];
      return { id: r.id, token: deriveToken(r.id), generation: r.generation, expiresInMs: r.expires_in_ms };
    }

    const max = await client.query(
      `SELECT COALESCE(MAX(generation), 0) AS g FROM qr_tokens WHERE session_id = $1`,
      [sessionId],
    );
    return issueToken(client, sessionId, Number(max.rows[0].g) + 1);
  });
}
