import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { pool, query } from '../config/db';
import { YEARS } from '../services/eligibility';
import { AppError, parse } from '../utils/http';
import { passwordSchema } from '../utils/passwords';
import { emailSchema, fullNameSchema, idNumberSchema, sectionSchema, signInNameTaken, yearSchema } from '../utils/people';

const HAS_HOD = `EXISTS (
  SELECT 1 FROM professors p JOIN users u ON u.id = p.user_id
   WHERE p.department_id = d.id AND p.is_hod AND u.status = 'ACTIVE' AND COALESCE(u.is_active, true))`;

const registerSchema = z.object({
  fullName: fullNameSchema,
  rollNumber: idNumberSchema,
  email: emailSchema,
  departmentId: z.string().trim().min(1).max(64),
  year: yearSchema,
  section: sectionSchema,
  password: passwordSchema,
});

const taken = () =>
  new AppError(409, 'ALREADY_REGISTERED', 'This email or roll number is already registered. Try signing in instead.');

/** Departments people can register for: only those with a head who can approve them. */
export const getRegistrationOptions = async (_req: Request, res: Response): Promise<void> => {
  const r = await query(`SELECT d.id, d.name FROM departments d WHERE ${HAS_HOD} ORDER BY d.name`);
  res.json({ success: true, departments: r.rows, years: YEARS });
};

export const register = async (req: Request, res: Response): Promise<void> => {
  const body = parse(registerSchema, req.body);

  const dept = await query(`SELECT 1 FROM departments d WHERE d.id = $1 AND ${HAS_HOD}`, [body.departmentId]);
  if (dept.rows.length === 0) {
    throw new AppError(400, 'DEPARTMENT_CLOSED', 'This department is not accepting registrations yet.');
  }
  if (await signInNameTaken(pool, [body.email, body.rollNumber])) throw taken();

  const created = await query(
    `INSERT INTO student_registrations (full_name, email, roll_number, department_id, year, section, password_hash)
     VALUES ($1, $2, $3, $4, $5, $6, $7)
     ON CONFLICT DO NOTHING
     RETURNING id`,
    [body.fullName, body.email, body.rollNumber, body.departmentId, body.year, body.section, await bcrypt.hash(body.password, 10)],
  );
  if (created.rows.length === 0) throw taken();
  res.status(201).json({ success: true, message: 'Registration sent' });
};
