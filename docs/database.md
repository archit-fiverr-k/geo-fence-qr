# Database

PostgreSQL, hosted on Neon. `backend/src/db/migrate.ts` adds the columns, tables and indexes the backend needs to an existing set of base tables. It only adds or repairs, and it is safe to run again.

The base tables came from earlier versions, and the repository has no script that creates exactly these tables. `backend/src/db/schema.sql` and `prisma/schema.prisma` describe older designs and do not match the live database. To set up a new database, copy the structure as shown in [Setup and deployment](deployment.md#1-database).

## Main tables

```mermaid
erDiagram
  departments ||--o{ students : has
  departments ||--o{ professors : has
  departments ||--o{ courses : owns
  departments ||--o{ student_registrations : receives
  users ||--o| students : "signs in as"
  users ||--o| professors : "signs in as"
  professors ||--o{ lectures : teaches
  courses ||--o{ lectures : "taught in"
  lectures ||--o{ attendance_sessions : opens
  attendance_sessions ||--o{ qr_tokens : issues
  lectures ||--o{ attendance : records
  students ||--o{ attendance : "marked in"
```

| Table | Holds |
|---|---|
| `users` | Sign-in email, name, password hash, role, status, lockout and session versions |
| `students` | Roll number, department, year, section, first day that counts (`attendance_from`) |
| `professors` | Employee ID, department, and whether they are the HOD (`is_hod`) |
| `departments`, `courses` | Departments and their subjects |
| `course_assignments` | Which professor teaches which subject |
| `lectures` | One class: subject, professor, date, time, room, year and section, status |
| `attendance_sessions` | One opening of attendance, with the allowed area if there is one |
| `qr_tokens` | Each code's hash, order number, status and expiry |
| `attendance` | One row per student marked present, with location evidence and the phone's hashed identifier |
| `student_registrations` | Requests waiting for the HOD, and decided ones |
| `attendance_logs` | Attendance started, marked and ended |
| `audit_logs` | HOD approvals, rejections, account changes and password resets |
| `notifications` | Messages for a user. The API can read them, but nothing in the backend creates them yet |

Absent students have no row in `attendance`. They are worked out by comparing the class list with the rows that exist.

Each accepted scan is also copied to `attendance_records`, a table from an earlier version. `enrollments` is read only for old classes that have no year set. Other tables, such as `faculty`, `semesters` and `class_schedules`, are also left over from earlier versions.

Professors have the role `FACULTY` in `users`. An HOD is a professor with `is_hod` set, not a separate role.

## Rules the database enforces

| Rule | Unique index or constraint |
|---|---|
| A student is marked once per class | `attendance (lecture_id, student_id)` |
| A phone marks one student per class | `uq_attendance_lecture_device` |
| A session has one active code | `uq_qr_tokens_one_active_per_session` |
| A class has one active session | `uq_attendance_sessions_one_active_per_lecture` |
| An email has one waiting registration | `uq_student_registrations_pending_email` |
| A roll number has one waiting registration | `uq_student_registrations_pending_roll` |

These hold even if two requests arrive at the same instant or the program has a mistake.

## Transactions

- **Scan:** using up the code, adding the attendance row and creating the next code happen together. If any step fails, the code stays usable.
- **Replacing a code:** the session row is locked, so only one new code is created.
- **Approval:** the registration is locked while the user and student are created, so approving twice makes one student.

## Dates and times

`APP_TIMEZONE` decides which classes are today. The default is `Asia/Kolkata`.
