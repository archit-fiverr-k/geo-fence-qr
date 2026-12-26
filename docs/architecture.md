# Architecture

The system has three parts: an Android app, a website and one backend API with a PostgreSQL database. The app and website hold no attendance rules of their own. Both call the same API, so a class started on a laptop appears on students' phones.

```mermaid
flowchart LR
  A[Android app] -->|bearer token| B[Backend API]
  W[Browser] --> V[Website on Vercel]
  V -->|forwards /api, session cookie| B
  B --> D[(PostgreSQL on Neon)]
```

## Parts

| Part | Technology | Location |
|---|---|---|
| App | Flutter, Riverpod, go_router, mobile_scanner, qr_flutter, geolocator | `lib/` |
| Website | React 19, TypeScript, Vite, Astryx | `apps/portal/` |
| Backend | Node.js, Express, TypeScript, Zod, pg | `backend/` |
| Database | PostgreSQL on Neon | [Database](database.md) |

### Backend layout

| Folder in `backend/src` | Purpose |
|---|---|
| `routes/` | Addresses, and who may call each one |
| `controllers/` | What each route does |
| `services/qrService.ts` | Creating, replacing and reading QR codes |
| `services/eligibility.ts` | Which students a class is for, and which classes count |
| `middleware/` | Sign-in checks and request limits |
| `db/` | `migrate.ts` updates the tables; `makeHod.ts` sets an HOD |

## Taking attendance

1. The professor starts attendance for a class held today. The server creates a session and its first code. When a phone starts it, the phone's position becomes the centre of the allowed area.
2. The professor's screen shows the code and keeps asking the server for changes.
3. A student scans the code. The server checks the request in the order below.
4. An accepted scan uses the code up, records the student as present and creates the next code, all in one transaction.
5. The professor ends attendance. Students in the class without a record are shown as absent.

If a professor forgets to end attendance, the session is closed when they next load their classes on a later day.

### Checks on each scan

```mermaid
flowchart TD
  S[Scan received] --> C1{Code exists and<br/>session is open?}
  C1 -->|yes| C2{Class is for<br/>this student?}
  C2 -->|yes| C3{Not marked yet, and phone<br/>not used by another student?}
  C3 -->|yes| C4{Close enough, if the class<br/>has a location check?}
  C4 -->|yes| C5{Code unused<br/>and not expired?}
  C5 -->|yes| OK[Mark present and<br/>create the next code]
  C1 -->|no| X[Refuse. The code is not used up]
  C2 -->|no| X
  C3 -->|no| X
  C4 -->|no| X
  C5 -->|no| X
```

Two students can scan the same code at the same instant. The update that uses it up works only while the code is active, so one succeeds. The other gets `QR_ALREADY_USED`, and the app tries the next code.

## States

| Item | States |
|---|---|
| Class | `SCHEDULED` → `ATTENDANCE_OPEN` → `COMPLETED`, or `SCHEDULED` → `CANCELLED` |
| Attendance session | `ACTIVE` → `ENDED` |
| QR code | `ACTIVE` → `USED` or `EXPIRED` |
| Registration | `PENDING` → `APPROVED` or `REJECTED` |

## Live updates

The live screen uses long polling. The server holds each request for up to 8 seconds and answers as soon as the code changes. This works on serverless hosting without a permanent connection.

## Counting attendance

The student app and the HOD reports share the rules in `services/eligibility.ts`:

- A class is for one year, or one section of it, in the department that owns the subject.
- A class counts once attendance is closed. While it is open, it counts only for students already marked.
- Classes held before a student was approved do not count.
- Percentage = classes attended ÷ classes counted × 100, rounded.

## Sign-in on two devices

The app and the website have separate sessions, so signing in on a laptop does not sign a professor out of their phone. A new sign-in on the app ends the earlier app session, and a new sign-in on the website ends the earlier website session.
