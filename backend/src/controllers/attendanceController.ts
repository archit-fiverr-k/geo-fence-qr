import crypto from 'crypto';
import { Request, Response } from 'express';
import { z } from 'zod';
import { env } from '../config/env';
import { NOW_UTC, query, withTransaction } from '../config/db';
import { AppError, parse } from '../utils/http';
import { assertInsideGeofence, requireTrustedLocation } from '../utils/haversine';
import {
  ActiveToken,
  QR_URI_PREFIX,
  extractToken,
  getOrRotateToken,
  hashToken,
  issueToken,
  rotateToken,
} from '../services/qrService';
import { ELIGIBLE, audienceLabel, eligibleCount } from '../services/eligibility';

const uuid = z.guid();

const locationFields = {
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  accuracy: z.number().min(0).max(100000).optional(),
  isMocked: z.boolean().optional(),
};

const startSchema = z.object({
  lectureId: uuid,
  radiusM: z.number().int().min(env.geofenceMinRadiusM).max(env.geofenceMaxRadiusM).optional(),
  ...locationFields,
});

const scanSchema = z.object({
  token: z.string().min(10).max(300),
  // Stable per-phone id from the app. Optional in the schema so older apps get a clear "update" message.
  deviceId: z.string().trim().min(8).max(200).optional(),
  ...locationFields,
});

/** Only a keyed hash of the phone id is stored, so the raw id never sits in the database. */
function hashDeviceId(deviceId: string): string {
  return crypto.createHmac('sha256', env.qrSecret).update(`device:${deviceId}`).digest('hex');
}

const DEVICE_INDEX = 'uq_attendance_lecture_device';
const deviceAlreadyUsed = () =>
  new AppError(
    409,
    'DEVICE_ALREADY_USED',
    'This phone has already marked another student present in this class. Each student must scan with their own phone.',
  );

const sessionBodySchema = z.object({ sessionId: uuid });

const liveQuerySchema = z.object({
  since: z.coerce.number().int().min(0).optional(),
  wait: z.enum(['0', '1']).optional(),
});

const LONG_POLL_MS = 8000;
const POLL_INTERVAL_MS = 200;

function tokenPayload(t: ActiveToken | null) {
  if (!t) return null;
  return {
    token: t.token,
    qr_data: QR_URI_PREFIX + t.token,
    sequence_number: t.generation,
    expires_in_ms: Math.max(0, t.expiresInMs),
    ttl_seconds: env.qrTtlSeconds,
  };
}

/** Loads a session and verifies the calling professor owns its lecture. */
async function loadOwnedSession(sessionId: string, professorId: string) {
  const res = await query(
    `SELECT s.id, s.status::text AS status, s.lecture_id, s.geofence_radius_m,
            c.course_name, c.course_code, l.course_id, l.target_year, l.target_section, l.classroom
       FROM attendance_sessions s
       JOIN lectures l ON l.id = s.lecture_id
       JOIN courses c ON c.id = l.course_id
      WHERE s.id = $1 AND l.professor_id = $2`,
    [sessionId, professorId],
  );
  if (res.rows.length === 0) {
    throw new AppError(404, 'SESSION_NOT_FOUND', 'Attendance session not found');
  }
  return res.rows[0];
}

/**
 * POST /api/attendance/session/start  (Professor)
 * Opens (or resumes) the attendance session for a lecture held today and
 * records the professor's location as the classroom geofence centre.
 * Laptops have no GPS, so a class started from the website has no location
 * check. That is decided by the kind of session, never by the request body.
 */
export const startAttendanceSession = async (req: Request, res: Response): Promise<void> => {
  const body = parse(startSchema, req.body);
  const professorId = req.user!.professorId!;

  const lectureRes = await query(
    `SELECT l.id, l.status, l.course_id, c.course_name, c.course_code,
            (l.class_date = (now() AT TIME ZONE $3)::date) AS is_today
       FROM lectures l JOIN courses c ON c.id = l.course_id
      WHERE l.id = $1 AND l.professor_id = $2`,
    [body.lectureId, professorId, env.appTimezone],
  );
  const lecture = lectureRes.rows[0];
  if (!lecture) throw new AppError(404, 'LECTURE_NOT_FOUND', 'Lecture not found');
  if (lecture.status === 'CANCELLED') throw new AppError(409, 'LECTURE_CANCELLED', 'This lecture was cancelled.');
  if (lecture.status === 'COMPLETED') {
    throw new AppError(409, 'LECTURE_COMPLETED', 'Attendance for this lecture has already been closed.');
  }

  // Resume an already-running session (e.g. app restarted on the professor's phone).
  const active = await query(
    `SELECT id, geofence_radius_m FROM attendance_sessions WHERE lecture_id = $1 AND status = 'ACTIVE'`,
    [body.lectureId],
  );
  if (active.rows[0]) {
    const sessionId = active.rows[0].id;
    const token = await getOrRotateToken(sessionId);
    res.json({
      success: true,
      resumed: true,
      session_id: sessionId,
      geofence_radius_m: active.rows[0].geofence_radius_m,
      eligible_count: await eligibleCount(body.lectureId),
      ...tokenPayload(token),
    });
    return;
  }

  if (!lecture.is_today) {
    throw new AppError(409, 'NOT_TODAY', 'Attendance can only be taken on the day of the lecture.');
  }

  let geofence: { lat: number; lng: number; radiusM: number } | null = null;
  const fromWeb = req.user!.channel === 'web';
  const hasLocation = body.latitude !== undefined && body.longitude !== undefined;
  if (!fromWeb && (env.geofenceRequired || hasLocation)) {
    const loc = requireTrustedLocation(body);
    geofence = { lat: loc.latitude, lng: loc.longitude, radiusM: body.radiusM ?? env.geofenceDefaultRadiusM };
  }

  const result = await withTransaction(async (client) => {
    await client.query(`SELECT id FROM lectures WHERE id = $1 FOR UPDATE`, [body.lectureId]);

    const again = await client.query(
      `SELECT id FROM attendance_sessions WHERE lecture_id = $1 AND status = 'ACTIVE'`,
      [body.lectureId],
    );
    if (again.rows[0]) return { sessionId: again.rows[0].id as string, token: null as ActiveToken | null, resumed: true };

    const sessionRes = await client.query(
      `INSERT INTO attendance_sessions
         (id, lecture_id, created_by_id, status, started_at, qr_refresh_seconds, created_at, updated_at,
          geofence_lat, geofence_lng, geofence_radius_m)
       VALUES (gen_random_uuid()::text, $1, $2, 'ACTIVE', ${NOW_UTC}, $3, ${NOW_UTC}, ${NOW_UTC}, $4, $5, $6)
       RETURNING id`,
      [body.lectureId, req.user!.id, env.qrTtlSeconds, geofence?.lat ?? null, geofence?.lng ?? null, geofence?.radiusM ?? null],
    );
    const sessionId: string = sessionRes.rows[0].id;

    await client.query(
      `UPDATE lectures SET status = 'ATTENDANCE_OPEN', updated_at = now() WHERE id = $1`,
      [body.lectureId],
    );
    const token = await issueToken(client, sessionId, 1);
    await client.query(
      `INSERT INTO attendance_logs (action, performed_by, metadata) VALUES ('SESSION_STARTED', $1, $2)`,
      [req.user!.id, JSON.stringify({ lectureId: body.lectureId, sessionId, geofenceRadiusM: geofence?.radiusM ?? null, startedFrom: req.user!.channel })],
    );
    return { sessionId, token, resumed: false };
  });

  const token = result.token ?? (await getOrRotateToken(result.sessionId));
  res.json({
    success: true,
    resumed: result.resumed,
    session_id: result.sessionId,
    geofence_radius_m: geofence?.radiusM ?? null,
    eligible_count: await eligibleCount(body.lectureId),
    ...tokenPayload(token),
  });
};

/**
 * POST /api/attendance/scan  (Student)
 *
 * Every successful scan consumes the token and issues a new one, so each QR
 * code marks exactly one student. With many students scanning the same code,
 * the conditional UPDATE lets exactly one win; the others get QR_ALREADY_USED
 * and their scanner simply reads the next code.
 */
export const scanAttendanceQr = async (req: Request, res: Response): Promise<void> => {
  const body = parse(scanSchema, req.body);
  const studentId = req.user!.studentId!;

  if (!body.deviceId) {
    throw new AppError(426, 'APP_UPDATE_REQUIRED', 'Please install the latest version of the app to mark attendance.');
  }
  const deviceHash = hashDeviceId(body.deviceId);

  const token = extractToken(body.token);
  if (!token) throw new AppError(400, 'INVALID_QR', 'This is not a valid attendance QR code.');
  const tokenHash = hashToken(token);

  // Read-only pre-checks (no locks), so invalid requests never burn a token.
  const pre = await query(
    `SELECT t.id, t.status::text AS status, t.generation, t.session_id,
            (t.expires_at > ${NOW_UTC}) AS fresh,
            s.status::text AS session_status, s.lecture_id,
            s.geofence_lat, s.geofence_lng, s.geofence_radius_m,
            c.course_name, c.course_code,
            l.target_year, l.target_section,
            EXISTS (SELECT 1 FROM students s WHERE s.id = $2 AND ${ELIGIBLE('s', 'l')}) AS enrolled,
            EXISTS (SELECT 1 FROM attendance a WHERE a.lecture_id = s.lecture_id AND a.student_id = $2) AS already_marked,
            EXISTS (SELECT 1 FROM attendance a
                     WHERE a.lecture_id = s.lecture_id AND a.device_hash = $3 AND a.student_id <> $2) AS device_used
       FROM qr_tokens t
       JOIN attendance_sessions s ON s.id = t.session_id
       JOIN lectures l ON l.id = s.lecture_id
       JOIN courses c ON c.id = l.course_id
      WHERE t.token_hash = $1`,
    [tokenHash, studentId, deviceHash],
  );
  const row = pre.rows[0];
  if (!row) throw new AppError(400, 'INVALID_QR', 'This is not a valid attendance QR code.');
  if (row.session_status !== 'ACTIVE') {
    throw new AppError(400, 'ATTENDANCE_ENDED', 'Attendance for this class has been closed.');
  }
  if (!row.enrolled) {
    throw new AppError(
      403,
      'NOT_ENROLLED',
      `This class is for ${audienceLabel(row.target_year, row.target_section)}. Your attendance can't be marked here.`,
    );
  }
  if (row.already_marked) {
    throw new AppError(409, 'ALREADY_MARKED', 'Your attendance for this class is already marked.');
  }
  if (row.device_used) throw deviceAlreadyUsed();

  let location: { latitude: number; longitude: number; accuracy: number } | null = null;
  let distance: number | null = null;
  if (row.geofence_lat !== null && row.geofence_lng !== null) {
    location = requireTrustedLocation(body);
    distance = assertInsideGeofence(
      { lat: row.geofence_lat, lng: row.geofence_lng, radiusM: row.geofence_radius_m ?? env.geofenceDefaultRadiusM },
      location,
    );
  }

  if (row.status === 'USED') {
    throw new AppError(409, 'QR_ALREADY_USED', 'Someone just used this code. Keep the camera on the screen for the next one.');
  }
  if (row.status === 'EXPIRED' || !row.fresh) {
    throw new AppError(409, 'QR_EXPIRED', 'This code has expired. Keep the camera on the screen for the new one.');
  }

  const result = await withTransaction(async (client) => {
    // Atomic single-use consumption: only one concurrent request can match.
    const consumed = await client.query(
      `UPDATE qr_tokens
          SET status = 'USED', used_at = now(), consumed_at = ${NOW_UTC},
              used_by = $2, consumed_by_student_id = $2
        WHERE id = $1 AND status = 'ACTIVE' AND expires_at > ${NOW_UTC}
        RETURNING generation`,
      [row.id, studentId],
    );
    if (consumed.rows.length === 0) {
      throw new AppError(409, 'QR_ALREADY_USED', 'Someone just used this code. Keep the camera on the screen for the next one.');
    }

    let inserted;
    try {
      inserted = await client.query(
        `INSERT INTO attendance
           (lecture_id, student_id, attendance_session_id, qr_token_id, status, marked_at,
            latitude, longitude, accuracy_m, distance_m, device_hash)
         VALUES ($1, $2, $3, $4, 'PRESENT', now(), $5, $6, $7, $8, $9)
         ON CONFLICT (lecture_id, student_id) DO NOTHING
         RETURNING id, marked_at`,
        [
          row.lecture_id, studentId, row.session_id, row.id,
          location?.latitude ?? null, location?.longitude ?? null, location?.accuracy ?? null, distance, deviceHash,
        ],
      );
    } catch (err) {
      // Two students on one phone racing each other: the unique index lets only one through.
      // Throwing rolls back, so the QR token is not consumed.
      const e = err as { code?: string; constraint?: string };
      if (e.code === '23505' && e.constraint === DEVICE_INDEX) throw deviceAlreadyUsed();
      throw err;
    }
    if (inserted.rows.length === 0) {
      // Rolls back, so the token is NOT consumed and stays usable for someone else.
      throw new AppError(409, 'ALREADY_MARKED', 'Your attendance for this class is already marked.');
    }

    await client.query(
      `INSERT INTO attendance_records (id, session_id, student_id, qr_token_id, status, marked_at, created_at, updated_at)
       VALUES (gen_random_uuid()::text, $1, $2, $3, 'PRESENT', ${NOW_UTC}, ${NOW_UTC}, ${NOW_UTC})
       ON CONFLICT (session_id, student_id) DO NOTHING`,
      [row.session_id, studentId, row.id],
    );

    // Issue the next QR code immediately so the professor's screen changes.
    await issueToken(client, row.session_id, consumed.rows[0].generation + 1);

    await client.query(
      `INSERT INTO attendance_logs (attendance_id, action, performed_by, metadata)
       VALUES ($1, 'ATTENDANCE_MARKED', $2, $3)`,
      [
        inserted.rows[0].id,
        req.user!.id,
        JSON.stringify({ sessionId: row.session_id, tokenId: row.id, generation: consumed.rows[0].generation, distanceM: distance, accuracyM: location?.accuracy ?? null, ip: req.ip, deviceHash }),
      ],
    );
    return inserted.rows[0];
  });

  res.json({
    success: true,
    attendance_id: result.id,
    course_name: row.course_name,
    course_code: row.course_code,
    student_name: req.user!.fullName,
    marked_at: result.marked_at,
  });
};

/**
 * GET /api/attendance/session/:id/live?since=<seq>&wait=1  (Professor)
 * Long-poll: with wait=1 the request returns as soon as the QR code changes
 * (a student scanned or it expired), or after ~8s. This keeps the code on the
 * professor's screen in sync within a fraction of a second.
 */
export const getLiveSession = async (req: Request, res: Response): Promise<void> => {
  const sessionId = parse(uuid, req.params.id);
  const q = parse(liveQuerySchema, req.query);
  const session = await loadOwnedSession(sessionId, req.user!.professorId!);

  let closed = false;
  req.on('close', () => {
    closed = true;
  });

  let token: ActiveToken | null = null;
  let status = session.status as string;
  if (status === 'ACTIVE') {
    const deadline = Date.now() + (q.wait === '1' ? LONG_POLL_MS : 0);
    for (;;) {
      token = await getOrRotateToken(sessionId);
      if (!token) {
        status = 'ENDED';
        break;
      }
      if (q.since === undefined || token.generation !== q.since || Date.now() >= deadline || closed) break;
      await new Promise((r) => setTimeout(r, POLL_INTERVAL_MS));
    }
  }
  if (closed) return;

  const attendees = await query(
    `SELECT a.id, a.marked_at, s.id AS student_id,
            COALESCE(s.roll_number, s.student_id_number) AS roll_number, u.full_name,
            s.year, s.section, d.name AS department, a.distance_m
       FROM attendance a
       JOIN students s ON s.id = a.student_id
       JOIN users u ON u.id = s.user_id
       LEFT JOIN departments d ON d.id = s.department_id
      WHERE a.attendance_session_id = $1
      ORDER BY a.marked_at DESC, a.id DESC`,
    [sessionId],
  );

  res.json({
    success: true,
    session: {
      id: session.id,
      lectureId: session.lecture_id,
      status,
      courseName: session.course_name,
      courseCode: session.course_code,
      classroom: session.classroom,
      audience: audienceLabel(session.target_year, session.target_section),
      geofenceRadiusM: session.geofence_radius_m,
    },
    currentToken: status === 'ACTIVE' ? tokenPayload(token) : null,
    presentStudents: attendees.rows,
    presentCount: attendees.rows.length,
    lastMarked: attendees.rows[0] ?? null,
    eligibleCount: await eligibleCount(session.lecture_id),
  });
};

/** POST /api/attendance/session/rotate  (Professor) — force a new QR code. */
export const rotateQrToken = async (req: Request, res: Response): Promise<void> => {
  const { sessionId } = parse(sessionBodySchema, req.body);
  const session = await loadOwnedSession(sessionId, req.user!.professorId!);
  if (session.status !== 'ACTIVE') throw new AppError(409, 'ATTENDANCE_ENDED', 'This session has ended.');

  const token = await rotateToken(sessionId, true);
  if (!token) throw new AppError(409, 'ATTENDANCE_ENDED', 'This session has ended.');
  res.json({ success: true, ...tokenPayload(token) });
};

/** POST /api/attendance/session/end  (Professor) */
export const endAttendanceSession = async (req: Request, res: Response): Promise<void> => {
  const { sessionId } = parse(sessionBodySchema, req.body);
  const session = await loadOwnedSession(sessionId, req.user!.professorId!);

  await withTransaction(async (client) => {
    const locked = await client.query(
      `SELECT status::text AS status FROM attendance_sessions WHERE id = $1 FOR UPDATE`,
      [sessionId],
    );
    if (locked.rows[0]?.status !== 'ACTIVE') return;

    await client.query(
      `UPDATE attendance_sessions SET status = 'ENDED', ended_at = ${NOW_UTC}, updated_at = ${NOW_UTC} WHERE id = $1`,
      [sessionId],
    );
    await client.query(
      `UPDATE qr_tokens SET status = 'EXPIRED' WHERE session_id = $1 AND status = 'ACTIVE'`,
      [sessionId],
    );
    await client.query(
      `UPDATE lectures SET status = 'COMPLETED', updated_at = now() WHERE id = $1`,
      [session.lecture_id],
    );
    await client.query(
      `INSERT INTO attendance_logs (action, performed_by, metadata) VALUES ('SESSION_ENDED', $1, $2)`,
      [req.user!.id, JSON.stringify({ sessionId, lectureId: session.lecture_id })],
    );
  });

  // Catch any token issued by a scan that committed in the same instant.
  await query(`UPDATE qr_tokens SET status = 'EXPIRED' WHERE session_id = $1 AND status = 'ACTIVE'`, [sessionId]);

  const present = await query(
    `SELECT COUNT(*)::int AS n FROM attendance WHERE attendance_session_id = $1`,
    [sessionId],
  );
  res.json({
    success: true,
    message: 'Attendance session ended',
    presentCount: present.rows[0].n,
    eligibleCount: await eligibleCount(session.lecture_id),
  });
};
