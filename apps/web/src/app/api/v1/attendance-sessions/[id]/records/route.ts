import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';
import { prisma } from '@/lib/prisma';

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
    const records = await prisma.attendanceRecord.findMany({
      where: { sessionId },
      include: {
        student: {
          include: {
            user: true,
            department: true,
          },
        },
      },
      orderBy: { markedAt: 'asc' },
    });

    return NextResponse.json({
      success: true,
      records: records.map((r) => ({
        id: r.id,
        studentId: r.studentId,
        studentName: r.student.user.fullName,
        studentEmail: r.student.user.email,
        studentIdNumber: r.student.studentIdNumber,
        department: r.student.department.name,
        markedAt: r.markedAt,
        status: r.status,
        isCorrected: r.isCorrected,
        notes: r.notes,
      })),
    });
  } catch (err: any) {
    console.error('Get records error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
