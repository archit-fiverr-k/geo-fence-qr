# Database Architecture & Schema Specification

## 1. Overview

The database uses PostgreSQL (configured for Neon serverless PostgreSQL with connection pooling via PgBouncer). Object-Relational Mapping and migrations are managed via **Prisma ORM**.

All entity primary keys use UUIDv4 strings. University institutional identifiers (such as student registration numbers and faculty badge numbers) are indexed and stored with unique constraints independently from internal UUIDs.

---

## 2. Entity-Relationship Model

```mermaid
erDiagram
    UNIVERSITIES ||--o{ DEPARTMENTS : contains
    UNIVERSITIES ||--o{ ACADEMIC_YEARS : defines
    UNIVERSITIES ||--o{ USERS : belongs_to
    DEPARTMENTS ||--o{ COURSES : offers
    DEPARTMENTS ||--o{ CLASSROOMS : houses
    DEPARTMENTS ||--o{ STUDENTS : enrolled_in
    DEPARTMENTS ||--o{ FACULTY : employs
    ACADEMIC_YEARS ||--o{ SEMESTERS : comprises
    SEMESTERS ||--o{ CLASS_SCHEDULES : schedules
    COURSES ||--o{ CLASS_SCHEDULES : holds
    COURSES ||--o{ COURSE_ENROLLMENTS : registers
    STUDENTS ||--o{ COURSE_ENROLLMENTS : attends
    FACULTY ||--o{ CLASS_SCHEDULES : teaches
    CLASS_SCHEDULES ||--o{ ATTENDANCE_SESSIONS : generates
    ATTENDANCE_SESSIONS ||--o{ QR_TOKENS : creates
    ATTENDANCE_SESSIONS ||--o{ ATTENDANCE_RECORDS : logs
    STUDENTS ||--o{ ATTENDANCE_RECORDS : earns
    USERS ||--o{ AUDIT_LOGS : performs
```

---

## 3. Schema Entities & Key Fields

### `universities`
- `id`: UUID (Primary Key)
- `name`: String
- `code`: String (Unique)
- `domain`: String (Nullable)
- `created_at`, `updated_at`: Timestamps

### `departments`
- `id`: UUID (Primary Key)
- `university_id`: Foreign Key referencing `universities.id` (ON DELETE CASCADE)
- `name`: String
- `code`: String
- **Constraint**: `UNIQUE(university_id, code)`

### `users`
- `id`: UUID (Primary Key)
- `university_id`: Foreign Key referencing `universities.id`
- `firebase_uid`: String (Unique, derived from Firebase Authentication)
- `email`: String (Unique)
- `full_name`: String
- `role`: Enum (`ADMINISTRATOR`, `PRINCIPAL`, `FACULTY`, `STUDENT`)
- `status`: Enum (`ACTIVE`, `INACTIVE`, `SUSPENDED`)
- `created_at`, `updated_at`: Timestamps

### `students`
- `id`: UUID (Primary Key)
- `user_id`: Foreign Key referencing `users.id` (Unique, 1-to-1)
- `department_id`: Foreign Key referencing `departments.id`
- `student_id_number`: String (Unique, institutional student ID)
- `current_semester`: Integer
- `batch_year`: String

### `faculty`
- `id`: UUID (Primary Key)
- `user_id`: Foreign Key referencing `users.id` (Unique, 1-to-1)
- `department_id`: Foreign Key referencing `departments.id`
- `faculty_id_number`: String (Unique, institutional faculty ID)
- `designation`: String

### `courses` & `course_enrollments`
- `courses.id`: UUID (Primary Key)
- `courses.course_code`: String
- `course_enrollments.course_id`: Foreign Key referencing `courses.id`
- `course_enrollments.student_id`: Foreign Key referencing `students.id`
- **Constraint**: `UNIQUE(course_id, student_id)`

### `class_schedules`
- `id`: UUID (Primary Key)
- `course_id`, `faculty_id`, `classroom_id`, `semester_id`: Foreign Keys
- `day_of_week`: Integer (1 = Monday, 7 = Sunday)
- `start_time`: String ("HH:MM")
- `end_time`: String ("HH:MM")

### `attendance_sessions`
- `id`: UUID (Primary Key)
- `schedule_id`: Foreign Key referencing `class_schedules.id`
- `created_by_id`: Foreign Key referencing `users.id`
- `status`: Enum (`ACTIVE`, `ENDED`, `CANCELLED`)
- `started_at`: Authoritative server timestamp
- `ended_at`: Timestamp (Nullable)
- `current_token_id`: UUID (Nullable)
- `qr_refresh_seconds`: Integer (Default 20)

### `qr_tokens`
- `id`: UUID (Primary Key)
- `session_id`: Foreign Key referencing `attendance_sessions.id`
- `token_hash`: SHA-256 hash of the generated token
- `token`: Cryptographically generated token payload
- `generation`: Integer sequence (1, 2, 3...)
- `status`: Enum (`ACTIVE`, `USED`, `EXPIRED`)
- `consumed_at`: Timestamp (Nullable)
- `consumed_by_student_id`: Foreign Key referencing `students.id` (Nullable)
- `expires_at`: Timestamp

### `attendance_records`
- `id`: UUID (Primary Key)
- `session_id`: Foreign Key referencing `attendance_sessions.id`
- `student_id`: Foreign Key referencing `students.id`
- `qr_token_id`: Foreign Key referencing `qr_tokens.id`
- `status`: Enum (`PRESENT`, `ABSENT`, `EXCUSED`)
- `marked_at`: Authoritative server timestamp
- `is_corrected`: Boolean (Default false)
- `corrected_by_user_id`: Foreign Key referencing `users.id`
- `corrected_at`: Timestamp
- **Constraint**: `UNIQUE(session_id, student_id)` — strictly prevents double-counting.

### `audit_logs`
- `id`: UUID (Primary Key)
- `performed_by_user_id`: Foreign Key referencing `users.id`
- `action`: String (e.g., `SESSION_STARTED`, `ATTENDANCE_MARKED`, `ATTENDANCE_CORRECTED`)
- `entity_type`: String (`AttendanceSession`, `AttendanceRecord`, `User`)
- `entity_id`: String
- `metadata`: JSONB
- `ip_address`: String
- `user_agent`: String
- `created_at`: Timestamp

---

## 4. Concurrency & Transactional Invariants

When `POST /api/v1/attendance/scan` executes:
1. An atomic PostgreSQL transaction begins (`prisma.$transaction`).
2. The active QR token row is locked with `FOR UPDATE` or updated conditionally:
   ```sql
   UPDATE qr_tokens 
   SET status = 'USED', consumed_at = NOW(), consumed_by_student_id = $1 
   WHERE id = $2 AND status = 'ACTIVE' AND expires_at > NOW() 
   RETURNING id;
   ```
3. If zero rows are updated, the transaction aborts with `QR_ALREADY_USED` or `QR_EXPIRED`.
4. The attendance record is inserted into `attendance_records`. If a duplicate exists, the database unique constraint raises an error and the transaction is automatically rolled back.
5. The subsequent generation QR token is generated and persisted.
6. The audit log entry is written.
7. The transaction commits atomically.
