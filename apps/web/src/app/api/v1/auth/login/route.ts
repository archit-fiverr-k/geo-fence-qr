import { NextRequest, NextResponse } from 'next/server';
import { prisma } from '@/lib/prisma';
import jwt from 'jsonwebtoken';
import bcrypt from 'bcryptjs';
import { loginDevSchema } from '@/lib/validations';

const JWT_SECRET = process.env.JWT_SECRET || 'neon-auth-secret-key-university-attendance-2026';

export async function POST(req: NextRequest) {
  try {
    const body = await req.json();
    const parsed = loginDevSchema.safeParse(body);
    if (!parsed.success) {
      return NextResponse.json(
        { success: false, message: 'Invalid credentials format', errors: parsed.error.format() },
        { status: 400 }
      );
    }

    const identifier = (parsed.data.email || parsed.data.identifier)!.trim();
    const password = parsed.data.password || '';

    // Resolve user by email or student ID / faculty ID
    const user = await prisma.user.findFirst({
      where: {
        OR: [
          { email: identifier.toLowerCase() },
          { studentProfile: { studentIdNumber: identifier } },
          { facultyProfile: { facultyIdNumber: identifier } },
        ],
      },
      include: {
        studentProfile: { include: { department: true } },
        facultyProfile: { include: { department: true } },
        university: true,
      },
    });

    if (!user) {
      return NextResponse.json(
        { success: false, message: 'Invalid credentials. User not found.' },
        { status: 401 }
      );
    }

    if (user.status !== 'ACTIVE') {
      return NextResponse.json(
        { success: false, message: 'Account has been deactivated. Please contact administrator.' },
        { status: 403 }
      );
    }

    // Verify password if passwordHash is stored
    if (user.passwordHash && password) {
      const isMatch = await bcrypt.compare(password, user.passwordHash);
      if (!isMatch) {
        return NextResponse.json(
          { success: false, message: 'Incorrect password. Please try again.' },
          { status: 401 }
        );
      }
    }

    // Generate signed session token
    const token = jwt.sign(
      {
        id: user.id,
        email: user.email,
        role: user.role,
      },
      JWT_SECRET,
      { expiresIn: '7d' }
    );

    return NextResponse.json({
      success: true,
      token,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.fullName,
        role: user.role,
        status: user.status,
        studentProfile: user.studentProfile,
        facultyProfile: user.facultyProfile,
        university: user.university,
      },
    });
  } catch (err: any) {
    console.error('Login error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
