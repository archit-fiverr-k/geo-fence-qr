# Secure University Attendance Management System

[![Build Status](https://img.shields.io/badge/build-passing-brightgreen.svg)]()
[![Backend](https://img.shields.io/badge/Next.js%2014-Route%20Handlers-black.svg)]()
[![Database](https://img.shields.io/badge/PostgreSQL-Neon%20Managed-blue.svg)]()
[![ORM](https://img.shields.io/badge/Prisma-v5.22-teal.svg)]()
[![Mobile](https://img.shields.io/badge/Flutter-3.47.5-02569B.svg)]()

A production-quality university attendance tracking monorepo engineered to eliminate attendance proxying, screenshot sharing, and time-fraud using **dynamic, single-use, short-lived QR codes** combined with **atomic PostgreSQL transactions with row-level locking (`FOR UPDATE`)**.

---

## 1. System Architecture

```
university-attendance/
├── apps/
│   ├── mobile/                 # Flutter mobile application (Android & iOS)
│   │   ├── lib/                # Modular Clean Architecture (Auth, Student, Principal/Faculty)
│   │   └── test/               # Flutter unit & widget tests
│   └── web/                    # Next.js 14 full-stack app & Route Handlers
│       ├── src/app/api/v1/     # REST API Route Handlers
│       ├── src/app/principal/  # Real-time Principal Dynamic QR Display
│       ├── src/app/admin/      # Admin Console (Users, Curricula, Audit Logs)
│       └── __tests__/          # Jest integration & security tests
├── packages/
│   └── shared-docs/            # API specifications and cross-platform contracts
├── prisma/
│   ├── schema.prisma           # 15 normalized entities & relational constraints
│   ├── migrations/             # SQL migrations
│   └── seed.ts                 # Realistic university seed script
├── docs/
│   ├── architecture.md         # End-to-end architecture & state machines
│   ├── database.md             # Schema specification, indexes, and concurrency
│   ├── api.md                  # RESTful API contracts (/api/v1)
│   ├── security.md             # Threat modeling & security guarantees
│   └── deployment.md           # Vercel, Neon PostgreSQL, and Mobile store guides
├── .env.example                # Sample environment configuration
└── README.md
```

---

## 2. Core Security & Attendance Features

1. **Dynamic Single-Use QR Rotation**:
   - Each QR code payload contains 256 bits of cryptographic entropy (`crypto.randomBytes(32)`).
   - Valid for a configurable window (15–30 seconds, default 20s).
   - Once an enrolled student scans the code, the backend acquires a row-level lock (`SELECT ... FOR UPDATE`), consumes the token (`status: 'USED'`), records attendance, and immediately authorizes and returns the subsequent generation token (`QR #002`).
   - If two students scan simultaneously, only one redemption succeeds; the other transaction fails safely with `400 QR_ALREADY_USED`.

2. **Server-Derived Identity**:
   - Students authenticate via Firebase Authentication.
   - The Next.js backend verifies the Firebase ID token cryptographically, resolves the user in PostgreSQL by verified UID, and checks account status.
   - The client never supplies student IDs, roles, or enrollment status.

3. **Strict Role-Based Routing**:
   - Four server-enforced roles: `ADMINISTRATOR`, `PRINCIPAL`, `FACULTY`, `STUDENT`.
   - Single unified sign-in: users cannot choose or spoof their privilege level.

4. **Principal Live Screen**:
   - Real-time countdown timer showing seconds remaining before automatic rotation.
   - Live counter: Students Present, Students Remaining, and Enrolled Total.
   - Instant scan feed highlighting the latest check-in.
   - Emergency controls: "Rotate QR Now", "End Attendance Session", "Cancel Session".

5. **Audited Workflow**:
   - All session launches, session terminations, and manual attendance status corrections are permanently recorded in `audit_logs` with editor identity, timestamps, and reason justifications.

---

## 3. Technology Stack

- **Mobile App**: Flutter 3.x, Dart 3.x, Riverpod state management, Dio networking, Mobile Scanner.
- **Backend API**: Next.js 14 Route Handlers under `/api/v1`, TypeScript, Zod validation.
- **Database & ORM**: Managed PostgreSQL (Neon / Supabase), Prisma ORM with versioned migrations.
- **Authentication**: Firebase Authentication ID tokens verified on the server via Firebase Admin SDK.
- **Testing**: Jest for backend concurrency and security invariants, Flutter Test for mobile widget and domain unit tests.

---

## 4. Quickstart: Running Locally

### Prerequisites
- Node.js (v18+) & npm (v9+)
- Flutter SDK (v3.24+)
- PostgreSQL database URL (or Neon serverless instance)

### 1. Configure Environment Variables
Copy `.env.example` to `apps/web/.env`:
```bash
cp .env.example apps/web/.env
```
Update `DATABASE_URL` with your PostgreSQL connection string.

### 2. Generate Prisma Client & Run Seed
```bash
# In apps/web
cd apps/web
npm install
npm run prisma:generate
npm run prisma:seed
```

### 3. Launch Next.js Web Portal & API
```bash
npm run dev
```
The web dashboard and API are now live at `http://localhost:3000`.
- **Live Principal Dashboard**: `http://localhost:3000`
- **Attendance Reports & CSV Export**: `http://localhost:3000/reports`
- **Admin Console & Audit Trail**: `http://localhost:3000/admin`

### 4. Launch Flutter Mobile Application
In a separate terminal:
```bash
cd apps/mobile
flutter pub get
flutter run
```

---

## 5. Automated Test Suites

### Backend Security & Concurrency Tests (Jest)
Runs the 16 core test specifications including race conditions, expired QR rejection, single-use token consumption, and role-based access control:
```bash
cd apps/web
npm test
```

### Mobile Widget & Unit Tests (Flutter)
Verifies single-login screen constraints, deep-link QR parsing, and error-handling state machines:
```bash
cd apps/mobile
flutter test
```

---

## 6. Production Deployment

### Vercel (Next.js Backend & Dashboard)
1. Import repository into Vercel and set Root Directory to `apps/web`.
2. Configure environment variables (`DATABASE_URL`, `FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY`).
3. Set Build Command: `npx prisma generate --schema=../../prisma/schema.prisma && next build`.

### Managed PostgreSQL (Neon)
1. Use connection pooling (PgBouncer port `6543`) for `DATABASE_URL`.
2. Run database migrations: `npx prisma migrate deploy --schema=prisma/schema.prisma`.

For comprehensive details, refer to the [Deployment Guide](docs/deployment.md).
