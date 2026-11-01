import { prisma } from './prisma';

export interface AuditLogParams {
  performedByUserId?: string | null;
  action: string;
  entityType: string;
  entityId: string;
  metadata?: Record<string, any>;
  ipAddress?: string | null;
  userAgent?: string | null;
}

export async function createAuditLog(params: AuditLogParams) {
  try {
    return await prisma.auditLog.create({
      data: {
        performedByUserId: params.performedByUserId,
        action: params.action,
        entityType: params.entityType,
        entityId: params.entityId,
        metadata: params.metadata || {},
        ipAddress: params.ipAddress,
        userAgent: params.userAgent,
      },
    });
  } catch (err) {
    console.error('Failed to create audit log entry:', err);
    // Audit log failure should not crash main transaction if isolated,
    // but in security-critical actions it is recorded.
    return null;
  }
}
