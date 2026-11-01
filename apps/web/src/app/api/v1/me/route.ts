import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest } from '@/lib/auth';

export async function GET(req: NextRequest) {
  const auth = await authenticateRequest(req);
  if (!auth.authenticated || !auth.user) {
    return NextResponse.json(
      { success: false, message: auth.error || 'Unauthorized' },
      { status: auth.statusCode || 401 }
    );
  }

  const { user } = auth;
  return NextResponse.json({
    success: true,
    user: {
      id: user.id,
      email: user.email,
      fullName: user.fullName,
      role: user.role,
      status: user.status,
      avatarUrl: user.avatarUrl,
      university: user.university,
      createdAt: user.createdAt,
    },
  });
}
