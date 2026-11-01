import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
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
    if (!authorizeRoles(user, ['ADMINISTRATOR', 'PRINCIPAL', 'FACULTY'])) {
      return NextResponse.json(
        { success: false, message: 'Forbidden' },
        { status: 403 }
      );
    }

    const { searchParams } = new URL(req.url);
    const departmentId = searchParams.get('departmentId');
    const courseId = searchParams.get('courseId');
    const startDate = searchParams.get('startDate');
    const endDate = searchParams.get('endDate');
    const format = searchParams.get('format') || 'json';

    const whereClause: any = {};

    if (departmentId) {
      whereClause.student = { departmentId };
    }

    if (courseId) {
      whereClause.session = {
        schedule: { courseId },
      };
    }

    if (startDate || endDate) {
      whereClause.markedAt = {};
      if (startDate) whereClause.markedAt.gte = new Date(startDate);
      if (endDate) whereClause.markedAt.lte = new Date(endDate);
    }

    const records = await prisma.attendanceRecord.findMany({
      where: whereClause,
      include: {
        student: {
          include: {
            user: true,
            department: true,
          },
        },
        session: {
          include: {
            schedule: {
              include: {
                course: true,
                faculty: { include: { user: true } },
                classroom: true,
              },
            },
          },
        },
      },
      orderBy: { markedAt: 'desc' },
    });

    if (format === 'csv') {
      const csvRows: string[] = [];
      // Header
      csvRows.push([
        'Record ID',
        'Student ID Number',
        'Student Name',
        'Department',
        'Course Code',
        'Course Name',
        'Instructor',
        'Marked At',
        'Status',
        'Is Corrected',
      ].map((h) => `"${h}"`).join(','));

      for (const r of records) {
        csvRows.push([
          r.id,
          r.student.studentIdNumber,
          r.student.user.fullName,
          r.student.department.name,
          r.session.schedule.course.courseCode,
          r.session.schedule.course.courseName,
          r.session.schedule.faculty.user.fullName,
          r.markedAt.toISOString(),
          r.status,
          r.isCorrected ? 'YES' : 'NO',
        ].map((cell) => `"${String(cell || '').replace(/"/g, '""')}"`).join(','));
      }

      return new NextResponse(csvRows.join('\n'), {
        headers: {
          'Content-Type': 'text/csv',
          'Content-Disposition': `attachment; filename="attendance-report-${new Date().toISOString().slice(0, 10)}.csv"`,
        },
      });
    }

    return NextResponse.json({
      success: true,
      totalCount: records.length,
      records: records.map((r) => ({
        id: r.id,
        studentIdNumber: r.student.studentIdNumber,
        studentName: r.student.user.fullName,
        department: r.student.department.name,
        courseCode: r.session.schedule.course.courseCode,
        courseName: r.session.schedule.course.courseName,
        facultyName: r.session.schedule.faculty.user.fullName,
        markedAt: r.markedAt,
        status: r.status,
        isCorrected: r.isCorrected,
        notes: r.notes,
      })),
    });
  } catch (err: any) {
    console.error('Report error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
