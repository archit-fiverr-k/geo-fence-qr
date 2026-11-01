import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { createScheduleSchema } from '@/lib/validations';

export async function GET(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json({ success: false, message: 'Unauthorized' }, { status: 401 });
    }

    const schedules = await prisma.classSchedule.findMany({
      include: {
        course: true,
        faculty: { include: { user: true } },
        classroom: true,
        semester: true,
      },
      orderBy: [{ dayOfWeek: 'asc' }, { startTime: 'asc' }],
    });

    return NextResponse.json({
      success: true,
      schedules: schedules.map((s) => ({
        id: s.id,
        title: s.title,
        courseId: s.courseId,
        courseCode: s.course.courseCode,
        courseName: s.course.courseName,
        facultyId: s.facultyId,
        facultyName: s.faculty.user.fullName,
        classroom: `${s.classroom.building} ${s.classroom.roomNumber}`,
        semester: s.semester.name,
        dayOfWeek: s.dayOfWeek,
        startTime: s.startTime,
        endTime: s.endTime,
      })),
    });
  } catch (err: any) {
    return NextResponse.json({ success: false, message: 'Server error' }, { status: 500 });
  }
}

export async function POST(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json({ success: false, message: 'Unauthorized' }, { status: 401 });
    }
    if (!authorizeRoles(auth.user, ['ADMINISTRATOR', 'PRINCIPAL'])) {
      return NextResponse.json({ success: false, message: 'Forbidden' }, { status: 403 });
    }

    const body = await req.json();
    const parsed = createScheduleSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json({ success: false, errors: parsed.error.format() }, { status: 400 });
    }

    const schedule = await prisma.classSchedule.create({
      data: parsed.data,
      include: {
        course: true,
        faculty: { include: { user: true } },
        classroom: true,
      },
    });

    return NextResponse.json({ success: true, schedule }, { status: 201 });
  } catch (err: any) {
    return NextResponse.json({ success: false, message: 'Server error', error: err.message }, { status: 500 });
  }
}
