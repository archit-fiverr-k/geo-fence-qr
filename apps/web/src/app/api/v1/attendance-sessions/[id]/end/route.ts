import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { createAuditLog } from '@/lib/audit';

export async function POST(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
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
        { success: false, message: 'Forbidden' },
        { status: 403 }
      );
    }

    const sessionId = params.id;
    const session = await prisma.attendanceSession.findUnique({
      where: { id: sessionId },
      include: {
        schedule: {
          include: {
            course: {
              include: {
                enrollments: { where: { status: 'ACTIVE' } },
              },
            },
          },
        },
        _count: {
          select: { attendanceRecords: true },
        },
      },
    });

    if (!session) {
      return NextResponse.json(
        { success: false, message: 'Session not found' },
        { status: 404 }
      );
    }

    if (session.status !== 'ACTIVE') {
      return NextResponse.json(
        { success: false, message: `Session is already ${session.status.toLowerCase()}` },
        { status: 400 }
      );
    }

    // Atomically end session and expire all active tokens
    await prisma.$transaction([
      prisma.attendanceSession.update({
        where: { id: sessionId },
        data: {
          status: 'ENDED',
          endedAt: new Date(),
        },
      }),
      prisma.qrToken.updateMany({
        where: { sessionId, status: 'ACTIVE' },
        data: { status: 'EXPIRED' },
      }),
    ]);

    const totalEnrolled = session.schedule.course.enrollments.length;
    const presentCount = session._count.attendanceRecords;
    const attendancePercentage = totalEnrolled > 0
      ? Math.round((presentCount / totalEnrolled) * 1000) / 10
      : 0;

    await createAuditLog({
      performedByUserId: user.id,
      action: 'SESSION_ENDED',
      entityType: 'AttendanceSession',
      entityId: sessionId,
      metadata: {
        courseCode: session.schedule.course.courseCode,
        totalEnrolled,
        presentCount,
        attendancePercentage,
      },
    });

    return NextResponse.json({
      success: true,
      message: 'Attendance session successfully ended',
      summary: {
        sessionId,
        status: 'ENDED',
        totalEnrolled,
        presentCount,
        attendancePercentage,
      },
    });
  } catch (err: any) {
    console.error('End session error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
