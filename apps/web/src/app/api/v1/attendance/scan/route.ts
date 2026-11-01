import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { scanQrSchema } from '@/lib/validations';
import { generateSecureToken, hashToken } from '@/lib/qr';
import { createAuditLog } from '@/lib/audit';

export async function POST(req: NextRequest) {
  try {
    // 1. Authenticate student
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json(
        { success: false, error_code: 'UNAUTHORIZED', message: auth.error || 'Authentication required' },
        { status: auth.statusCode || 401 }
      );
    }

    const { user } = auth;

    // 2. Role check
    if (user.role !== 'STUDENT') {
      return NextResponse.json(
        { success: false, error_code: 'UNAUTHORIZED', message: 'Only students can mark attendance' },
        { status: 403 }
      );
    }

    // 3. Resolve student profile
    const student = await prisma.student.findUnique({
      where: { userId: user.id },
      include: { user: true },
    });

    if (!student) {
      return NextResponse.json(
        { success: false, error_code: 'UNAUTHORIZED', message: 'Student profile not found' },
        { status: 403 }
      );
    }

    // 4. Validate input payload
    const body = await req.json();
    const parsed = scanQrSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json(
        { success: false, error_code: 'INVALID_QR', message: 'Valid QR token payload is required' },
        { status: 400 }
      );
    }

    let rawToken = parsed.data.token.trim();
    // Support deep link or query param syntax if scanned via scanner URL
    if (rawToken.includes('token=')) {
      rawToken = rawToken.split('token=').pop()?.split('&')[0] || rawToken;
    }

    const tokenHash = hashToken(rawToken);

    // 5. ATOMIC TRANSACTION WITH ROW LOCKING
    const result = await prisma.$transaction(async (tx) => {
      // Find the token row and acquire an exclusive row lock
      const tokenRows: any[] = await tx.$queryRaw`
        SELECT * FROM qr_tokens 
        WHERE (token = ${rawToken} OR token_hash = ${tokenHash}) 
        FOR UPDATE
      `;

      if (!tokenRows || tokenRows.length === 0) {
        return {
          status: 400,
          body: {
            success: false,
            error_code: 'INVALID_QR',
            message: 'This QR code is invalid or unrecognized by the system.',
          },
        };
      }

      const qrToken = tokenRows[0];

      // Single-use check: Has it already been consumed?
      if (qrToken.status === 'USED') {
        return {
          status: 400,
          body: {
            success: false,
            error_code: 'QR_ALREADY_USED',
            message: 'This QR code has already been scanned and consumed. Please scan the current code on the screen.',
          },
        };
      }

      const now = new Date();
      const expiresAt = new Date(qrToken.expires_at);

      // Expiration check
      if (qrToken.status === 'EXPIRED' || now > expiresAt) {
        // Mark as expired in db
        await tx.qrToken.update({
          where: { id: qrToken.id },
          data: { status: 'EXPIRED' },
        });

        return {
          status: 400,
          body: {
            success: false,
            error_code: 'QR_EXPIRED',
            message: 'This QR code has expired. Please scan the newest code on the screen.',
          },
        };
      }

      // Session validation
      const session = await tx.attendanceSession.findUnique({
        where: { id: qrToken.session_id },
        include: {
          schedule: {
            include: {
              course: true,
            },
          },
        },
      });

      if (!session || session.status !== 'ACTIVE') {
        return {
          status: 400,
          body: {
            success: false,
            error_code: 'SESSION_NOT_ACTIVE',
            message: 'The attendance session is no longer active.',
          },
        };
      }

      // Course enrollment check
      const courseId = session.schedule.courseId;
      const enrollment = await tx.courseEnrollment.findUnique({
        where: {
          courseId_studentId: {
            courseId,
            studentId: student.id,
          },
        },
      });

      if (!enrollment || enrollment.status !== 'ACTIVE') {
        return {
          status: 403,
          body: {
            success: false,
            error_code: 'NOT_ENROLLED',
            message: `You are not enrolled in ${session.schedule.course.courseName} (${session.schedule.course.courseCode}).`,
          },
        };
      }

      // Check if student has already recorded attendance for this session
      const existingRecord = await tx.attendanceRecord.findUnique({
        where: {
          sessionId_studentId: {
            sessionId: session.id,
            studentId: student.id,
          },
        },
      });

      if (existingRecord) {
        return {
          status: 400,
          body: {
            success: false,
            error_code: 'ALREADY_MARKED',
            message: 'You have already marked your attendance for this lecture session.',
          },
        };
      }

      // Atomically consume the QR token
      await tx.qrToken.update({
        where: { id: qrToken.id },
        data: {
          status: 'USED',
          consumedAt: now,
          consumedByStudentId: student.id,
        },
      });

      // Insert attendance record
      const attendanceRecord = await tx.attendanceRecord.create({
        data: {
          sessionId: session.id,
          studentId: student.id,
          qrTokenId: qrToken.id,
          status: 'PRESENT',
          markedAt: now,
        },
      });

      // Atomically generate NEXT generation QR token
      const nextGen = qrToken.generation + 1;
      const { token: nextToken, tokenHash: nextTokenHash } = generateSecureToken();
      const nextExpiresAt = new Date(Date.now() + session.qrRefreshSeconds * 1000);

      const nextQrToken = await tx.qrToken.create({
        data: {
          sessionId: session.id,
          token: nextToken,
          tokenHash: nextTokenHash,
          generation: nextGen,
          expiresAt: nextExpiresAt,
          status: 'ACTIVE',
        },
      });

      // Update currentTokenId on session
      await tx.attendanceSession.update({
        where: { id: session.id },
        data: { currentTokenId: nextQrToken.id },
      });

      return {
        status: 200,
        body: {
          success: true,
          attendanceId: attendanceRecord.id,
          courseName: session.schedule.course.courseName,
          courseCode: session.schedule.course.courseCode,
          studentName: student.user.fullName,
          studentIdNumber: student.studentIdNumber,
          markedAt: attendanceRecord.markedAt,
          status: attendanceRecord.status,
          nextGeneration: nextGen,
        },
        auditData: {
          performedByUserId: user.id,
          action: 'ATTENDANCE_MARKED',
          entityType: 'AttendanceRecord',
          entityId: attendanceRecord.id,
          metadata: {
            sessionId: session.id,
            courseCode: session.schedule.course.courseCode,
            studentIdNumber: student.studentIdNumber,
            consumedTokenGen: qrToken.generation,
            nextTokenGen: nextGen,
          },
        },
      };
    });

    if (result.status === 200 && result.auditData) {
      // Async audit log
      createAuditLog(result.auditData).catch(console.error);
    }

    return NextResponse.json(result.body, { status: result.status });
  } catch (err: any) {
    console.error('Attendance scan error:', err);
    return NextResponse.json(
      {
        success: false,
        error_code: 'SERVER_ERROR',
        message: 'A server error occurred while processing attendance. Please try again.',
      },
      { status: 500 }
    );
  }
}
