import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { generateSecureToken } from '@/lib/qr';

export async function GET(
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

    const sessionId = params.id;
    const session = await prisma.attendanceSession.findUnique({
      where: { id: sessionId },
      include: {
        schedule: {
          include: {
            course: {
              include: {
                enrollments: {
                  where: { status: 'ACTIVE' },
                },
              },
            },
            faculty: { include: { user: true } },
            classroom: true,
          },
        },
        attendanceRecords: {
          include: {
            student: { include: { user: true } },
          },
          orderBy: { markedAt: 'desc' },
        },
      },
    });

    if (!session) {
      return NextResponse.json(
        { success: false, message: 'Attendance session not found' },
        { status: 404 }
      );
    }

    const totalEnrolled = session.schedule.course.enrollments.length;
    const presentCount = session.attendanceRecords.length;
    const remainingCount = Math.max(0, totalEnrolled - presentCount);

    // Fetch current active QR token
    let currentToken = await prisma.qrToken.findFirst({
      where: {
        sessionId,
        status: 'ACTIVE',
        expiresAt: { gt: new Date() },
      },
      orderBy: { generation: 'desc' },
    });

    // If session is ACTIVE and no valid active token exists (e.g. expired without scan),
    // automatically rotate and authorize the next token so the principal screen stays seamless
    if (!currentToken && session.status === 'ACTIVE') {
      const lastToken = await prisma.qrToken.findFirst({
        where: { sessionId },
        orderBy: { generation: 'desc' },
      });

      // Mark old active tokens as expired
      await prisma.qrToken.updateMany({
        where: { sessionId, status: 'ACTIVE' },
        data: { status: 'EXPIRED' },
      });

      const { token, tokenHash } = generateSecureToken();
      const expiresAt = new Date(Date.now() + session.qrRefreshSeconds * 1000);
      const nextGen = (lastToken?.generation || 0) + 1;

      currentToken = await prisma.qrToken.create({
        data: {
          sessionId,
          token,
          tokenHash,
          generation: nextGen,
          expiresAt,
          status: 'ACTIVE',
        },
      });

      await prisma.attendanceSession.update({
        where: { id: sessionId },
        data: { currentTokenId: currentToken.id },
      });
    }

    const expiresInSeconds = currentToken
      ? Math.max(0, Math.round((currentToken.expiresAt.getTime() - Date.now()) / 1000))
      : 0;

    return NextResponse.json({
      success: true,
      session: {
        id: session.id,
        status: session.status,
        scheduleId: session.scheduleId,
        courseName: session.schedule.course.courseName,
        courseCode: session.schedule.course.courseCode,
        facultyName: session.schedule.faculty.user.fullName,
        classroom: `${session.schedule.classroom.building} ${session.schedule.classroom.roomNumber}`,
        startedAt: session.startedAt,
        endedAt: session.endedAt,
        qrRefreshSeconds: session.qrRefreshSeconds,
        totalEnrolled,
        presentCount,
        remainingCount,
        currentQr: currentToken
          ? {
              id: currentToken.id,
              token: currentToken.token,
              generation: currentToken.generation,
              expiresAt: currentToken.expiresAt,
              expiresInSeconds,
            }
          : null,
        recentCheckIns: session.attendanceRecords.slice(0, 15).map((r) => ({
          recordId: r.id,
          studentName: r.student.user.fullName,
          studentIdNumber: r.student.studentIdNumber,
          markedAt: r.markedAt,
          status: r.status,
        })),
      },
    });
  } catch (err: any) {
    console.error('Get session error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
