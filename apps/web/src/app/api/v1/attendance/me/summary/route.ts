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
      include: {
        enrollments: {
          where: { status: 'ACTIVE' },
          include: {
            course: {
              include: {
                schedules: {
                  include: {
                    attendanceSessions: {
                      where: {
                        status: { in: ['ACTIVE', 'ENDED'] }, // Never count CANCELLED sessions
                      },
                      include: {
                        attendanceRecords: {
                          where: { studentId: user.studentProfile?.id },
                        },
                      },
                    },
                  },
                },
              },
            },
          },
        },
      },
    });

    if (!student) {
      return NextResponse.json(
        { success: false, message: 'Student profile not found' },
        { status: 404 }
      );
    }

    let grandTotalSessions = 0;
    let grandAttendedSessions = 0;

    const courseSummaries = student.enrollments.map((enr) => {
      const course = enr.course;
      const allSessions = course.schedules.flatMap((s) => s.attendanceSessions);
      const totalHeldSessions = allSessions.length;

      // Find sessions where this student was present or excused
      const attendedSessions = allSessions.filter((sess) =>
        sess.attendanceRecords.some(
          (r) => r.studentId === student.id && (r.status === 'PRESENT' || r.status === 'EXCUSED')
        )
      ).length;

      grandTotalSessions += totalHeldSessions;
      grandAttendedSessions += attendedSessions;

      const percentage =
        totalHeldSessions > 0
          ? Math.round((attendedSessions / totalHeldSessions) * 1000) / 10
          : 100.0;

      return {
        courseId: course.id,
        courseCode: course.courseCode,
        courseName: course.courseName,
        credits: course.credits,
        totalHeldSessions,
        attendedSessions,
        percentage,
        isLowAttendance: percentage < 75.0,
      };
    });

    const overallPercentage =
      grandTotalSessions > 0
        ? Math.round((grandAttendedSessions / grandTotalSessions) * 1000) / 10
        : 100.0;

    return NextResponse.json({
      success: true,
      summary: {
        overallPercentage,
        totalHeldSessions: grandTotalSessions,
        attendedSessions: grandAttendedSessions,
        courseSummaries,
      },
    });
  } catch (err: any) {
    console.error('Student summary error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
