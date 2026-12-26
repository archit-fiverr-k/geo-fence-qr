import { PoolClient } from 'pg';
import { z } from 'zod';
import { YEARS } from '../services/eligibility';

export const fullNameSchema = z.string().trim().min(2, 'enter the full name').max(100);
export const emailSchema = z.string().trim().toLowerCase().email('enter a valid email').max(254);
export const idNumberSchema = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^[A-Z0-9][A-Z0-9/_-]{1,29}$/, 'use letters, numbers, - and / only');
export const yearSchema = z.enum(YEARS);
export const sectionSchema = z.string().trim().toUpperCase().regex(/^[A-Z0-9]{1,5}$/, 'expected a section like A or B');

type Queryable = Pick<PoolClient, 'query'>;

/** Emails, roll numbers and employee IDs all work as a sign-in name, so none may repeat across the others. */
export async function signInNameTaken(db: Queryable, names: string[], exceptUserId: string | null = null): Promise<boolean> {
  const r = await db.query(
    `SELECT 1 WHERE EXISTS (SELECT 1 FROM users WHERE LOWER(email) = ANY($1) AND id IS DISTINCT FROM $2)
        OR EXISTS (SELECT 1 FROM students
                    WHERE (LOWER(student_id_number) = ANY($1) OR LOWER(roll_number) = ANY($1)) AND user_id IS DISTINCT FROM $2)
        OR EXISTS (SELECT 1 FROM professors WHERE LOWER(employee_id) = ANY($1) AND user_id IS DISTINCT FROM $2)`,
    [names.map((n) => n.toLowerCase()), exceptUserId],
  );
  return r.rows.length > 0;
}
