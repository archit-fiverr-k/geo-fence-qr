import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';
import { prisma } from '@/lib/prisma';

export async function GET(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json(
        { success: false, message: auth.error || 'Unauthorized' },
        { status: auth.statusCode || 401 }
      );
    }

    const { user } = auth;
    if (user.role !== 'STUDENT') {
      return NextResponse.json(
        { success: false, message: 'Forbidden: Student profile required' },
        { status: 403 }
      );
    }

    const student = await prisma.student.findUnique({
      where: { userId: user.id },
    });

    if (!student) {
      return NextResponse.json(
        { success: false, message: 'Student profile not found' },
        { status: 404 }
      );
    }

    const records = await prisma.attendanceRecord.findMany({
      where: { studentId: student.id },
      include: {
        session: {
          include: {
            schedule: {
              include: {
                course: true,
                classroom: true,
                faculty: { include: { user: true } },
              },
            },
          },
        },
      },
      orderBy: { markedAt: 'desc' },
    });

    return NextResponse.json({
      success: true,
      records: records.map((r) => ({
        id: r.id,
        sessionId: r.sessionId,
        courseId: r.session.schedule.course.id,
        courseCode: r.session.schedule.course.courseCode,
        courseName: r.session.schedule.course.courseName,
        facultyName: r.session.schedule.faculty.user.fullName,
        classroom: `${r.session.schedule.classroom.building} ${r.session.schedule.classroom.roomNumber}`,
        markedAt: r.markedAt,
        status: r.status,
        isCorrected: r.isCorrected,
        notes: r.notes,
      })),
    });
  } catch (err: any) {
    console.error('Student attendance history error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
