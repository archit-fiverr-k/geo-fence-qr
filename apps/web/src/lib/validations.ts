import { z } from 'zod';

export const startSessionSchema = z.object({
  scheduleId: z.string().uuid({ message: 'Valid schedule ID is required' }),
  qrRefreshSeconds: z.number().int().min(10).max(120).default(20),
  notes: z.string().max(500).optional(),
});

export const scanQrSchema = z.object({
  token: z.string().min(10, { message: 'Valid QR token is required' }),
});

export const endSessionSchema = z.object({
  notes: z.string().max(500).optional(),
});

export const attendanceCorrectionSchema = z.object({
  recordId: z.string().uuid({ message: 'Valid attendance record ID is required' }),
  newStatus: z.enum(['PRESENT', 'ABSENT', 'EXCUSED'], {
    errorMap: () => ({ message: 'Status must be PRESENT, ABSENT, or EXCUSED' }),
  }),
  reason: z.string().min(5, { message: 'Detailed justification reason is required for auditing' }),
});

export const loginDevSchema = z.object({
  email: z.string().min(2).optional(),
  identifier: z.string().min(2).optional(),
  password: z.string().min(1).optional(),
}).refine((data) => data.email || data.identifier, {
  message: 'Email or student/faculty ID is required',
});

export const createDepartmentSchema = z.object({
  universityId: z.string().uuid(),
  name: z.string().min(2),
  code: z.string().min(2).max(10),
});

export const createCourseSchema = z.object({
  departmentId: z.string().uuid(),
  courseCode: z.string().min(2).max(20),
  courseName: z.string().min(2).max(100),
  description: z.string().optional(),
  credits: z.number().int().min(1).max(10).default(3),
});

export const createScheduleSchema = z.object({
  courseId: z.string().uuid(),
  facultyId: z.string().uuid(),
  classroomId: z.string().uuid(),
  semesterId: z.string().uuid(),
  title: z.string().min(3),
  dayOfWeek: z.number().int().min(1).max(7),
  startTime: z.string().regex(/^\d{2}:\d{2}$/, { message: 'Format must be HH:MM' }),
  endTime: z.string().regex(/^\d{2}:\d{2}$/, { message: 'Format must be HH:MM' }),
});
