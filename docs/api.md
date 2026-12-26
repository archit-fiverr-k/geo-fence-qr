# API

Base address: `https://backend-eta-black-10.vercel.app/api`, or `http://localhost:5000/api` locally. Requests and responses are JSON. The routes are defined in `backend/src/routes/`.

## Sign-in

| Client | How the session is sent |
|---|---|
| App | `Authorization: Bearer <token>`, with the token from `POST /auth/login` |
| Website | The `att_session` cookie set by `POST /auth/web/login`. Requests other than GET, sign-in included, also need the header `x-attendence-portal: 1` |

## Responses

Successful responses contain `"success": true`, except `GET /health`. Errors look like this:

```json
{
  "success": false,
  "error_code": "QR_EXPIRED",
  "message": "This code has expired. Keep the camera on the screen for the new one."
}
```

## Accounts

| Route | Who | Purpose |
|---|---|---|
| `GET /health` | Anyone | Check the API and database |
| `POST /auth/login` | Anyone | Sign in to the app |
| `POST /auth/web/login` | Anyone | Sign in to the website |
| `GET /auth/me` | Signed in | Own profile |
| `POST /auth/logout` | Signed in | End this kind of session |
| `POST /auth/change-password` | Signed in | Send `currentPassword` and `newPassword`. Ends all other sessions |

Both sign-in routes take:

```json
{ "identifier": "email, roll number or employee ID", "password": "..." }
```

## Registration

| Route | Who | Purpose |
|---|---|---|
| `GET /registrations/options` | Anyone | Departments open for registration, and year names |
| `POST /registrations` | Anyone | Send a registration |

```json
{
  "fullName": "Sample Student",
  "rollNumber": "CSE-101",
  "email": "student@example.edu",
  "departmentId": "<id from /registrations/options>",
  "year": "1st Year",
  "section": "A",
  "password": "at least 8 characters"
}
```

`year` is `1st Year`, `2nd Year`, `3rd Year` or `4th Year`.

## Student

| Route | Purpose |
|---|---|
| `GET /student/dashboard` | Profile, overall percentage, and classes from today to 7 days ahead |
| `GET /student/attendance/history` | Counted classes, newest first, up to 500 |
| `GET /student/attendance/summary` | Percentage by subject |
| `POST /attendance/scan` | Mark attendance. App only |

Scan request. The location fields are needed only when the class has a location check:

```json
{
  "token": "attendance://scan?token=...",
  "deviceId": "a:0123456789abcdef",
  "latitude": 18.5204,
  "longitude": 73.8567,
  "accuracy": 12,
  "isMocked": false
}
```

Scan response:

```json
{
  "success": true,
  "attendance_id": "...",
  "course_name": "...",
  "course_code": "...",
  "student_name": "...",
  "marked_at": "2026-12-26T05:30:00.000Z"
}
```

## Professor

An HOD can use these routes too.

| Route | Purpose |
|---|---|
| `GET /professor/dashboard` | Classes from 7 days ago to 14 days ahead |
| `GET /professor/courses` | Subjects, assigned ones first |
| `GET /professor/years?courseId=` | Years and sections with student counts |
| `POST /professor/classes` | Schedule a class |
| `POST /professor/classes/:id/cancel` | Cancel a class that has not started |
| `GET /professor/classes/:id/attendance` | Class list with present and absent students |
| `POST /attendance/session/start` | Open attendance, or continue an open session |
| `GET /attendance/session/:id/live?since=&wait=1` | Current code, count and names. With `wait=1`, waits up to 8 seconds for the code to change from `since` |
| `POST /attendance/session/rotate` | Replace the code now. Send `sessionId` |
| `POST /attendance/session/end` | Close attendance. Send `sessionId` |

Schedule request. Leave out `targetSection` for the whole year. The date can be up to 180 days ahead:

```json
{
  "courseId": "...",
  "targetYear": "1st Year",
  "targetSection": "A",
  "classDate": "2026-12-28",
  "startTime": "10:00",
  "endTime": "11:00",
  "classroom": "Lab 3"
}
```

To start attendance, the website sends `lectureId`. The app also sends `latitude`, `longitude`, `accuracy` and `isMocked`, and may send `radiusM` from 20 to 1000.

## HOD

All of these are limited to the HOD's own department.

| Route | Purpose |
|---|---|
| `GET /hod/summary` | Department name and number of waiting registrations |
| `GET /hod/registrations?status=` | `PENDING` (default) or `REJECTED` |
| `POST /hod/registrations/approve` | Send `ids`, up to 200 |
| `POST /hod/registrations/reject` | Send `ids` and `reason` |
| `GET /hod/students` | Students in the department |
| `POST /hod/students/:id` | Send `fullName`, `rollNumber`, `year`, `section`, `active` |
| `POST /hod/students/:id/reset-password` | Returns `temporaryPassword` once |
| `GET /hod/professors` | Professors in the department |
| `POST /hod/professors` | Send `fullName`, `email`, `employeeId`. Returns `temporaryPassword` once |
| `POST /hod/professors/:id` | Send `fullName`, `employeeId`, `active` |
| `POST /hod/professors/:id/reset-password` | Returns `temporaryPassword` once |
| `POST /hod/professors/:id/subjects` | Send `courseIds`, the full list for this department |
| `GET /hod/courses` | Subjects in the department |
| `GET /hod/report` | Attendance by student, subject, section and class. Optional filters: `from`, `to`, `year`, `section`, `courseId` |

## Notifications

`GET /notifications`, `POST /notifications/:id/read` and `POST /notifications/read-all` work for any signed-in user. Nothing in the backend creates notifications yet.

## Common errors

| Code | Status | Meaning |
|---|---|---|
| `VALIDATION_ERROR` | 400 | A value is missing or wrong |
| `INVALID_QR` | 400 | Not an attendance code |
| `ATTENDANCE_ENDED` | 400 or 409 | The professor closed attendance |
| `LOCATION_REQUIRED` | 400 | This class has a location check |
| `LOCATION_INACCURATE` | 400 | The GPS signal is too weak |
| `AUTH_REQUIRED`, `TOKEN_INVALID`, `SESSION_REVOKED` | 401 | Sign in again |
| `INVALID_CREDENTIALS` | 401 | Wrong sign-in name or password |
| `REGISTRATION_PENDING`, `REGISTRATION_REJECTED` | 403 | The student has no account yet |
| `PASSWORD_CHANGE_REQUIRED` | 403 | Replace the temporary password on the website |
| `NOT_ENROLLED` | 403 | The class is for other students |
| `OUTSIDE_GEOFENCE` | 403 | Too far from the professor |
| `MOCK_LOCATION` | 403 | A fake location was reported |
| `APP_ONLY` | 403 | Use the app for this |
| `CSRF_REJECTED` | 403 | The website header is missing |
| `FORBIDDEN` | 403 | The account may not do this |
| `QR_ALREADY_USED`, `QR_EXPIRED` | 409 | Scan the next code |
| `ALREADY_MARKED` | 409 | Attendance is already recorded |
| `DEVICE_ALREADY_USED` | 409 | This phone marked another student |
| `SCHEDULE_CONFLICT`, `BATCH_CONFLICT` | 409 | The professor or the students already have a class then |
| `ALREADY_REGISTERED` | 409 | The email, roll number or employee ID is in use |
| `APP_UPDATE_REQUIRED` | 426 | Install the latest app |
| `ACCOUNT_LOCKED` | 429 | Too many wrong passwords |
| `RATE_LIMIT_EXCEEDED`, `AUTH_RATE_LIMIT_EXCEEDED`, `SCAN_RATE_LIMIT_EXCEEDED` | 429 | Too many requests |
