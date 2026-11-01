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
    });

    if (!session) {
      return NextResponse.json(
        { success: false, message: 'Session not found' },
        { status: 404 }
      );
    }

    // Atomically cancel session and expire active tokens
    await prisma.$transaction([
      prisma.attendanceSession.update({
        where: { id: sessionId },
        data: {
          status: 'CANCELLED',
          endedAt: new Date(),
        },
      }),
      prisma.qrToken.updateMany({
        where: { sessionId, status: 'ACTIVE' },
        data: { status: 'EXPIRED' },
      }),
    ]);

    await createAuditLog({
      performedByUserId: user.id,
      action: 'SESSION_CANCELLED',
      entityType: 'AttendanceSession',
      entityId: sessionId,
    });

    return NextResponse.json({
      success: true,
      message: 'Attendance session successfully cancelled',
    });
  } catch (err: any) {
    console.error('Cancel session error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
