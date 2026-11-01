# Secure University Attendance Management System - System Architecture

## 1. Executive Summary

The **Secure University Attendance Management System** is an enterprise-grade, full-stack attendance tracking platform designed for universities to eliminate proxy attendance, time-fraud, and credential sharing. It pairs a **Flutter Mobile App** (for students and faculty/principal) and a **Next.js 14 Web Portal** (for administrators and principals) with a serverless-ready **PostgreSQL database (Neon / Vercel)** managed via **Prisma ORM**.

---

## 2. Monorepo Structure

```
university-attendance/
├── apps/
│   ├── mobile/                 # Flutter & Dart mobile application (Android & iOS)
│   └── web/                    # Next.js 14 + TypeScript full-stack web app & Route Handlers
├── packages/
│   └── shared-docs/            # API specifications and cross-platform shared documentation
├── prisma/
│   ├── schema.prisma           # Normalized Prisma relational schema
│   ├── migrations/             # Version-controlled SQL migrations
│   └── seed.ts                 # Database seed script for dev/test environments
├── docs/
│   ├── architecture.md         # End-to-end system and flow architecture
│   ├── database.md             # Entity relationships, indexing, and transactional guarantees
│   ├── api.md                  # RESTful API specifications (/api/v1)
│   ├── security.md             # Threat modeling, token rotation, and security mitigations
│   └── deployment.md           # Vercel, Neon PostgreSQL, and Flutter store deployment guide
├── .env.example                # Canonical environment variable specification
└── README.md                   # Repository overview and quickstart guide
```

---

## 3. High-Level System Architecture Diagram

```mermaid
flowchart TD
    subgraph Clients
        FlutterStudent["Flutter App (Student Mode)"]
        FlutterFaculty["Flutter App (Faculty/Principal)"]
        WebAdmin["Next.js Web Dashboard (Admin/Principal)"]
    end

    subgraph "Next.js Edge & Serverless API (/api/v1)"
        AuthMiddleware["Auth & Identity Middleware (Firebase Admin)"]
        RateLimiter["Rate Limiting & Anti-Abuse"]
        
        subgraph Route Handlers
            MeRoutes["/me & /me/profile"]
            SessionRoutes["/attendance-sessions"]
            ScanRoute["/attendance/scan (Atomic Lock)"]
            ReportRoutes["/attendance/reports & exports"]
            AdminRoutes["/admin (CRUD & Audit Logs)"]
        end
    end

    subgraph "Managed PostgreSQL Database (Neon / Vercel)"
        DB_Users[("users & profiles")]
        DB_Schedules[("schedules & enrollments")]
        DB_Sessions[("attendance_sessions")]
        DB_Tokens[("qr_tokens (FOR UPDATE)")]
        DB_Records[("attendance_records (UNIQUE)")]
        DB_Audit[("audit_logs")]
    end

    FlutterStudent -->|Firebase ID Token + QR Scan| RateLimiter
    FlutterFaculty -->|Bearer Token (Start/End Session)| RateLimiter
    WebAdmin -->|Admin Dashboard Session| RateLimiter

    RateLimiter --> AuthMiddleware
    AuthMiddleware --> MeRoutes
    AuthMiddleware --> SessionRoutes
    AuthMiddleware --> ScanRoute
    AuthMiddleware --> ReportRoutes
    AuthMiddleware --> AdminRoutes

    ScanRoute -->|Atomic Transaction + Row Locking| DB_Tokens
    ScanRoute -->|Atomic Insert| DB_Records
    ScanRoute -->|Audit Log| DB_Audit
    SessionRoutes --> DB_Sessions
    AdminRoutes --> DB_Users
    AdminRoutes --> DB_Schedules
```

---

## 4. Dynamic Single-Use QR Lifecycle State Machine

To prevent attendance proxying (students taking photos or streaming QR codes to absent peers), each QR code is strictly:
1. **Cryptographically Unique**: Generated via high-entropy cryptographic random bytes (`crypto.randomBytes(32)`).
2. **Short-Lived**: Valid for only 15–30 seconds before expiring automatically.
3. **Single-Use Atomically Consumed**: Once scanned by an authorized, enrolled student, the token is atomically transitioned from `ACTIVE` to `USED` inside a PostgreSQL transaction (`SELECT ... FOR UPDATE`).
4. **Immediate Rotation**: Upon successful consumption, the backend atomically authorizes and creates the subsequent generation token (`generation: n + 1`), updating the session's active pointer.
5. **Real-time Synchronization**: The principal's screen polls or streams the new token immediately so the next student in line can scan without delay.

```mermaid
stateDiagram-v2
    [*] --> CREATED: Session Started / Previous Token Consumed
    CREATED --> ACTIVE: Server Authorizes Token with Expiration (15-30s)
    
    state ACTIVE {
        [*] --> WaitingForScan
        WaitingForScan --> ConcurrentlyRequested: Student Scans
        ConcurrentlyRequested --> RowLocked: SELECT FOR UPDATE
    }

    ACTIVE --> USED: Valid Scan by Enrolled Student (Atomic Attendance Insert)
    ACTIVE --> EXPIRED: Clock Exceeds expires_at Without Valid Scan
    ACTIVE --> CANCELLED: Principal Ends or Cancels Session

    USED --> [*]: Next Token Generation (n + 1) Emitted
    EXPIRED --> [*]: Token Auto-Refreshed by Principal Display
    CANCELLED --> [*]: Session Closed
```

---

## 5. Security & Isolation Guarantees

1. **Server-Derived Identity**: The client never supplies `studentId`, `role`, or `departmentId`. The backend decrypts/verifies the Firebase ID token, resolves the user in PostgreSQL, verifies their active status, and binds the request strictly to the authentic student profile.
2. **Zero Client Secret Exposure**: Firebase Admin Service Accounts, JWT signing keys, and PostgreSQL connection URIs exist exclusively within secure server environment variables.
3. **Database Uniqueness Guarantee**: `attendance_records` enforces `UNIQUE(session_id, student_id)` at the engine level, guaranteeing no student can ever be double-counted.
