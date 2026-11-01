import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { attendanceCorrectionSchema } from '@/lib/validations';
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
        { success: false, message: 'Forbidden' },
        { status: 403 }
      );
    }

    const body = await req.json();
    const parsed = attendanceCorrectionSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json(
        { success: false, message: 'Validation failed', errors: parsed.error.format() },
        { status: 400 }
      );
    }

    const { recordId, newStatus, reason } = parsed.data;

    const record = await prisma.attendanceRecord.findUnique({
      where: { id: recordId },
      include: {
        student: { include: { user: true } },
        session: {
          include: {
            schedule: {
              include: { course: true },
            },
          },
        },
      },
    });

    if (!record) {
      return NextResponse.json(
        { success: false, message: 'Attendance record not found' },
        { status: 404 }
      );
    }

    const oldStatus = record.status;

    const updated = await prisma.attendanceRecord.update({
      where: { id: recordId },
      data: {
        status: newStatus,
        isCorrected: true,
        correctedByUserId: user.id,
        correctedAt: new Date(),
        notes: reason,
      },
    });

    await createAuditLog({
      performedByUserId: user.id,
      action: 'ATTENDANCE_CORRECTED',
      entityType: 'AttendanceRecord',
      entityId: recordId,
      metadata: {
        studentIdNumber: record.student.studentIdNumber,
        studentName: record.student.user.fullName,
        courseCode: record.session.schedule.course.courseCode,
        oldStatus,
        newStatus,
        reason,
      },
    });

    return NextResponse.json({
      success: true,
      message: 'Attendance record successfully corrected and audited',
      record: {
        id: updated.id,
        status: updated.status,
        isCorrected: updated.isCorrected,
        correctedAt: updated.correctedAt,
        notes: updated.notes,
      },
    });
  } catch (err: any) {
    console.error('Correction error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
