import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { startSessionSchema } from '@/lib/validations';
import { generateSecureToken, getQrExpirationSeconds } from '@/lib/qr';
import { createAuditLog } from '@/lib/audit';

export async function POST(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json(
        { success: false, message: auth.error || 'Unauthorized' },
        { status: auth.statusCode || 401 }
      );
    }

    const { user } = auth;
    if (!authorizeRoles(user, ['ADMINISTRATOR', 'PRINCIPAL', 'FACULTY'])) {
      return NextResponse.json(
        { success: false, message: 'Forbidden: Insufficient privileges to start attendance sessions' },
        { status: 403 }
      );
    }

    const body = await req.json();
    const parsed = startSessionSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json(
        { success: false, message: 'Validation failed', errors: parsed.error.format() },
        { status: 400 }
      );
    }

    const { scheduleId, qrRefreshSeconds, notes } = parsed.data;

    // Verify schedule exists
    const schedule = await prisma.classSchedule.findUnique({
      where: { id: scheduleId },
      include: {
        course: true,
        faculty: { include: { user: true } },
        classroom: true,
      },
    });

    if (!schedule) {
      return NextResponse.json(
        { success: false, message: 'Class schedule not found' },
        { status: 404 }
      );
    }

    // If caller is FACULTY, verify faculty owns this schedule unless user is PRINCIPAL or ADMIN
    if (user.role === 'FACULTY' && schedule.faculty?.userId !== user.id) {
      return NextResponse.json(
        { success: false, message: 'Forbidden: You are not assigned to instruct this class schedule' },
        { status: 403 }
      );
    }

    const durationSeconds = qrRefreshSeconds || getQrExpirationSeconds();

    // Check for an already active session for this schedule
    let activeSession = await prisma.attendanceSession.findFirst({
      where: {
        scheduleId,
        status: 'ACTIVE',
      },
      include: {
        schedule: { include: { course: true, classroom: true } },
        qrTokens: {
          where: { status: 'ACTIVE', expiresAt: { gt: new Date() } },
          orderBy: { generation: 'desc' },
          take: 1,
        },
      },
    });

    if (activeSession) {
      let currentToken = activeSession.qrTokens[0];
      if (!currentToken) {
        // Generate new active token for existing session
        const { token, tokenHash } = generateSecureToken();
        const expiresAt = new Date(Date.now() + durationSeconds * 1000);
        
        const lastToken = await prisma.qrToken.findFirst({
          where: { sessionId: activeSession.id },
          orderBy: { generation: 'desc' },
        });
        const generation = (lastToken?.generation || 0) + 1;

        currentToken = await prisma.qrToken.create({
          data: {
            sessionId: activeSession.id,
            token,
            tokenHash,
            generation,
            expiresAt,
            status: 'ACTIVE',
          },
        });

        await prisma.attendanceSession.update({
          where: { id: activeSession.id },
          data: { currentTokenId: currentToken.id },
        });
      }

      return NextResponse.json({
        success: true,
        message: 'Active attendance session already in progress',
        session: {
          id: activeSession.id,
          scheduleId: activeSession.scheduleId,
          courseName: activeSession.schedule.course.courseName,
          courseCode: activeSession.schedule.course.courseCode,
          classroom: `${activeSession.schedule.classroom.building} ${activeSession.schedule.classroom.roomNumber}`,
          status: activeSession.status,
          startedAt: activeSession.startedAt,
          qrRefreshSeconds: activeSession.qrRefreshSeconds,
        },
        currentQr: {
          id: currentToken.id,
          token: currentToken.token,
          generation: currentToken.generation,
          expiresAt: currentToken.expiresAt,
          expiresInSeconds: Math.max(0, Math.round((currentToken.expiresAt.getTime() - Date.now()) / 1000)),
        },
      });
    }

    // Atomic session creation with first token
    const result = await prisma.$transaction(async (tx) => {
      const session = await tx.attendanceSession.create({
        data: {
          scheduleId,
          createdById: user.id,
          status: 'ACTIVE',
          qrRefreshSeconds: durationSeconds,
          notes,
        },
      });

      const { token, tokenHash } = generateSecureToken();
      const expiresAt = new Date(Date.now() + durationSeconds * 1000);

      const qrToken = await tx.qrToken.create({
        data: {
          sessionId: session.id,
          token,
          tokenHash,
          generation: 1,
          expiresAt,
          status: 'ACTIVE',
        },
      });

      const updatedSession = await tx.attendanceSession.update({
        where: { id: session.id },
        data: { currentTokenId: qrToken.id },
      });

      return { session: updatedSession, qrToken };
    });

    await createAuditLog({
      performedByUserId: user.id,
      action: 'SESSION_STARTED',
      entityType: 'AttendanceSession',
      entityId: result.session.id,
      metadata: {
        scheduleId,
        courseCode: schedule.course.courseCode,
        courseName: schedule.course.courseName,
      },
    });

    return NextResponse.json(
      {
        success: true,
        session: {
          id: result.session.id,
          scheduleId: result.session.scheduleId,
          courseName: schedule.course.courseName,
          courseCode: schedule.course.courseCode,
          classroom: `${schedule.classroom.building} ${schedule.classroom.roomNumber}`,
          status: result.session.status,
          startedAt: result.session.startedAt,
          qrRefreshSeconds: result.session.qrRefreshSeconds,
        },
        currentQr: {
          id: result.qrToken.id,
          token: result.qrToken.token,
          generation: result.qrToken.generation,
          expiresAt: result.qrToken.expiresAt,
          expiresInSeconds: durationSeconds,
        },
      },
      { status: 201 }
    );
  } catch (err: any) {
    console.error('Start session error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error', error: err.message },
      { status: 500 }
    );
  }
}

export async function GET(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json(
        { success: false, message: auth.error || 'Unauthorized' },
        { status: auth.statusCode || 401 }
      );
    }

    const sessions = await prisma.attendanceSession.findMany({
      where: { status: 'ACTIVE' },
      include: {
        schedule: {
          include: {
            course: true,
            faculty: { include: { user: true } },
            classroom: true,
          },
        },
        _count: {
          select: { attendanceRecords: true },
        },
      },
      orderBy: { startedAt: 'desc' },
    });

    return NextResponse.json({
      success: true,
      sessions: sessions.map((s) => ({
        id: s.id,
        scheduleId: s.scheduleId,
        courseName: s.schedule.course.courseName,
        courseCode: s.schedule.course.courseCode,
        facultyName: s.schedule.faculty.user.fullName,
        classroom: `${s.schedule.classroom.building} ${s.schedule.classroom.roomNumber}`,
        startedAt: s.startedAt,
        status: s.status,
        presentCount: s._count.attendanceRecords,
      })),
    });
  } catch (err: any) {
    console.error('List sessions error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
