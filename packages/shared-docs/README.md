# Shared Architecture & API Contracts

This package contains shared documentation, TypeScript interfaces, and API contract specifications consumed by both the **Next.js Web Portal** (`apps/web`) and the **Flutter Mobile Application** (`apps/mobile`).

## Shared Contracts

- **Base Route**: `/api/v1`
- **Authentication**: Bearer Firebase ID Token (`Authorization: Bearer <token>`)
- **Error Codes**:
  - `QR_EXPIRED`: QR token is older than the configured refresh duration (default 20s).
  - `QR_ALREADY_USED`: Single-use token has already been consumed by an eligible student.
  - `SESSION_NOT_ACTIVE`: Attendance session has been ended or cancelled.
  - `NOT_ENROLLED`: Student is not actively enrolled in the course.
  - `ALREADY_MARKED`: Student has already marked attendance for this session.
  - `INVALID_QR`: Token is malformed, tampered, or unrecognized.
  - `UNAUTHORIZED`: Invalid or missing credentials, or inactive account.

For full REST API schemas, refer to `docs/api.md`.
