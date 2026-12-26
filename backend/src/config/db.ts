import { Pool, PoolClient, QueryResultRow } from 'pg';
import { env } from './env';

const connectionString = env.databaseUrl;
const isLocal = /@(localhost|127\.0\.0\.1)[:/]/.test(connectionString);

export const pool = new Pool({
  connectionString,
  // Verify the server certificate for remote databases (Neon uses public CAs).
  ssl: isLocal ? false : { rejectUnauthorized: true },
  max: env.dbPoolMax,
  idleTimeoutMillis: 10_000,
  connectionTimeoutMillis: 10_000,
  query_timeout: 15_000,
});

pool.on('error', (err) => {
  console.error('Unexpected error on idle PostgreSQL client', err.message);
});

/** Current UTC wall-clock time, matching the `timestamp without time zone` columns. */
export const NOW_UTC = `(now() AT TIME ZONE 'UTC')`;

export const query = <T extends QueryResultRow = any>(text: string, params?: any[]) =>
  pool.query<T>(text, params);

/** Runs `fn` inside a transaction and always releases the client. */
export async function withTransaction<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    try {
      await client.query('ROLLBACK');
    } catch {
      /* connection may already be broken */
    }
    throw err;
  } finally {
    client.release();
  }
}
