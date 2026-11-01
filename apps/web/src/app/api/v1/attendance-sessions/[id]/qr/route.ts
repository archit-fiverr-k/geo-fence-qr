import { NextRequest, NextResponse } from 'next/server';
import { authenticateRequest, authorizeRoles } from '@/lib/auth';
import { prisma } from '@/lib/prisma';
import { generateSecureToken } from '@/lib/qr';

export async function POST(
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

    const { user } = auth;
    if (!authorizeRoles(user, ['ADMINISTRATOR', 'PRINCIPAL', 'FACULTY'])) {
      return NextResponse.json(
        { success: false, message: 'Forbidden' },
        { status: 403 }
      );
    }

    const sessionId = params.id;
    const session = await prisma.attendanceSession.findUnique({
      where: { id: sessionId },
    });

    if (!session) {
      return NextResponse.json(
        { success: false, message: 'Session not found' },
        { status: 404 }
      );
    }

    if (session.status !== 'ACTIVE') {
      return NextResponse.json(
        { success: false, message: 'Session is not active', code: 'SESSION_CLOSED' },
        { status: 400 }
      );
    }

    // Expire existing active tokens
    await prisma.qrToken.updateMany({
      where: { sessionId, status: 'ACTIVE' },
      data: { status: 'EXPIRED' },
    });

    const lastToken = await prisma.qrToken.findFirst({
      where: { sessionId },
      orderBy: { generation: 'desc' },
    });

    const { token, tokenHash } = generateSecureToken();
    const expiresAt = new Date(Date.now() + session.qrRefreshSeconds * 1000);
    const nextGen = (lastToken?.generation || 0) + 1;

    const newQr = await prisma.qrToken.create({
      data: {
        sessionId,
        token,
        tokenHash,
        generation: nextGen,
        expiresAt,
        status: 'ACTIVE',
      },
    });

    await prisma.attendanceSession.update({
      where: { id: sessionId },
      data: { currentTokenId: newQr.id },
    });

    return NextResponse.json({
      success: true,
      currentQr: {
        id: newQr.id,
        token: newQr.token,
        generation: newQr.generation,
        expiresAt: newQr.expiresAt,
        expiresInSeconds: session.qrRefreshSeconds,
      },
    });
  } catch (err: any) {
    console.error('Refresh QR error:', err);
    return NextResponse.json(
      { success: false, message: 'Internal server error' },
      { status: 500 }
    );
  }
}
