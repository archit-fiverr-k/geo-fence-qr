import { Request, Response } from 'express';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { query } from '../config/db';

const JWT_SECRET = process.env.JWT_SECRET || 'super_secret_jwt_university_attendance_key_2026';
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

export const login = async (req: Request, res: Response): Promise<void> => {
  try {
    const { identifier, password } = req.body;

    if (!identifier || !password) {
      res.status(400).json({
        success: false,
        message: 'Please provide email/university ID and password',
      });
      return;
    }

    // Query user by email OR university_id
    const userResult = await query(
      `SELECT id, university_id, email, password_hash, full_name, role, is_active
       FROM users
       WHERE LOWER(email) = LOWER($1) OR LOWER(university_id) = LOWER($1)`,
      [identifier.trim()]
    );

    if (userResult.rows.length === 0) {
      res.status(401).json({
        success: false,
        message: 'Invalid credentials',
      });
      return;
    }

    const user = userResult.rows[0];

    if (!user.is_active) {
      res.status(403).json({
        success: false,
        message: 'Account is deactivated. Please contact administration.',
      });
      return;
    }

    // Verify password hash
    const isMatch = await bcrypt.compare(password, user.password_hash);
    if (!isMatch) {
      res.status(401).json({
        success: false,
        message: 'Invalid credentials',
      });
      return;
    }

    // Generate JWT token with role claim
    const token = jwt.sign(
      {
        id: user.id,
        universityId: user.university_id,
        email: user.email,
        role: user.role,
        fullName: user.full_name,
      },
      JWT_SECRET,
      { expiresIn: (JWT_EXPIRES_IN || '7d') as any }
    );

    // Fetch role-specific details
    let roleDetails: any = {};
    if (user.role === 'STUDENT') {
      const studentRes = await query(
        `SELECT s.id as student_id, s.roll_number, s.year, s.section, d.name as department_name
         FROM students s
         LEFT JOIN departments d ON s.department_id = d.id
         WHERE s.user_id = $1`,
        [user.id]
      );
      if (studentRes.rows.length > 0) {
        const row = studentRes.rows[0];
        roleDetails = {
          ...row,
          year_name: row.year,
          section_name: row.section,
        };
      }
    } else if (user.role === 'PROFESSOR') {
      const profRes = await query(
        `SELECT p.id as professor_id, p.employee_id, d.name as department_name
         FROM professors p
         LEFT JOIN departments d ON p.department_id = d.id
         WHERE p.user_id = $1`,
        [user.id]
      );
      if (profRes.rows.length > 0) roleDetails = profRes.rows[0];
    }

    res.json({
      success: true,
      token,
      user: {
        id: user.id,
        universityId: user.university_id,
        email: user.email,
        fullName: user.full_name,
        role: user.role,
        ...roleDetails,
      },
    });
  } catch (error: any) {
    console.error('Login error:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const getMe = async (req: Request, res: Response): Promise<void> => {
  try {
    if (!req.user) {
      res.status(401).json({ success: false, message: 'Not authenticated' });
      return;
    }

    const userRes = await query(
      `SELECT id, university_id, email, full_name, role, is_active FROM users WHERE id = $1`,
      [req.user.id]
    );

    if (userRes.rows.length === 0) {
      res.status(404).json({ success: false, message: 'User not found' });
      return;
    }

    const user = userRes.rows[0];
    let roleDetails: any = {};

    if (user.role === 'STUDENT') {
      const studentRes = await query(
        `SELECT s.id as student_id, s.roll_number, s.year, s.section, d.name as department_name
         FROM students s
         LEFT JOIN departments d ON s.department_id = d.id
         WHERE s.user_id = $1`,
        [user.id]
      );
      if (studentRes.rows.length > 0) {
        const row = studentRes.rows[0];
        roleDetails = {
          ...row,
          year_name: row.year,
          section_name: row.section,
        };
      }
    } else if (user.role === 'PROFESSOR') {
      const profRes = await query(
        `SELECT p.id as professor_id, p.employee_id, d.name as department_name
         FROM professors p
         LEFT JOIN departments d ON p.department_id = d.id
         WHERE p.user_id = $1`,
        [user.id]
      );
      if (profRes.rows.length > 0) roleDetails = profRes.rows[0];
    }

    res.json({
      success: true,
      user: {
        id: user.id,
        universityId: user.university_id,
        email: user.email,
        fullName: user.full_name,
        role: user.role,
        ...roleDetails,
      },
    });
  } catch (error: any) {
    console.error('getMe error:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};
