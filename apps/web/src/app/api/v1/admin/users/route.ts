import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';

export async function GET(req: NextRequest) {
  try {
    const auth = await authenticateRequest(req);
    if (!auth.authenticated || !auth.user) {
      return NextResponse.json({ success: false, message: 'Unauthorized' }, { status: 401 });
    }
    if (!authorizeRoles(auth.user, ['ADMINISTRATOR', 'PRINCIPAL'])) {
      return NextResponse.json({ success: false, message: 'Forbidden' }, { status: 403 });
    }

    const { searchParams } = new URL(req.url);
    const roleFilter = searchParams.get('role');

    const users = await prisma.user.findMany({
      where: roleFilter ? { role: roleFilter as any } : undefined,
      include: {
        studentProfile: { include: { department: true } },
        facultyProfile: { include: { department: true } },
        university: true,
      },
      orderBy: { createdAt: 'desc' },
    });

    return NextResponse.json({
      success: true,
      users: users.map((u) => ({
        id: u.id,
        email: u.email,
        fullName: u.fullName,
        role: u.role,
        status: u.status,
        studentIdNumber: u.studentProfile?.studentIdNumber,
        facultyIdNumber: u.facultyProfile?.facultyIdNumber,
        department: u.studentProfile?.department?.name || u.facultyProfile?.department?.name,
        createdAt: u.createdAt,
      })),
    });
  } catch (err: any) {
    return NextResponse.json({ success: false, message: 'Server error' }, { status: 500 });
  }
}
