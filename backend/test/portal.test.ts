/**
 * End-to-end API tests. They empty the database they run on, so they refuse to
 * start on anything but a local one whose name ends in _test:
 *   TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5432/attendance_test npm test
 */
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import crypto from 'node:crypto';
import { AddressInfo } from 'node:net';
import { Server } from 'node:http';
import { after, before, test } from 'node:test';

const url = process.env.TEST_DATABASE_URL ?? '';
if (!/@(localhost|127\.0\.0\.1)(:\d+)?\/\w+_test$/.test(url)) {
  throw new Error('Set TEST_DATABASE_URL to a local database whose name ends in _test.');
}
process.env.DATABASE_URL = url;
process.env.DIRECT_URL = url;
process.env.JWT_SECRET = crypto.randomBytes(32).toString('hex');
process.env.GEOFENCE_REQUIRED = 'true';
delete process.env.VERCEL;

let server: Server;
let base = '';
let db: typeof import('../src/config/db');

type Reply = { status: number; body: any; cookie: string | null };
type Auth = { bearer?: string; cookie?: string; portal?: boolean };

async function call(method: string, path: string, body?: unknown, auth: Auth = {}): Promise<Reply> {
  const headers: Record<string, string> = { 'content-type': 'application/json' };
  if (auth.bearer) headers.authorization = `Bearer ${auth.bearer}`;
  if (auth.cookie) headers.cookie = auth.cookie;
  if (auth.portal !== false && !auth.bearer) headers['x-attendence-portal'] = '1';
  const res = await fetch(base + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const set = res.headers.get('set-cookie');
  return { status: res.status, body: await res.json(), cookie: set ? set.split(';')[0] : null };
}

const PW = 'correct-horse-1';
const app = async (identifier: string, password = PW) => {
  const r = await call('POST', '/api/auth/login', { identifier, password });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  return { bearer: r.body.token as string };
};
const web = async (identifier: string, password = PW) => {
  const r = await call('POST', '/api/auth/web/login', { identifier, password });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  assert.equal(r.body.token, undefined, 'the web token must never be readable by the page');
  return { cookie: r.cookie! };
};
const reg = (n: string, over: object = {}) => ({
  fullName: `Student ${n}`, rollNumber: `CSE-${n}`, email: `s${n}@x.edu`, departmentId: 'cse', year: '1st Year', section: 'a', password: PW, ...over,
});

before(async () => {
  execFileSync(process.execPath, ['--require', 'ts-node/register', 'src/db/migrate.ts'], { env: process.env });
  execFileSync(process.execPath, ['--require', 'ts-node/register', 'src/db/migrate.ts'], { env: process.env }); // safe to repeat
  db = await import('../src/config/db');
  const bcrypt = (await import('bcryptjs')).default;
  await db.query(`TRUNCATE universities, users, departments, courses, lectures, audit_logs, attendance_logs CASCADE`);
  const h = await bcrypt.hash(PW, 4);
  await db.query(`INSERT INTO universities (id, name, code, updated_at) VALUES ('u', 'Uni', 'U', now())`);
  await db.query(`INSERT INTO departments (id, university_id, name, code, updated_at)
                  VALUES ('cse','u','Computer Science','CSE',now()), ('it','u','Information Technology','IT',now()), ('me','u','Mechanical','ME',now())`);
  await db.query(`INSERT INTO courses (id, department_id, course_code, course_name, credits, year, updated_at)
                  VALUES ('c1','cse','CS101','Programming',4,'1st Year',now()), ('c2','it','IT101','Networks',4,'1st Year',now())`);
  for (const [id, emp, dept, hod] of [['hod', 'EMP1', 'cse', true], ['prof', 'EMP2', 'cse', false], ['ithod', 'EMP3', 'it', true]] as const) {
    await db.query(`INSERT INTO users (id, university_id, email, full_name, password_hash, role, updated_at) VALUES ($1,'u',$2,$3,$4,'FACULTY',now())`,
      [id, `${id}@x.edu`, `Dr ${id}`, h]);
    await db.query(`INSERT INTO professors (user_id, employee_id, department_id, is_hod) VALUES ($1,$2,$3,$4)`, [id, emp, dept, hod]);
  }
  const { createApp } = await import('../src/app');
  server = createApp().listen(0);
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});

after(async () => {
  server?.closeAllConnections();
  server?.close();
  await db?.pool.end();
});

test('a laptop and a phone stay signed in together', async () => {
  const phone = await app('EMP2');
  const laptop = await web('EMP2');
  assert.equal((await call('GET', '/api/auth/me', undefined, phone)).status, 200);
  assert.equal((await call('GET', '/api/auth/me', undefined, laptop)).status, 200);
  await call('POST', '/api/auth/logout', {}, laptop);
  assert.equal((await call('GET', '/api/auth/me', undefined, laptop)).status, 401);
  assert.equal((await call('GET', '/api/auth/me', undefined, phone)).status, 200);
});

test('web sessions reject forged requests and cannot be swapped with phone tokens', async () => {
  const laptop = await web('EMP2');
  const raw = laptop.cookie.split('=')[1];
  assert.equal((await call('POST', '/api/auth/logout', {}, { ...laptop, portal: false })).body.error_code, 'CSRF_REJECTED');
  assert.equal((await call('GET', '/api/auth/me', undefined, { bearer: raw })).status, 401);
  const phone = await app('EMP2');
  assert.equal((await call('GET', '/api/auth/me', undefined, { cookie: `att_session=${phone.bearer}` })).status, 401);
  assert.equal((await call('POST', '/api/auth/web/login', { identifier: 'EMP2', password: PW }, { portal: false })).status, 403);
});

test('registration: open departments only, no duplicates, pending cannot sign in', async () => {
  const options = await call('GET', '/api/registrations/options');
  assert.deepEqual(options.body.departments.map((d: any) => d.id), ['cse', 'it']);
  assert.equal((await call('POST', '/api/registrations', reg('1', { departmentId: 'me' }))).body.error_code, 'DEPARTMENT_CLOSED');
  assert.equal((await call('POST', '/api/registrations', reg('1'))).status, 201);
  assert.equal((await call('POST', '/api/registrations', reg('1', { email: 'other@x.edu' }))).status, 409);
  assert.equal((await call('POST', '/api/registrations', reg('9', { email: 'S1@x.edu' }))).status, 409);
  assert.equal((await call('POST', '/api/registrations', reg('9', { rollNumber: 'emp1' }))).status, 409, 'an employee ID is a sign-in name too');
  assert.equal((await call('POST', '/api/registrations', reg('9', { password: 'short' }))).status, 400);
  assert.equal((await call('POST', '/api/auth/login', { identifier: 'CSE-1', password: PW })).body.error_code, 'REGISTRATION_PENDING');
  assert.equal((await call('POST', '/api/auth/login', { identifier: 'CSE-1', password: 'wrong-one' })).body.error_code, 'INVALID_CREDENTIALS');
});

test('HOD routes: own department only', async () => {
  const hod = await web('EMP1');
  const itHod = await web('EMP3');
  assert.equal((await call('GET', '/api/hod/summary', undefined, await web('EMP2'))).status, 403);
  assert.equal((await call('GET', '/api/hod/summary')).status, 401);
  const list = (await call('GET', '/api/hod/registrations', undefined, hod)).body.registrations;
  assert.equal(list.length, 1);
  assert.equal(list[0].passwordHash ?? list[0].password_hash, undefined);
  assert.equal((await call('GET', '/api/hod/registrations', undefined, itHod)).body.registrations.length, 0);
  assert.equal((await call('POST', '/api/hod/registrations/approve', { ids: [list[0].id] }, itHod)).body.approved, 0);
  await call('POST', '/api/hod/registrations/reject', { ids: [list[0].id], reason: 'Not ours' }, itHod);

  // Two clicks at once still make one student.
  const both = await Promise.all([1, 2].map(() => call('POST', '/api/hod/registrations/approve', { ids: [list[0].id] }, hod)));
  assert.equal(both.reduce((n, r) => n + r.body.approved, 0), 1);
  const students = (await call('GET', '/api/hod/students', undefined, hod)).body.students;
  assert.equal(students.length, 1);
  assert.equal(students[0].section, 'A');
  const edit = { fullName: 'X Y', rollNumber: 'Z1', year: '1st Year', section: 'A', active: false };
  assert.equal((await call('POST', `/api/hod/students/${students[0].id}`, edit, itHod)).status, 404);
  assert.equal((await call('POST', `/api/hod/students/${students[0].id}/reset-password`, {}, itHod)).status, 404);
  const profs = (await call('GET', '/api/hod/professors', undefined, hod)).body.professors;
  const other = profs.find((p: any) => p.employeeId === 'EMP2');
  const self = profs.find((p: any) => p.employeeId === 'EMP1');
  assert.equal((await call('POST', `/api/hod/professors/${other.id}/reset-password`, {}, itHod)).status, 404);
  assert.equal((await call('POST', `/api/hod/professors/${self.id}/reset-password`, {}, hod)).status, 403);
  await app('CSE-1');
});

test('a rejected student sees why and can register again', async () => {
  const hod = await web('EMP1');
  await call('POST', '/api/registrations', reg('2'));
  const [r] = (await call('GET', '/api/hod/registrations', undefined, hod)).body.registrations;
  assert.equal((await call('POST', '/api/hod/registrations/reject', { ids: [r.id], reason: 'Wrong section' }, hod)).body.rejected, 1);
  const login = await call('POST', '/api/auth/login', { identifier: 's2@x.edu', password: PW });
  assert.equal(login.body.error_code, 'REGISTRATION_REJECTED');
  assert.match(login.body.message, /Wrong section/);
  assert.equal((await call('POST', '/api/registrations', reg('2', { section: 'B' }))).status, 201);
});

test('new professor: temporary password, forced change, subjects, switch off', async () => {
  const hod = await web('EMP1');
  const made = await call('POST', '/api/hod/professors', { fullName: 'New Prof', email: 'new@x.edu', employeeId: 'EMP9' }, hod);
  assert.equal(made.status, 201);
  const temp = made.body.temporaryPassword;
  assert.equal((await call('POST', '/api/auth/login', { identifier: 'EMP9', password: temp })).body.error_code, 'PASSWORD_CHANGE_REQUIRED');
  const first = await web('EMP9', temp);
  assert.equal((await call('GET', '/api/professor/dashboard', undefined, first)).body.error_code, 'PASSWORD_CHANGE_REQUIRED');
  assert.equal((await call('POST', '/api/auth/change-password', { currentPassword: 'nope', newPassword: 'brand-new-pass' }, first)).status, 400);
  const changed = await call('POST', '/api/auth/change-password', { currentPassword: temp, newPassword: 'brand-new-pass' }, first);
  assert.equal(changed.status, 200);
  assert.equal((await call('GET', '/api/professor/dashboard', undefined, { cookie: changed.cookie! })).status, 200);
  assert.equal((await call('GET', '/api/auth/me', undefined, first)).status, 401);

  await call('POST', `/api/hod/professors/${made.body.id}/subjects`, { courseIds: ['c1', 'c2'] }, hod);
  const p = (await call('GET', '/api/hod/professors', undefined, hod)).body.professors.find((x: any) => x.id === made.body.id);
  assert.deepEqual(p.courseIds, ['c1'], "another department's subject is ignored");

  await call('POST', `/api/hod/professors/${made.body.id}`, { fullName: 'New Prof', employeeId: 'EMP9', active: false }, hod);
  assert.equal((await call('GET', '/api/auth/me', undefined, { cookie: changed.cookie! })).status, 401);
  assert.equal((await call('POST', '/api/auth/login', { identifier: 'EMP9', password: 'brand-new-pass' })).status, 403);
});

test('laptop class: no location check, phone keeps it, departments stay apart, report matches the student', async () => {
  const hod = await web('EMP1');
  const itHod = await web('EMP3');
  await call('POST', '/api/registrations', reg('IT', { rollNumber: 'IT-1', email: 'it1@x.edu', departmentId: 'it' }));
  for (const h of [hod, itHod]) {
    const ids = (await call('GET', '/api/hod/registrations', undefined, h)).body.registrations.map((r: any) => r.id);
    await call('POST', '/api/hod/registrations/approve', { ids }, h);
  }
  const laptop = await web('EMP2');
  const phone = await app('EMP2');
  const years = (await call('GET', '/api/professor/years', undefined, laptop)).body.years;
  assert.equal(years[0].studentCount, 2, 'the IT student is not counted');

  const { rows } = await db.query(`SELECT to_char((now() AT TIME ZONE 'Asia/Kolkata')::date, 'YYYY-MM-DD') AS d`);
  const cls = { courseId: 'c1', targetYear: '1st Year', classDate: rows[0].d, classroom: 'Lab 2' };
  const one = await call('POST', '/api/professor/classes', { ...cls, startTime: '09:00', endTime: '10:00' }, laptop);
  const two = await call('POST', '/api/professor/classes', { ...cls, startTime: '10:00', endTime: '11:00' }, laptop);
  assert.equal(one.status, 201, JSON.stringify(one.body));
  assert.equal(one.body.lecture.eligibleCount, 2);
  // The same hour is free for the other department's first years.
  const it = await call('POST', '/api/professor/classes', { ...cls, courseId: 'c2', startTime: '09:00', endTime: '10:00' }, itHod);
  assert.equal(it.status, 201, JSON.stringify(it.body));
  assert.equal(it.body.lecture.eligibleCount, 1);

  const phoneStart = await call('POST', '/api/attendance/session/start', { lectureId: two.body.lecture.lectureId, channel: 'web', fromWeb: true }, { ...phone });
  assert.equal(phoneStart.body.error_code, 'LOCATION_REQUIRED', 'a phone cannot skip the check');

  const start = await call('POST', '/api/attendance/session/start', { lectureId: one.body.lecture.lectureId }, laptop);
  assert.equal(start.status, 200, JSON.stringify(start.body));
  assert.equal(start.body.geofence_radius_m, null);

  const s1 = await app('CSE-1');
  const itStudent = await app('IT-1');
  const scan = (token: string, who: Auth, deviceId: string, extra = {}) =>
    call('POST', '/api/attendance/scan', { token, deviceId, ...extra }, who);
  assert.equal((await scan(start.body.token, itStudent, 'device-it-1')).body.error_code, 'NOT_ENROLLED');
  assert.equal((await scan(start.body.token, await web('CSE-1'), 'device-aaa')).body.error_code, 'APP_ONLY');
  assert.equal((await scan(start.body.token, s1, 'device-aaa')).status, 200, 'no location sent');
  const s2 = await app('CSE-2');
  const live = await call('GET', `/api/attendance/session/${start.body.session_id}/live`, undefined, laptop);
  assert.equal(live.body.presentCount, 1);
  assert.equal((await scan(live.body.currentToken.token, s2, 'device-aaa')).body.error_code, 'DEVICE_ALREADY_USED');

  // While open, an unmarked student is in the report but not counted absent.
  let report = (await call('GET', '/api/hod/report', undefined, hod)).body;
  assert.deepEqual(report.students.map((s: any) => [s.rollNumber, s.total]), [['CSE-1', 1], ['CSE-2', 0]]);

  await call('POST', '/api/attendance/session/end', { sessionId: start.body.session_id }, laptop);

  // A phone class with a location: scanning without one is refused and does not use up the code.
  const loc = { latitude: 18.5, longitude: 73.8, accuracy: 10 };
  const geo = await call('POST', '/api/attendance/session/start', { lectureId: two.body.lecture.lectureId, ...loc }, phone);
  assert.equal(geo.body.geofence_radius_m, 100);
  assert.equal((await scan(geo.body.token, s1, 'device-aaa')).body.error_code, 'LOCATION_REQUIRED');
  assert.equal((await scan(geo.body.token, s1, 'device-aaa', loc)).status, 200);
  await call('POST', '/api/attendance/session/end', { sessionId: geo.body.session_id }, phone);

  report = (await call('GET', '/api/hod/report', undefined, hod)).body;
  assert.deepEqual(report.classes.map((c: any) => c.locationChecked), [true, false]);
  assert.deepEqual(report.classes.map((c: any) => [c.present, c.eligible]), [[1, 2], [1, 2]]);
  for (const [roll, who, expected] of [['CSE-1', s1, 100], ['CSE-2', s2, 0]] as const) {
    const mine = (await call('GET', '/api/student/dashboard', undefined, who)).body.stats;
    const row = report.students.find((s: any) => s.rollNumber === roll);
    assert.equal(mine.overallPercentage, expected);
    assert.deepEqual([row.percentage, row.total, row.attended], [mine.overallPercentage, mine.totalClasses, mine.attendedClasses]);
  }
  assert.equal(report.groups.reduce((n: number, g: any) => n + g.students, 0), 2);
  assert.equal(report.subjects[0].percentage, 50);
  assert.equal((await call('GET', '/api/hod/report?to=2020-01-01', undefined, hod)).body.students[0].percentage, null);
  assert.equal((await call('GET', '/api/hod/report?section=B', undefined, hod)).body.students.length, 1);
  assert.equal((await call('GET', '/api/hod/report', undefined, itHod)).body.students.length, 1);
  const log = await db.query(`SELECT metadata->>'startedFrom' AS f FROM attendance_logs WHERE action = 'SESSION_STARTED' ORDER BY created_at`);
  assert.deepEqual(log.rows.map((r: any) => r.f), ['web', 'app']);
});

test('HOD can correct a student and the old sign-in name stops working', async () => {
  const hod = await web('EMP1');
  const s = (await call('GET', '/api/hod/students', undefined, hod)).body.students.find((x: any) => x.rollNumber === 'CSE-2');
  const edit = { fullName: s.fullName, year: '2nd Year', section: 'C', active: true };
  assert.equal((await call('POST', `/api/hod/students/${s.id}`, { ...edit, rollNumber: 'CSE-1' }, hod)).status, 409);
  assert.equal((await call('POST', `/api/hod/students/${s.id}`, { ...edit, rollNumber: 'CSE-22' }, hod)).status, 200);
  await app('CSE-22');
  assert.equal((await call('POST', '/api/auth/login', { identifier: 'CSE-2', password: PW })).status, 401);
  const reset = await call('POST', `/api/hod/students/${s.id}/reset-password`, {}, hod);
  assert.match(reset.body.temporaryPassword, /^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$/);
  const audits = await db.query(`SELECT COUNT(*)::int AS n FROM audit_logs WHERE metadata::text LIKE '%' || $1 || '%'`, [reset.body.temporaryPassword]);
  assert.equal(audits.rows[0].n, 0, 'passwords never reach the audit log');
});

test('classes held before a student was approved never count', async () => {
  const hod = await web('EMP1');
  const student = await app('CSE-1');
  const stats = async () => {
    const mine = (await call('GET', '/api/student/dashboard', undefined, student)).body.stats;
    const row = (await call('GET', '/api/hod/report', undefined, hod)).body.students.find((s: any) => s.rollNumber === 'CSE-1');
    assert.deepEqual([row.total, row.attended], [mine.totalClasses, mine.attendedClasses], 'app and report agree');
    return mine.totalClasses as number;
  };
  const before = await stats();
  const old = await db.query(
    `INSERT INTO lectures (course_id, professor_id, class_date, start_time, end_time, status, target_year)
     SELECT 'c1', id, (now() AT TIME ZONE 'Asia/Kolkata')::date - 1, '09:00', '10:00', 'COMPLETED', '1st Year'
       FROM professors WHERE user_id = 'prof' RETURNING id`,
  );
  assert.equal(await stats(), before);
  const roster = await call('GET', `/api/professor/classes/${old.rows[0].id}/attendance`, undefined, await web('EMP2'));
  assert.equal(roster.body.eligibleCount, 0);

  // Students from before registration existed have no start date: every class still counts.
  await db.query(`UPDATE students SET attendance_from = NULL WHERE roll_number = 'CSE-1'`);
  assert.equal(await stats(), before + 1);
});
