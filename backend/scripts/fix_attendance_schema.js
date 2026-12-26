const { Client } = require('pg');
const dotenv = require('dotenv');
const path = require('path');
dotenv.config({ path: path.join(__dirname, '../.env') });

async function run() {
  const client = new Client({
    connectionString: process.env.DATABASE_URL,
    ssl: { rejectUnauthorized: false }
  });
  await client.connect();
  console.log('Connected to Neon PostgreSQL.');

  try {
    await client.query('BEGIN');

    // 1. Ensure attendance_sessions has lecture_id and optional schedule_id / created_by_id
    console.log('Upgrading attendance_sessions table...');
    await client.query(`
      ALTER TABLE attendance_sessions
      ADD COLUMN IF NOT EXISTS lecture_id UUID REFERENCES lectures(id) ON DELETE CASCADE;
    `);

    await client.query(`
      ALTER TABLE attendance_sessions
      ALTER COLUMN schedule_id DROP NOT NULL;
    `);

    await client.query(`
      ALTER TABLE attendance_sessions
      ALTER COLUMN created_by_id DROP NOT NULL;
    `);

    await client.query(`
      ALTER TABLE attendance_sessions
      ALTER COLUMN id SET DEFAULT gen_random_uuid()::text;
    `);

    // 2. Ensure qr_tokens has compatible columns
    console.log('Upgrading qr_tokens table...');
    await client.query(`
      ALTER TABLE qr_tokens
      ADD COLUMN IF NOT EXISTS attendance_session_id TEXT,
      ADD COLUMN IF NOT EXISTS sequence_number INT DEFAULT 1,
      ADD COLUMN IF NOT EXISTS used_at TIMESTAMPTZ,
      ADD COLUMN IF NOT EXISTS used_by TEXT;
    `);

    await client.query(`
      ALTER TABLE qr_tokens
      ALTER COLUMN token_hash DROP NOT NULL;
    `);

    await client.query(`
      ALTER TABLE qr_tokens
      ALTER COLUMN id SET DEFAULT gen_random_uuid()::text;
    `);

    // 3. Ensure attendance_logs has compatible columns and auto-generated UUID
    console.log('Upgrading attendance_logs table...');
    await client.query(`
      ALTER TABLE attendance_logs
      ALTER COLUMN id SET DEFAULT gen_random_uuid();
    `);

    // 4. Create helpful indexes if they don't exist
    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_attendance_sessions_lecture ON attendance_sessions(lecture_id);
      CREATE INDEX IF NOT EXISTS idx_qr_tokens_session_id ON qr_tokens(session_id);
      CREATE INDEX IF NOT EXISTS idx_qr_tokens_token ON qr_tokens(token);
    `);

    await client.query('COMMIT');
    console.log('✅ Schema migration completed successfully!');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('❌ Migration failed:', err);
  } finally {
    await client.end();
  }
}

run();
