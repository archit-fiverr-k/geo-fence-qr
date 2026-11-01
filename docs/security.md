# Application Security Architecture & Threat Model

## 1. Threat Modeling & Countermeasures

| Threat Vector | Attack Scenario | Implemented Defense Mechanism |
|---|---|---|
| **Screenshot Sharing** | Absent student has classmate take photo of QR and text it to them. | **Single-use consumption + 15-20s expiration**: The moment a student in class scans it, the token is consumed. Any photo sent out of the classroom arrives expired or consumed (`QR_ALREADY_USED`). |
| **Simultaneous Race Condition** | Two students hit the scan endpoint at the exact same millisecond with identical token. | **PostgreSQL Row-Level Locking (`FOR UPDATE`) & Atomic Transaction**: One transaction acquires the lock and transitions status to `USED`. The second transaction observes the consumed status and fails safely with `400 QR_ALREADY_USED`. |
| **Token Forgery** | Attacker generates arbitrary tokens attempting to spoof attendance. | **Server-side Cryptographic Entropy**: Tokens are 256-bit secure hex strings (`crypto.randomBytes(32)`). They cannot be predicted or brute-forced. |
| **Identity Spoofing** | Student alters HTTP payload to pass a friend's `studentId`. | **Server-Derived Identity**: Client never submits `studentId`. Identity is extracted strictly by verifying the Firebase ID Token signature and resolving `users.firebase_uid` in PostgreSQL. |
| **Brute Force & Denial of Service** | Bot script floods scan endpoint with invalid tokens. | **IP & User Rate Limiting**: Next.js route rate-limiting throttles repeated invalid attempts. Token lookups are indexed. |
| **Database Tampering** | Unauthorized faculty member attempts to alter attendance records unobserved. | **Immutable Audit Logging**: Every manual status modification logs the operator, old value, new value, reason, and timestamp to `audit_logs`. |

---

## 2. Server-Side Identity Verification Flow

```mermaid
sequenceDiagram
    autonumber
    actor Student as Student Mobile App
    participant API as Next.js API (/api/v1)
    participant FB as Firebase Authentication
    participant DB as Neon PostgreSQL

    Student->>API: POST /api/v1/attendance/scan (Bearer <ID_Token>, token)
    API->>FB: Verify Firebase ID Token Signature & Expiry
    FB-->>API: Verified Claims (UID, email)
    API->>DB: Query User & Student Profile where firebase_uid = UID
    DB-->>API: User Record (id, role: STUDENT, status: ACTIVE)
    
    alt User Inactive or Suspended
        API-->>Student: 403 Account Inactive
    else User Not Student
        API-->>Student: 403 Forbidden Role
    end

    API->>DB: BEGIN TRANSACTION
    API->>DB: SELECT * FROM qr_tokens WHERE token = $token FOR UPDATE
    
    alt Token Missing
        API->>DB: ROLLBACK
        API-->>Student: 400 INVALID_QR
    else Token Status == 'USED'
        API->>DB: ROLLBACK
        API-->>Student: 400 QR_ALREADY_USED
    else Token Expired
        API->>DB: UPDATE qr_tokens SET status='EXPIRED'
        API->>DB: COMMIT
        API-->>Student: 400 QR_EXPIRED
    end

    API->>DB: Verify Enrollment & Prevent Duplicate Attendance
    API->>DB: UPDATE qr_tokens SET status='USED', consumed_by=$studentId
    API->>DB: INSERT INTO attendance_records (session_id, student_id, ...)
    API->>DB: INSERT INTO qr_tokens (next generation)
    API->>DB: INSERT INTO audit_logs (...)
    API->>DB: COMMIT TRANSACTION
    API-->>Student: 200 Attendance Confirmed (markedAt, courseName)
```

---

## 3. Residual Risk & Limitations

While single-use QR rotation with short expiration prevents asynchronous screenshot sharing, live high-definition video streaming across low-latency connections (e.g., video calls) could potentially enable an offsite accomplice to scan before an onsite student does.
- **University Mitigations**:
  - Rotating the screen quickly upon scan ensures only the physically proximate student scanning first succeeds.
  - Optional campus geofencing or Wi-Fi BSSID verification can be layered for higher-security environments.
