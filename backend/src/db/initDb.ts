import fs from 'fs';
import path from 'path';
import bcrypt from 'bcryptjs';
import { pool } from '../config/db';

async function initDatabase() {
  const client = await pool.connect();
  try {
    console.log('🔄 Initializing database schema on Localhost PostgreSQL (university_attendance)...');

    // 1. Read & execute schema.sql
    const schemaPath = path.join(__dirname, 'schema.sql');
    const schemaSql = fs.readFileSync(schemaPath, 'utf8');
    await client.query(schemaSql);
    console.log('✅ Schema created successfully.');

    // 2. Read & execute seed.sql
    const seedPath = path.join(__dirname, 'seed.sql');
    const seedSql = fs.readFileSync(seedPath, 'utf8');
    await client.query(seedSql);
    console.log('✅ Base courses & departments inserted.');

    // 3. Insert users with bcrypt hashed passwords
    console.log('🔐 Hashing default passwords and creating users...');
    const studentPasswordHash = await bcrypt.hash('student123', 10);
    const profPasswordHash = await bcrypt.hash('prof123', 10);
    const adminPasswordHash = await bcrypt.hash('admin123', 10);

    // Student User (Rahul Kumar)
    const studentUserRes = await client.query(
      `INSERT INTO users (university_id, email, password_hash, full_name, role)
       VALUES ('CS2026001', 'student@university.edu', $1, 'Rahul Kumar', 'STUDENT')
       ON CONFLICT (email) DO UPDATE SET password_hash = $1
       RETURNING id`,
      [studentPasswordHash]
    );
    const studentUserId = studentUserRes.rows[0].id;

    // Student Profile
    const studentProfileRes = await client.query(
      `INSERT INTO students (user_id, roll_number, department_id, year, section)
       VALUES ($1, 'CS001', '11111111-1111-1111-1111-111111111111', '1st Year', 'A')
       ON CONFLICT (roll_number) DO UPDATE SET user_id = $1
       RETURNING id`,
      [studentUserId]
    );
    const studentId = studentProfileRes.rows[0].id;

    // Student 2 User (Priya Singh)
    const student2UserRes = await client.query(
      `INSERT INTO users (university_id, email, password_hash, full_name, role)
       VALUES ('CS2026002', 'priya@university.edu', $1, 'Priya Singh', 'STUDENT')
       ON CONFLICT (email) DO UPDATE SET password_hash = $1
       RETURNING id`,
      [studentPasswordHash]
    );
    const student2UserId = student2UserRes.rows[0].id;

    await client.query(
      `INSERT INTO students (user_id, roll_number, department_id, year, section)
       VALUES ($1, 'CS002', '11111111-1111-1111-1111-111111111111', '1st Year', 'A')
       ON CONFLICT (roll_number) DO UPDATE SET user_id = $1`,
      [student2UserId]
    );

    // Professor User (Prof. Ramesh Sharma)
    const profUserRes = await client.query(
      `INSERT INTO users (university_id, email, password_hash, full_name, role)
       VALUES ('EMP001', 'professor@university.edu', $1, 'Prof. Ramesh Sharma', 'PROFESSOR')
       ON CONFLICT (email) DO UPDATE SET password_hash = $1
       RETURNING id`,
      [profPasswordHash]
    );
    const profUserId = profUserRes.rows[0].id;

    // Professor Profile
    const profProfileRes = await client.query(
      `INSERT INTO professors (user_id, employee_id, department_id)
       VALUES ($1, 'EMP001', '11111111-1111-1111-1111-111111111111')
       ON CONFLICT (employee_id) DO UPDATE SET user_id = $1
       RETURNING id`,
      [profUserId]
    );
    const professorId = profProfileRes.rows[0].id;

    // Admin User
    await client.query(
      `INSERT INTO users (university_id, email, password_hash, full_name, role)
       VALUES ('ADM001', 'admin@university.edu', $1, 'System Administrator', 'ADMIN')
       ON CONFLICT (email) DO UPDATE SET password_hash = $1`,
      [adminPasswordHash]
    );

    // 4. Assign Professor to Courses & Enroll Students
    const courses = [
      '66666666-6666-6666-6666-666666666661',
      '66666666-6666-6666-6666-666666666662',
    ];

    for (const courseId of courses) {
      await client.query(
        `INSERT INTO course_assignments (course_id, professor_id)
         VALUES ($1, $2)
         ON CONFLICT (course_id, professor_id) DO NOTHING`,
        [courseId, professorId]
      );

      // Enroll Student 1
      await client.query(
        `INSERT INTO enrollments (student_id, course_id)
         VALUES ($1, $2)
         ON CONFLICT (student_id, course_id) DO NOTHING`,
        [studentId, courseId]
      );

      // Enroll Student 2
      const s2Res = await client.query(`SELECT id FROM students WHERE roll_number = 'CS002'`);
      if (s2Res.rows.length > 0) {
        await client.query(
          `INSERT INTO enrollments (student_id, course_id)
           VALUES ($1, $2)
           ON CONFLICT (student_id, course_id) DO NOTHING`,
          [s2Res.rows[0].id, courseId]
        );
      }
    }

    // 5. Create Scheduled Lectures for Today
    await client.query(
      `INSERT INTO lectures (course_id, professor_id, class_date, start_time, end_time, classroom, status)
       VALUES 
       ('66666666-6666-6666-6666-666666666661', $1, CURRENT_DATE, '09:00:00', '11:00:00', 'Lab 3 (Ground Floor)', 'SCHEDULED'),
       ('66666666-6666-6666-6666-666666666662', $1, CURRENT_DATE, '11:30:00', '01:00:00', 'Room 204 (2nd Floor)', 'SCHEDULED')
       ON CONFLICT DO NOTHING`,
      [professorId]
    );

    console.log('✅ Default users & today\'s lectures created:');
    console.log('   👤 Student 1:  student@university.edu   / student123 (Rahul Kumar)');
    console.log('   👤 Student 2:  priya@university.edu     / student123 (Priya Singh)');
    console.log('   👨‍🏫 Professor:  professor@university.edu / prof123    (Prof. Ramesh Sharma)');
    console.log('   🛡️  Admin:      admin@university.edu     / admin123');
    console.log('🎉 Localhost database initialization complete!');
  } catch (error) {
    console.error('❌ Error during database initialization:', error);
  } finally {
    client.release();
    await pool.end();
  }
}

initDatabase();

