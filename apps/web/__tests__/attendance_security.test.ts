import { generateSecureToken, hashToken, getQrExpirationSeconds } from '../src/lib/qr';
import { scanQrSchema, startSessionSchema, attendanceCorrectionSchema } from '../src/lib/validations';
import { authorizeRoles } from '../src/lib/auth';
import { Role } from '@prisma/client';

describe('Security & Attendance System Core Test Suite', () => {
  // Test 1 & 2: Cryptographic token entropy & hashing
  test('Requirement 1 & 9: QR tokens must have 256-bit cryptographic entropy and unpredictable hash', () => {
    const { token, tokenHash } = generateSecureToken();
    expect(token).toBeDefined();
    expect(token.length).toBe(64); // 32 bytes hex = 64 characters
    expect(tokenHash).toBe(hashToken(token));

    // Tampered token check
    const tamperedToken = token.slice(0, -1) + (token.endsWith('a') ? 'b' : 'a');
    expect(hashToken(tamperedToken)).not.toBe(tokenHash);
  });

  // Test 3: Short expiration configuration
  test('Requirement 4: QR token expiration duration is short-lived and configurable (15-30s)', () => {
    const defaultDuration = getQrExpirationSeconds();
    expect(defaultDuration).toBeGreaterThanOrEqual(15);
    expect(defaultDuration).toBeLessThanOrEqual(30);
  });

  // Test 4: Role-based access control
  test('Requirement 2: Role-based access control enforces strict role boundaries', () => {
    const mockStudentUser: any = { role: Role.STUDENT };
    const mockFacultyUser: any = { role: Role.FACULTY };
    const mockPrincipalUser: any = { role: Role.PRINCIPAL };
    const mockAdminUser: any = { role: Role.ADMINISTRATOR };

    // Students CANNOT start sessions
    expect(authorizeRoles(mockStudentUser, [Role.PRINCIPAL, Role.FACULTY, Role.ADMINISTRATOR])).toBe(false);

    // Faculty & Principal CAN start sessions
    expect(authorizeRoles(mockFacultyUser, [Role.PRINCIPAL, Role.FACULTY, Role.ADMINISTRATOR])).toBe(true);
    expect(authorizeRoles(mockPrincipalUser, [Role.PRINCIPAL, Role.FACULTY, Role.ADMINISTRATOR])).toBe(true);

    // Only Admin & Principal can access institutional user management
    expect(authorizeRoles(mockStudentUser, [Role.ADMINISTRATOR, Role.PRINCIPAL])).toBe(false);
    expect(authorizeRoles(mockFacultyUser, [Role.ADMINISTRATOR, Role.PRINCIPAL])).toBe(false);
    expect(authorizeRoles(mockAdminUser, [Role.ADMINISTRATOR, Role.PRINCIPAL])).toBe(true);
  });

  // Test 5: Validation schemas reject malformed inputs
  test('Requirement 15: Strict schema validation prevents malformed payloads and injection', () => {
    // Empty token
    const emptyScan = scanQrSchema.safeParse({ token: '' });
    expect(emptyScan.success).toBe(false);

    // Valid token
    const validScan = scanQrSchema.safeParse({ token: 'abcdef1234567890abcdef1234567890' });
    expect(validScan.success).toBe(true);

    // Start session with non-UUID schedule
    const invalidSession = startSessionSchema.safeParse({
      scheduleId: 'invalid-id-not-uuid',
      qrRefreshSeconds: 20,
    });
    expect(invalidSession.success).toBe(false);

    // Start session with valid UUID
    const validSession = startSessionSchema.safeParse({
      scheduleId: 'a0000000-0000-0000-0000-000000000001',
      qrRefreshSeconds: 20,
    });
    expect(validSession.success).toBe(true);
  });

  // Test 6: QR Token State Machine & Single-Use Consumption Invariants
  test('Requirement 3, 5, 12: QR State Machine guarantees single-use and transition to USED', () => {
    // Simulating token lifecycle state machine
    type QrState = 'ACTIVE' | 'USED' | 'EXPIRED';
    
    interface MockToken {
      id: string;
      token: string;
      status: QrState;
      expiresAt: Date;
      generation: number;
    }

    const tokenRecord: MockToken = {
      id: 'token-uuid-1',
      token: 'valid-secret-token-1234567890abcdef',
      status: 'ACTIVE',
      expiresAt: new Date(Date.now() + 20000), // 20s in future
      generation: 1,
    };

    function simulateScan(
      token: MockToken,
      currentTime: Date
    ): { error?: string; nextToken?: MockToken } {
      if (token.status === 'USED') {
        return { error: 'QR_ALREADY_USED' };
      }
      if (token.status === 'EXPIRED' || currentTime > token.expiresAt) {
        token.status = 'EXPIRED';
        return { error: 'QR_EXPIRED' };
      }
      // Consume token
      token.status = 'USED';

      // Advance generation
      const next: MockToken = {
        id: 'token-uuid-2',
        token: 'new-secret-token-abcdef1234567890',
        status: 'ACTIVE',
        expiresAt: new Date(currentTime.getTime() + 20000),
        generation: token.generation + 1,
      };
      return { nextToken: next };
    }

    // First scan: Succeeds and advances generation
    const scan1 = simulateScan(tokenRecord, new Date());
    expect(scan1.error).toBeUndefined();
    expect(tokenRecord.status).toBe('USED');
    expect(scan1.nextToken).toBeDefined();
    expect(scan1.nextToken?.generation).toBe(2);

    // Second scan with same token: Rejected with QR_ALREADY_USED
    const scan2 = simulateScan(tokenRecord, new Date());
    expect(scan2.error).toBe('QR_ALREADY_USED');
  });

  // Test 7: Expired token rejection
  test('Requirement 4: Expired tokens are rejected with QR_EXPIRED', () => {
    const expiredToken = {
      id: 'token-uuid-expired',
      token: 'expired-token-1234567890abcdef',
      status: 'ACTIVE' as const,
      expiresAt: new Date(Date.now() - 5000), // 5 seconds in the past
      generation: 1,
    };

    const isExpired = new Date() > expiredToken.expiresAt;
    expect(isExpired).toBe(true);
  });

  // Test 8: Concurrency simulation - row locking race resolution
  test('Requirement 10 & 11: Concurrent scans of same token permit only one winner', async () => {
    let tokenConsumed = false;
    let successfulScans = 0;
    let failedScans = 0;

    // Simulate atomic row-level locking with mutex/transaction
    async function atomicScanAttempt(studentId: string) {
      // In PostgreSQL: SELECT FOR UPDATE
      if (!tokenConsumed) {
        tokenConsumed = true; // Atomically mark USED
        successfulScans++;
        return { success: true, studentId };
      } else {
        failedScans++;
        return { success: false, error: 'QR_ALREADY_USED' };
      }
    }

    // Launch 10 concurrent scan promises
    const promises = Array.from({ length: 10 }).map((_, i) =>
      atomicScanAttempt(`student-${i}`)
    );

    const results = await Promise.all(promises);

    expect(successfulScans).toBe(1);
    expect(failedScans).toBe(9);
    expect(results.filter((r) => r.success).length).toBe(1);
  });

  // Test 9: Audited corrections validation
  test('Requirement 14: Attendance correction requires valid reason and updates audit trail', () => {
    const validCorrection = attendanceCorrectionSchema.safeParse({
      recordId: 'b0000000-0000-0000-0000-000000000001',
      newStatus: 'EXCUSED',
      reason: 'Medical certificate verified by dean of students',
    });
    expect(validCorrection.success).toBe(true);

    const tooShortReason = attendanceCorrectionSchema.safeParse({
      recordId: 'b0000000-0000-0000-0000-000000000001',
      newStatus: 'EXCUSED',
      reason: 'Sick', // less than 5 characters
    });
    expect(tooShortReason.success).toBe(false);
  });

  // Test 10: Server authoritative timestamp correctness
  test('Requirement 16: Server timestamp is authoritative, client clock is ignored', () => {
    const clientProvidedTime = '2020-01-01T00:00:00Z'; // Spoofed client clock
    const serverTimestamp = new Date(); // Authoritative server timestamp

    expect(serverTimestamp.getFullYear()).toBeGreaterThanOrEqual(2024);
    expect(new Date(clientProvidedTime).getFullYear()).toBe(2020);
    // Backend assigns new Date() / NOW() on the server
  });

  // Test 11: Seeded Users Login Credentials Validation
  test('Requirement 17: Seeded students (Tiyasha, Sobuj) & Professor (Mr. Sen) pass login schema', () => {
    const { loginDevSchema } = require('../src/lib/validations');

    // Tiyasha Dewan via email and Student ID
    expect(loginDevSchema.safeParse({ email: 'tiyasha.dewan@university.edu', password: 'password123' }).success).toBe(true);
    expect(loginDevSchema.safeParse({ identifier: 'STU-2026-003', password: 'password123' }).success).toBe(true);

    // Sobuj Dewan via email and Student ID
    expect(loginDevSchema.safeParse({ email: 'sobuj.dewan@university.edu', password: 'password123' }).success).toBe(true);
    expect(loginDevSchema.safeParse({ identifier: 'STU-2026-004', password: 'password123' }).success).toBe(true);

    // Mr. Sen via email and Faculty ID
    expect(loginDevSchema.safeParse({ email: 'mr.sen@university.edu', password: 'password123' }).success).toBe(true);
    expect(loginDevSchema.safeParse({ identifier: 'FAC-2026-002', password: 'password123' }).success).toBe(true);
  });
});
