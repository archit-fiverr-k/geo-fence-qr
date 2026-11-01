import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';
import { prisma } from '@/lib/prisma';

export async function GET(req: NextRequest) {
  const auth = await authenticateRequest(req);
  if (!auth.authenticated || !auth.user) {
    return NextResponse.json(
      { success: false, message: auth.error || 'Unauthorized' },
      { status: auth.statusCode || 401 }
    );
  }

  const { user } = auth;

  if (user.role === 'STUDENT') {
    const student = await prisma.student.findUnique({
      where: { userId: user.id },
      include: {
        department: true,
        enrollments: {
          include: {
            course: true,
          },
        },
      },
    });

    return NextResponse.json({
      success: true,
      role: 'STUDENT',
      profile: student,
    });
  }

  if (user.role === 'FACULTY' || user.role === 'PRINCIPAL') {
    const faculty = await prisma.faculty.findUnique({
      where: { userId: user.id },
      include: {
        department: true,
        schedulesAssigned: {
          include: {
            course: true,
            classroom: true,
            semester: true,
          },
        },
      },
    });

    return NextResponse.json({
      success: true,
      role: user.role,
      profile: faculty,
    });
  }

  return NextResponse.json({
    success: true,
    role: user.role,
    profile: {
      userId: user.id,
      fullName: user.fullName,
      email: user.email,
      role: user.role,
    },
  });
}
