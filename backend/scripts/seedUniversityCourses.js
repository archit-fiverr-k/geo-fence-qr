const { Client } = require('pg');
require('dotenv').config();

async function seed() {
  const connectionString = process.env.DIRECT_URL || process.env.DATABASE_URL;
  console.log('Connecting to Neon PostgreSQL...');
  const client = new Client({
    connectionString,
    ssl: { rejectUnauthorized: false },
  });

  await client.connect();
  console.log('Connected to Neon successfully!');

  try {
    await client.query('BEGIN');

    // 1. Get or create CSE department
    let deptRes = await client.query("SELECT id FROM departments WHERE code = 'CSE' LIMIT 1");
    let deptId;
    if (deptRes.rows.length === 0) {
      const newDept = await client.query(
        "INSERT INTO departments (id, name, code, university_id, created_at, updated_at) VALUES (gen_random_uuid(), 'Computer Science & Engineering', 'CSE', gen_random_uuid(), NOW(), NOW()) RETURNING id"
      );
      deptId = newDept.rows[0].id;
    } else {
      deptId = deptRes.rows[0].id;
    }
    console.log(`Department CSE ID: ${deptId}`);

    // 2. Fetch all professors and students
    const profsRes = await client.query('SELECT id, user_id FROM professors');
    const studentsRes = await client.query('SELECT id, user_id FROM students');
    console.log(`Found ${profsRes.rows.length} professor(s) and ${studentsRes.rows.length} student(s)`);

    // 3. Define standard university courses
    const coursesToSeed = [
      {
        id: '66666666-6666-6666-6666-666666666661',
        course_code: 'CS301',
        course_name: 'Data Structures & Algorithms',
        description: 'Advanced data structures, trees, graphs, sorting, searching, and algorithmic complexity.',
        credits: 4,
        year: '2nd Year',
        semester: 'Semester 3',
      },
      {
        id: '66666666-6666-6666-6666-666666666662',
        course_code: 'CS302',
        course_name: 'Database Management Systems',
        description: 'Relational databases, SQL, normalization, indexing, transaction processing, and concurrency control.',
        credits: 4,
        year: '2nd Year',
        semester: 'Semester 4',
      },
      {
        id: '66666666-6666-6666-6666-666666666663',
        course_code: 'CS303',
        course_name: 'Operating Systems & Architecture',
        description: 'Processes, concurrency, virtual memory, file systems, scheduling algorithms, and kernel internals.',
        credits: 4,
        year: '3rd Year',
        semester: 'Semester 5',
      },
      {
        id: '66666666-6666-6666-6666-666666666664',
        course_code: 'MA201',
        course_name: 'Discrete Mathematics & Graph Theory',
        description: 'Propositional logic, set theory, combinatorics, relations, graph algorithms, and formal proofs.',
        credits: 3,
        year: '2nd Year',
        semester: 'Semester 3',
      },
      {
        id: '66666666-6666-6666-6666-666666666665',
        course_code: 'CS305',
        course_name: 'Computer Networks & Protocols',
        description: 'OSI/TCP-IP models, packet routing, socket programming, transport layer security, and DNS.',
        credits: 4,
        year: '3rd Year',
        semester: 'Semester 5',
      },
      {
        id: '66666666-6666-6666-6666-666666666666',
        course_code: 'CS401',
        course_name: 'Artificial Intelligence & Machine Learning',
        description: 'Supervised & unsupervised learning, neural networks, deep learning, gradient descent, and NLP.',
        credits: 4,
        year: '4th Year',
        semester: 'Semester 7',
      },
      {
        id: '66666666-6666-6666-6666-666666666667',
        course_code: 'CS402',
        course_name: 'Cloud Computing & DevOps Architecture',
        description: 'Cloud infrastructure (AWS/GCP), containers, Kubernetes, CI/CD pipelines, and microservices.',
        credits: 3,
        year: '4th Year',
        semester: 'Semester 7',
      },
      {
        id: '66666666-6666-6666-6666-666666666668',
        course_code: 'CS405',
        course_name: 'Cybersecurity & Cryptographic Systems',
        description: 'Symmetric/asymmetric encryption, PKI, penetration testing, threat modeling, and network defense.',
        credits: 4,
        year: '4th Year',
        semester: 'Semester 8',
      },
    ];

    for (const c of coursesToSeed) {
      // Upsert course
      const existing = await client.query('SELECT id FROM courses WHERE id = $1 OR course_code = $2', [c.id, c.course_code]);
      let courseId = c.id;

      if (existing.rows.length === 0) {
        await client.query(
          `INSERT INTO courses (id, department_id, course_code, course_name, description, credits, created_at, updated_at, year, semester)
           VALUES ($1, $2, $3, $4, $5, $6, NOW(), NOW(), $7, $8)`,
          [c.id, deptId, c.course_code, c.course_name, c.description, c.credits, c.year, c.semester]
        );
        console.log(`✅ Created course: ${c.course_code} - ${c.course_name}`);
      } else {
        courseId = existing.rows[0].id;
        await client.query(
          `UPDATE courses
           SET course_name = $1, description = $2, credits = $3, year = $4, semester = $5, updated_at = NOW()
           WHERE id = $6`,
          [c.course_name, c.description, c.credits, c.year, c.semester, courseId]
        );
        console.log(`ℹ️ Updated course: ${c.course_code} - ${c.course_name} (${courseId})`);
      }

      // Assign to all professors
      for (const prof of profsRes.rows) {
        await client.query(
          `INSERT INTO course_assignments (id, course_id, professor_id, created_at)
           VALUES (gen_random_uuid(), $1, $2, NOW())
           ON CONFLICT DO NOTHING`,
          [courseId, prof.id]
        );
      }

      // Enroll all students
      for (const student of studentsRes.rows) {
        await client.query(
          `INSERT INTO enrollments (id, student_id, course_id, created_at)
           VALUES (gen_random_uuid(), $1, $2, NOW())
           ON CONFLICT DO NOTHING`,
          [student.id, courseId]
        );
      }
    }

    // 4. Create sample lectures for today so the professor has live classes to test immediately
    if (profsRes.rows.length > 0) {
      const primaryProfId = profsRes.rows[0].id;

      // Clean up past scheduled placeholder lectures if needed or insert fresh ones for today
      const todayClasses = [
        {
          course_id: '66666666-6666-6666-6666-666666666661', // CS301
          start_time: '09:00:00',
          end_time: '10:30:00',
          classroom: 'CSE Hall 301',
        },
        {
          course_id: '66666666-6666-6666-6666-666666666662', // CS302
          start_time: '11:00:00',
          end_time: '12:30:00',
          classroom: 'Lab 205 (Database Lab)',
        },
        {
          course_id: '66666666-6666-6666-6666-666666666664', // MA201
          start_time: '13:00:00',
          end_time: '14:30:00',
          classroom: 'Hall 102',
        },
        {
          course_id: '66666666-6666-6666-6666-666666666665', // CS305
          start_time: '15:00:00',
          end_time: '16:30:00',
          classroom: 'Networking Lab 3',
        },
      ];

      for (const tc of todayClasses) {
        // Check if lecture exists for today
        const existingLec = await client.query(
          'SELECT id FROM lectures WHERE course_id = $1 AND professor_id = $2 AND class_date = CURRENT_DATE',
          [tc.course_id, primaryProfId]
        );
        if (existingLec.rows.length === 0) {
          await client.query(
            `INSERT INTO lectures (id, course_id, professor_id, class_date, start_time, end_time, classroom, status, created_at, updated_at)
             VALUES (gen_random_uuid(), $1, $2, CURRENT_DATE, $3, $4, $5, 'SCHEDULED', NOW(), NOW())`,
            [tc.course_id, primaryProfId, tc.start_time, tc.end_time, tc.classroom]
          );
          console.log(`📅 Scheduled today lecture: ${tc.course_id} at ${tc.start_time}`);
        }
      }

      // Also schedule 2 test lectures for tomorrow
      const tomorrowClasses = [
        {
          course_id: '66666666-6666-6666-6666-666666666663', // CS303
          start_time: '10:00:00',
          end_time: '11:30:00',
          classroom: 'CSE Room 401',
        },
        {
          course_id: '66666666-6666-6666-6666-666666666667', // CS402
          start_time: '14:00:00',
          end_time: '15:30:00',
          classroom: 'Cloud Computing Lab B',
        },
      ];

      for (const tmc of tomorrowClasses) {
        const existingTmLec = await client.query(
          "SELECT id FROM lectures WHERE course_id = $1 AND professor_id = $2 AND class_date = CURRENT_DATE + INTERVAL '1 day'",
          [tmc.course_id, primaryProfId]
        );
        if (existingTmLec.rows.length === 0) {
          await client.query(
            `INSERT INTO lectures (id, course_id, professor_id, class_date, start_time, end_time, classroom, status, created_at, updated_at)
             VALUES (gen_random_uuid(), $1, $2, CURRENT_DATE + INTERVAL '1 day', $3, $4, $5, 'SCHEDULED', NOW(), NOW())`,
            [tmc.course_id, primaryProfId, tmc.start_time, tmc.end_time, tmc.classroom]
          );
          console.log(`📅 Scheduled tomorrow lecture: ${tmc.course_id} at ${tmc.start_time}`);
        }
      }
    }

    await client.query('COMMIT');
    console.log('🎉 Successfully seeded university courses, assignments, enrollments, and test classes!');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('❌ Error during seeding:', err);
    throw err;
  } finally {
    await client.end();
  }
}

seed().catch((err) => {
  console.error(err);
  process.exit(1);
});
