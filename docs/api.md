# RESTful API Specification (/api/v1)

All endpoints accept and return `application/json` unless otherwise specified.
Authentication is enforced via Bearer tokens in the HTTP `Authorization` header:
`Authorization: Bearer <firebase_id_token>`

---

## 1. Authentication & Profile Endpoints

### `GET /api/v1/me`
Retrieves current authenticated user's base identity, role, and university affiliation.
- **Headers**: `Authorization: Bearer <token>`
- **Response 200**:
  ```json
  {
    "success": true,
    "user": {
      "id": "uuid",
      "email": "user@university.edu",
      "fullName": "Prof. Alan Turing",
      "role": "FACULTY",
      "status": "ACTIVE",
      "university": {
        "id": "uuid",
        "name": "State University",
        "code": "SU"
      }
    }
  }
  ```

### `GET /api/v1/me/profile`
Retrieves detailed profile based on role (includes student registration details or faculty department assignments).
- **Headers**: `Authorization: Bearer <token>`
- **Response 200**:
  ```json
  {
    "success": true,
    "role": "STUDENT",
    "profile": {
      "studentIdNumber": "CS-2024-042",
      "currentSemester": 3,
      "batchYear": "2024",
      "department": { "id": "uuid", "name": "Computer Science", "code": "CS" },
      "enrollments": [
        { "courseId": "uuid", "courseCode": "CS201", "courseName": "Data Structures" }
      ]
    }
  }
  ```

---

## 2. Principal & Faculty Session Endpoints

### `POST /api/v1/attendance-sessions`
Starts a new attendance session for an authorized scheduled class.
- **Roles**: `PRINCIPAL`, `FACULTY` (if assigned to course)
- **Request Body**:
  ```json
  {
    "scheduleId": "uuid",
    "qrRefreshSeconds": 20,
    "notes": "Mid-term lecture session"
  }
  ```
- **Response 201**:
  ```json
  {
    "success": true,
    "session": {
      "id": "uuid",
      "scheduleId": "uuid",
      "courseName": "Data Structures",
      "courseCode": "CS201",
      "status": "ACTIVE",
      "startedAt": "2026-10-25T10:00:00.000Z",
      "qrRefreshSeconds": 20
    },
    "currentQr": {
      "id": "uuid",
      "token": "a4f89b...",
      "generation": 1,
      "expiresAt": "2026-10-25T10:00:20.000Z",
      "expiresInSeconds": 20
    }
  }
  ```

### `GET /api/v1/attendance-sessions/:id`
Retrieves real-time session state, active QR code token, present student count, total enrolled count, and recent check-ins.
- **Response 200**:
  ```json
  {
    "success": true,
    "session": {
      "id": "uuid",
      "status": "ACTIVE",
      "courseName": "Data Structures",
      "totalEnrolled": 45,
      "presentCount": 38,
      "remainingCount": 7,
      "currentQr": {
        "id": "uuid",
        "token": "b7e21a...",
        "generation": 39,
        "expiresAt": "2026-10-25T10:14:40.000Z",
        "expiresInSeconds": 14
      },
      "recentCheckIns": [
        {
          "studentName": "Grace Hopper",
          "studentIdNumber": "CS-2024-001",
          "markedAt": "2026-10-25T10:14:26.000Z"
        }
      ]
    }
  }
  ```

### `POST /api/v1/attendance-sessions/:id/qr`
Manually requests rotation or refresh for an expired QR token.
- **Response 200**:
  ```json
  {
    "success": true,
    "currentQr": {
      "id": "uuid",
      "token": "c8d19f...",
      "generation": 40,
      "expiresAt": "2026-10-25T10:15:00.000Z",
      "expiresInSeconds": 20
    }
  }
  ```

### `POST /api/v1/attendance-sessions/:id/end`
Closes the session. Marks session status as `ENDED`.
- **Response 200**:
  ```json
  {
    "success": true,
    "message": "Attendance session successfully ended.",
    "summary": {
      "totalEnrolled": 45,
      "presentCount": 42,
      "attendancePercentage": 93.3
    }
  }
  ```

---

## 3. Student Attendance Endpoints

### `POST /api/v1/attendance/scan`
Atomically redeems single-use QR token and marks attendance for the authenticated student.
- **Role**: `STUDENT`
- **Request Body**:
  ```json
  {
    "token": "b7e21a..."
  }
  ```
- **Response 200 (Success)**:
  ```json
  {
    "success": true,
    "attendanceId": "uuid",
    "courseName": "Data Structures",
    "courseCode": "CS201",
    "studentName": "Grace Hopper",
    "markedAt": "2026-10-25T10:14:26.000Z",
    "status": "PRESENT"
  }
  ```
- **Error Responses**:
  - `400 QR_EXPIRED`: The QR code has expired. Scan the currently displayed code.
  - `400 QR_ALREADY_USED`: The token was consumed by another student.
  - `400 ALREADY_MARKED`: You have already recorded attendance for this class.
  - `403 NOT_ENROLLED`: Student is not enrolled in this course.
  - `400 SESSION_CLOSED`: Session is no longer active.

### `GET /api/v1/attendance/me`
Retrieves past attendance history with course names, dates, and status.

### `GET /api/v1/attendance/me/summary`
Retrieves overall and course-wise percentage calculations.
- **Formula**: `(Present Sessions / Total Eligible Completed Sessions) * 100`

---

## 4. Administrative & Reporting Endpoints

### `GET /api/v1/admin/reports/attendance`
Retrieves institutional attendance records filtered by department, course, or date range.
- **Query Params**: `departmentId`, `courseId`, `startDate`, `endDate`, `format` (`json` or `csv`)
- **Headers**: Admin or authorized Faculty credentials.

### `POST /api/v1/admin/attendance/correction`
Audited manual correction of attendance record (e.g., student excused by dean).
- **Request Body**:
  ```json
  {
    "recordId": "uuid",
    "newStatus": "EXCUSED",
    "reason": "Official medical certificate verified by campus clinic"
  }
  ```
- **Auditing**: Logged to `audit_logs` with editor user ID, old status, new status, and timestamp.
