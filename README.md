# Attendence

QR-based class attendance for a university. The professor shows a QR code, each student scans it with their own phone, and the code is replaced after every scan.

- **Website:** https://attendence-portal-tan.vercel.app
- **API:** https://backend-eta-black-10.vercel.app/api

## What it does

| User | Where | Main tasks |
|---|---|---|
| Student | Website to register, then the app | Register, scan the code, see own attendance |
| Professor | App or website | Schedule and cancel classes, take attendance, view class lists |
| Head of department (HOD) | App or website | Everything a professor does. On the website: approve students, manage professors, view reports |

Rules that keep attendance honest:

- **Single use:** the first valid scan uses the code up and a new one appears.
- **Short life:** an unscanned code is replaced after 20 seconds by default.
- **One phone, one student:** a phone can mark only one student in each class.
- **Location:** for classes started from a phone, the student must be near the professor. Classes started on a laptop have no location check, and reports label them.
- **Approval:** students can sign in only after their HOD approves them.

## How it fits together

```mermaid
flowchart LR
  A[Android app<br/>students and professors] -->|HTTPS| B[Backend API<br/>Express on Vercel]
  W[Website<br/>professors, HOD, registration] -->|/api on the same site| B
  B --> D[(PostgreSQL<br/>on Neon)]
```

| Folder | Contents |
|---|---|
| `lib/`, `android/`, `test/` | Flutter app |
| `backend/` | API: Node.js, Express, TypeScript |
| `apps/portal/` | Website: React, Vite, TypeScript, Astryx |
| `docs/` | Documentation |

These folders hold earlier versions and are not used by the current app, website or API: `apps/web`, `apps/mobile`, `packages/shared-docs`, `prisma` and `supabase`. The root `package.json` and `.env.example` mostly belong to them too.

## Run it locally

You need Node.js 20 or newer, PostgreSQL, and Flutter 3.47.5 with the Android SDK.

**1. Backend**

Prepare a database first: see [setting up a database](docs/deployment.md#1-database). Copy `backend/.env.example` to `backend/.env` and fill in your own values. Then:

```bash
cd backend
npm install
npm run db:migrate
npm run dev
```

The API runs at http://localhost:5000/api.

**2. Website**

```bash
cd apps/portal
npm install
npm run dev
```

Open http://localhost:5173. Requests to `/api` go to the local backend.

**3. App**

From the project folder. On an Android emulator, `10.0.2.2` means your computer:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
```

Without `API_BASE_URL` the app uses the live API.

**4. First HOD**

Students can register only for a department that has an HOD. In `backend/`:

```bash
npm run make-hod -- EMP001
```

## Tests

| Part | Command | Covers |
|---|---|---|
| Backend | `npm test` in `backend/` | 9 tests: sign-in, registration, HOD access, a full class, reports |
| App | `flutter test` in the project folder | 9 tests: main screens and the phone identifier |

The backend tests erase the database they run on, so they accept only a local one whose name ends in `_test`. See [running the tests](docs/deployment.md#5-running-the-backend-tests).

## Documentation

- [Architecture](docs/architecture.md)
- [Database](docs/database.md)
- [API](docs/api.md)
- [Security and privacy](docs/security.md)
- [Setup and deployment](docs/deployment.md)
- [Website](apps/portal/README.md)

## Known limits

- Classes started on a laptop have no location check, because laptops have no GPS.
- GPS is less accurate indoors, so the location check cannot separate neighbouring rooms.
- Attendance cannot be corrected after a class is closed.
- The system sends no email, so the HOD resets forgotten passwords.
- Only Android has been built and tested.
