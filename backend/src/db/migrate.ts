/**
 * Idempotent, additive migration for the production attendance schema.
 * Safe to run repeatedly:  npm run db:migrate
 *
 * Uses DIRECT_URL (non-pooled) when available, as recommended for DDL on Neon.
 */
import dotenv from 'dotenv';
import { Client } from 'pg';

dotenv.config();

const STEPS: Array<[string, string]> = [
  [
    'users: session revocation + login lockout columns',
    `ALTER TABLE users
       ADD COLUMN IF NOT EXISTS token_version INTEGER NOT NULL DEFAULT 0,
       ADD COLUMN IF NOT EXISTS failed_login_attempts INTEGER NOT NULL DEFAULT 0,
       ADD COLUMN IF NOT EXISTS locked_until TIMESTAMPTZ,
       ADD COLUMN IF NOT EXISTS last_login_at TIMESTAMPTZ`,
  ],
  [
    'attendance_sessions: geofence columns',
    `ALTER TABLE attendance_sessions
       ADD COLUMN IF NOT EXISTS geofence_lat DOUBLE PRECISION,
       ADD COLUMN IF NOT EXISTS geofence_lng DOUBLE PRECISION,
       ADD COLUMN IF NOT EXISTS geofence_radius_m INTEGER`,
  ],
  [
    'attendance: scan location evidence',
    `ALTER TABLE attendance
       ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
       ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION,
       ADD COLUMN IF NOT EXISTS accuracy_m DOUBLE PRECISION,
       ADD COLUMN IF NOT EXISTS distance_m DOUBLE PRECISION`,
  ],
  [
    'expire duplicate ACTIVE tokens (keep newest per session)',
    `UPDATE qr_tokens t SET status = 'EXPIRED'
      WHERE t.status = 'ACTIVE'
        AND EXISTS (SELECT 1 FROM qr_tokens n
                     WHERE n.session_id = t.session_id AND n.status = 'ACTIVE'
                       AND (n.generation > t.generation OR (n.generation = t.generation AND n.id > t.id)))`,
  ],
  [
    'end duplicate ACTIVE sessions (keep newest per lecture)',
    `UPDATE attendance_sessions s SET status = 'ENDED', ended_at = (now() AT TIME ZONE 'UTC')
      WHERE s.status = 'ACTIVE' AND s.lecture_id IS NOT NULL
        AND EXISTS (SELECT 1 FROM attendance_sessions n
                     WHERE n.lecture_id = s.lecture_id AND n.status = 'ACTIVE' AND n.started_at > s.started_at)`,
  ],
  [
    'unique: one ACTIVE token per session',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_qr_tokens_one_active_per_session
       ON qr_tokens (session_id) WHERE status = 'ACTIVE'`,
  ],
  [
    'unique: token hash',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_qr_tokens_token_hash ON qr_tokens (token_hash) WHERE token_hash IS NOT NULL`,
  ],
  [
    'unique: one ACTIVE session per lecture',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_attendance_sessions_one_active_per_lecture
       ON attendance_sessions (lecture_id) WHERE status = 'ACTIVE'`,
  ],
  [
    'index: attendance by session',
    `CREATE INDEX IF NOT EXISTS idx_attendance_session ON attendance (attendance_session_id)`,
  ],
  [
    'index: attendance by student',
    `CREATE INDEX IF NOT EXISTS idx_attendance_student ON attendance (student_id)`,
  ],
  [
    'index: lectures by professor/date',
    `CREATE INDEX IF NOT EXISTS idx_lectures_professor_date ON lectures (professor_id, class_date)`,
  ],
  [
    'index: lectures by course',
    `CREATE INDEX IF NOT EXISTS idx_lectures_course ON lectures (course_id)`,
  ],
  [
    'index: enrollments by course',
    `CREATE INDEX IF NOT EXISTS idx_enrollments_course ON enrollments (course_id)`,
  ],
  [
    'index: students roll number',
    `CREATE INDEX IF NOT EXISTS idx_students_roll_number_lower ON students (LOWER(roll_number))`,
  ],
  [
    'index: users email (case-insensitive)',
    `CREATE INDEX IF NOT EXISTS idx_users_email_lower ON users (LOWER(email))`,
  ],
  [
    'lectures: target year / section (classes are scheduled to a batch)',
    `ALTER TABLE lectures
       ADD COLUMN IF NOT EXISTS target_year VARCHAR(20),
       ADD COLUMN IF NOT EXISTS target_section VARCHAR(10)`,
  ],
  [
    'backfill target year from the course year',
    `UPDATE lectures l SET target_year = c.year
       FROM courses c
      WHERE c.id = l.course_id AND l.target_year IS NULL
        AND c.year IN ('1st Year', '2nd Year', '3rd Year', '4th Year')`,
  ],
  [
    'index: lectures by audience/date',
    `CREATE INDEX IF NOT EXISTS idx_lectures_target ON lectures (target_year, class_date)`,
  ],
  [
    'index: students by year/section',
    `CREATE INDEX IF NOT EXISTS idx_students_year_section ON students (year, section)`,
  ],
  [
    'fix lectures stuck in ATTENDANCE_OPEN without an active session',
    `UPDATE lectures l SET status = 'SCHEDULED', updated_at = now()
      WHERE l.status = 'ATTENDANCE_OPEN'
        AND NOT EXISTS (SELECT 1 FROM attendance_sessions s WHERE s.lecture_id = l.id AND s.status = 'ACTIVE')`,
  ],
  [
    'attendance: hashed id of the phone that marked it',
    `ALTER TABLE attendance ADD COLUMN IF NOT EXISTS device_hash VARCHAR(64)`,
  ],
  [
    'unique: one student per phone per lecture',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_attendance_lecture_device
       ON attendance (lecture_id, device_hash) WHERE device_hash IS NOT NULL`,
  ],
  [
    'professors: head of department flag',
    `ALTER TABLE professors ADD COLUMN IF NOT EXISTS is_hod BOOLEAN NOT NULL DEFAULT false`,
  ],
  [
    'users: separate web sign-in + forced password change',
    `ALTER TABLE users
       ADD COLUMN IF NOT EXISTS web_token_version INTEGER NOT NULL DEFAULT 0,
       ADD COLUMN IF NOT EXISTS must_change_password BOOLEAN NOT NULL DEFAULT false`,
  ],
  [
    'student registrations awaiting HOD approval',
    `CREATE TABLE IF NOT EXISTS student_registrations (
       id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
       full_name TEXT NOT NULL,
       email TEXT NOT NULL,
       roll_number VARCHAR(30) NOT NULL,
       department_id TEXT NOT NULL REFERENCES departments(id) ON DELETE CASCADE,
       year VARCHAR(20) NOT NULL,
       section VARCHAR(10) NOT NULL,
       password_hash TEXT NOT NULL,
       status VARCHAR(10) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
       reject_reason TEXT,
       reviewed_by TEXT REFERENCES users(id) ON DELETE SET NULL,
       reviewed_at TIMESTAMPTZ,
       created_at TIMESTAMPTZ NOT NULL DEFAULT now()
     )`,
  ],
  [
    'unique: one pending registration per email',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_student_registrations_pending_email
       ON student_registrations (LOWER(email)) WHERE status = 'PENDING'`,
  ],
  [
    'unique: one pending registration per roll number',
    `CREATE UNIQUE INDEX IF NOT EXISTS uq_student_registrations_pending_roll
       ON student_registrations (LOWER(roll_number)) WHERE status = 'PENDING'`,
  ],
  [
    'index: registrations by department/status',
    `CREATE INDEX IF NOT EXISTS idx_student_registrations_dept ON student_registrations (department_id, status)`,
  ],
  [
    'students: first day that counts toward attendance (empty = every class)',
    `ALTER TABLE students ADD COLUMN IF NOT EXISTS attendance_from DATE`,
  ],
  [
    'students approved before this column existed: count from their approval',
    `UPDATE students s SET attendance_from = (r.reviewed_at AT TIME ZONE 'Asia/Kolkata')::date
       FROM users u, student_registrations r
      WHERE u.id = s.user_id AND LOWER(r.email) = LOWER(u.email) AND r.status = 'APPROVED'
        AND s.attendance_from IS NULL`,
  ],
  [
    'legacy plaintext tokens: hash any remaining values',
    `UPDATE qr_tokens SET status = 'EXPIRED' WHERE token_hash IS NULL AND status = 'ACTIVE'`,
  ],
];

async function main() {
  const connectionString = process.env.DIRECT_URL || process.env.DATABASE_URL;
  if (!connectionString) throw new Error('Set DIRECT_URL or DATABASE_URL');
  const isLocal = /@(localhost|127\.0\.0\.1)[:/]/.test(connectionString);
  const client = new Client({ connectionString, ssl: isLocal ? false : { rejectUnauthorized: true } });
  await client.connect();
  try {
    await client.query('BEGIN');
    for (const [name, sql] of STEPS) {
      const r = await client.query(sql);
      console.log(`  ✓ ${name}${r.rowCount ? ` (${r.rowCount} rows)` : ''}`);
    }
    await client.query('COMMIT');
    console.log('Migration complete.');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  console.error('Migration failed:', err.message);
  process.exit(1);
});
