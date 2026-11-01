import { PrismaClient, Role, UserStatus } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import * as fs from 'fs';
import * as path from 'path';

// Self-contained .env parser to eliminate any dependency on external dotenv package
function loadEnvFiles() {
  const possiblePaths = [
    path.resolve(process.cwd(), '.env'),
    path.resolve(process.cwd(), 'apps/web/.env'),
    path.resolve(process.cwd(), 'prisma/.env'),
    path.resolve(__dirname, '../.env'),
    path.resolve(__dirname, '../apps/web/.env'),
    path.resolve(__dirname, './.env'),
  ];

  for (const envPath of possiblePaths) {
    if (fs.existsSync(envPath)) {
      try {
        const content = fs.readFileSync(envPath, 'utf8');
        const lines = content.split('\n');
        for (const line of lines) {
          const trimmed = line.trim();
          if (!trimmed || trimmed.startsWith('#')) continue;
          const eqIdx = trimmed.indexOf('=');
          if (eqIdx > 0) {
            const key = trimmed.substring(0, eqIdx).trim();
            let val = trimmed.substring(eqIdx + 1).trim();
            if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
              val = val.substring(1, val.length - 1);
            }
            if (!process.env[key]) {
              process.env[key] = val;
            }
          }
        }
        console.log(`Loaded environment from: ${envPath}`);
      } catch (_) {}
    }
  }
}

loadEnvFiles();

const prisma = new PrismaClient();

async function main() {
  console.log('--- Seeding University Attendance Database (Neon / PostgreSQL) ---');

  const defaultPasswordHash = bcrypt.hashSync('password123', 10);

  // 1. University
  const university = await prisma.university.upsert({
    where: { code: 'ASU' },
    update: {},
    create: {
      name: 'Apex State University',
      code: 'ASU',
      domain: 'university.edu',
      address: '100 University Boulevard, Tech District',
    },
  });
  console.log(`✓ University: ${university.name}`);

  // 2. Departments
  const cseDept = await prisma.department.upsert({
    where: {
      universityId_code: {
        universityId: university.id,
        code: 'CSE',
      },
    },
    update: {},
    create: {
      universityId: university.id,
      name: 'Computer Science & Engineering',
      code: 'CSE',
    },
  });

  const itDept = await prisma.department.upsert({
    where: {
      universityId_code: {
        universityId: university.id,
        code: 'IT',
      },
    },
    update: {},
    create: {
      universityId: university.id,
      name: 'Information Technology',
      code: 'IT',
    },
  });
  console.log(`✓ Departments: CSE, IT`);

  // 3. Academic Year & Semester
  let academicYear = await prisma.academicYear.findFirst({
    where: { universityId: university.id, name: '2026-2027' },
  });
  if (!academicYear) {
    academicYear = await prisma.academicYear.create({
      data: {
        universityId: university.id,
        name: '2026-2027',
        startDate: new Date('2026-08-01'),
        endDate: new Date('2027-05-31'),
        isCurrent: true,
      },
    });
  }

  let semester = await prisma.semester.findFirst({
    where: { academicYearId: academicYear.id, name: 'Fall 2026' },
  });
  if (!semester) {
    semester = await prisma.semester.create({
      data: {
        academicYearId: academicYear.id,
        name: 'Fall 2026',
        termNumber: 1,
        startDate: new Date('2026-08-01'),
        endDate: new Date('2026-12-20'),
        isActive: true,
      },
    });
  }
  console.log(`✓ Academic Year: 2026-2027, Semester: Fall 2026`);

  // 4. Classrooms
  let room301 = await prisma.classroom.findFirst({
    where: { departmentId: cseDept.id, roomNumber: '301' },
  });
  if (!room301) {
    room301 = await prisma.classroom.create({
      data: {
        departmentId: cseDept.id,
        roomNumber: '301',
        building: 'Turing Hall',
        capacity: 60,
      },
    });
  }

  let room402 = await prisma.classroom.findFirst({
    where: { departmentId: cseDept.id, roomNumber: '402' },
  });
  if (!room402) {
    room402 = await prisma.classroom.create({
      data: {
        departmentId: cseDept.id,
        roomNumber: '402',
        building: 'Lovelace Complex',
        capacity: 75,
      },
    });
  }

  // 5. Users and Profiles (Neon / PostgreSQL Auth)
  // 5.1 Admin
  const adminUser = await prisma.user.upsert({
    where: { email: 'admin@university.edu' },
    update: { passwordHash: defaultPasswordHash },
    create: {
      universityId: university.id,
      email: 'admin@university.edu',
      passwordHash: defaultPasswordHash,
      fullName: 'Charles Babbage (Admin)',
      role: Role.ADMINISTRATOR,
      status: UserStatus.ACTIVE,
    },
  });

  // 5.2 Principal
  const principalUser = await prisma.user.upsert({
    where: { email: 'principal@university.edu' },
    update: { passwordHash: defaultPasswordHash },
    create: {
      universityId: university.id,
      email: 'principal@university.edu',
      passwordHash: defaultPasswordHash,
      fullName: 'Dr. Katherine Johnson (Principal)',
      role: Role.PRINCIPAL,
      status: UserStatus.ACTIVE,
    },
  });

  // 5.3 Faculty: Mr. Sen (Requested)
  const mrSenUser = await prisma.user.upsert({
    where: { email: 'mr.sen@university.edu' },
    update: {
      fullName: 'Mr. Sen',
      passwordHash: defaultPasswordHash,
      role: Role.FACULTY,
      status: UserStatus.ACTIVE,
    },
    create: {
      universityId: university.id,
      email: 'mr.sen@university.edu',
      passwordHash: defaultPasswordHash,
      fullName: 'Mr. Sen',
      role: Role.FACULTY,
      status: UserStatus.ACTIVE,
    },
  });

  const mrSenFacultyProfile = await prisma.faculty.upsert({
    where: { userId: mrSenUser.id },
    update: {
      designation: 'Professor of Computer Science & Engineering',
    },
    create: {
      userId: mrSenUser.id,
      departmentId: cseDept.id,
      facultyIdNumber: 'FAC-2026-002',
      designation: 'Professor of Computer Science & Engineering',
    },
  });

  console.log(`✓ Faculty created: Mr. Sen (${mrSenUser.email} / FAC-2026-002)`);

  // 5.4 Students: Tiyasha Dewan (Requested) & Sobuj Dewan (Requested)
  const tiyashaUser = await prisma.user.upsert({
    where: { email: 'tiyasha.dewan@university.edu' },
    update: {
      fullName: 'Tiyasha Dewan',
      passwordHash: defaultPasswordHash,
      role: Role.STUDENT,
      status: UserStatus.ACTIVE,
    },
    create: {
      universityId: university.id,
      email: 'tiyasha.dewan@university.edu',
      passwordHash: defaultPasswordHash,
      fullName: 'Tiyasha Dewan',
      role: Role.STUDENT,
      status: UserStatus.ACTIVE,
    },
  });

  const tiyashaStudent = await prisma.student.upsert({
    where: { userId: tiyashaUser.id },
    update: {
      studentIdNumber: 'STU-2026-003',
    },
    create: {
      userId: tiyashaUser.id,
      departmentId: cseDept.id,
      studentIdNumber: 'STU-2026-003',
      currentSemester: 3,
      batchYear: '2026',
    },
  });

  const sobujUser = await prisma.user.upsert({
    where: { email: 'sobuj.dewan@university.edu' },
    update: {
      fullName: 'Sobuj Dewan',
      passwordHash: defaultPasswordHash,
      role: Role.STUDENT,
      status: UserStatus.ACTIVE,
    },
    create: {
      universityId: university.id,
      email: 'sobuj.dewan@university.edu',
      passwordHash: defaultPasswordHash,
      fullName: 'Sobuj Dewan',
      role: Role.STUDENT,
      status: UserStatus.ACTIVE,
    },
  });

  const sobujStudent = await prisma.student.upsert({
    where: { userId: sobujUser.id },
    update: {
      studentIdNumber: 'STU-2026-004',
    },
    create: {
      userId: sobujUser.id,
      departmentId: cseDept.id,
      studentIdNumber: 'STU-2026-004',
      currentSemester: 3,
      batchYear: '2026',
    },
  });

  console.log(`✓ Students created: Tiyasha Dewan (${tiyashaUser.email} / STU-2026-003), Sobuj Dewan (${sobujUser.email} / STU-2026-004)`);

  // 6. Courses
  const dsCourse = await prisma.course.upsert({
    where: {
      departmentId_courseCode: {
        departmentId: cseDept.id,
        courseCode: 'CS201',
      },
    },
    update: {},
    create: {
      departmentId: cseDept.id,
      courseCode: 'CS201',
      courseName: 'Data Structures & Algorithms',
      description: 'Foundational algorithmic concepts, trees, graphs, and complexity.',
      credits: 4,
    },
  });

  const secCourse = await prisma.course.upsert({
    where: {
      departmentId_courseCode: {
        departmentId: cseDept.id,
        courseCode: 'CS304',
      },
    },
    update: {},
    create: {
      departmentId: cseDept.id,
      courseCode: 'CS304',
      courseName: 'Distributed Systems & Security',
      description: 'Fault tolerance, consensus, applied cryptography, and systems security.',
      credits: 3,
    },
  });

  // 7. Enroll Students in Courses
  const enrollmentsToMake = [
    { courseId: dsCourse.id, studentId: tiyashaStudent.id },
    { courseId: secCourse.id, studentId: tiyashaStudent.id },
    { courseId: dsCourse.id, studentId: sobujStudent.id },
    { courseId: secCourse.id, studentId: sobujStudent.id },
  ];

  for (const enr of enrollmentsToMake) {
    await prisma.courseEnrollment.upsert({
      where: {
        courseId_studentId: {
          courseId: enr.courseId,
          studentId: enr.studentId,
        },
      },
      update: {},
      create: {
        courseId: enr.courseId,
        studentId: enr.studentId,
        status: 'ACTIVE',
      },
    });
  }
  console.log(`✓ Enrolled Tiyasha Dewan & Sobuj Dewan in CS201 & CS304`);

  // 8. Class Schedules (Assigned to Mr. Sen)
  let scheduleMrSen = await prisma.classSchedule.findFirst({
    where: {
      courseId: dsCourse.id,
      facultyId: mrSenFacultyProfile.id,
    },
  });

  if (!scheduleMrSen) {
    scheduleMrSen = await prisma.classSchedule.create({
      data: {
        courseId: dsCourse.id,
        facultyId: mrSenFacultyProfile.id,
        classroomId: room301.id,
        semesterId: semester.id,
        title: 'CS201 Lecture - Algorithms & Problem Solving (Mr. Sen)',
        dayOfWeek: 1, // Monday
        startTime: '10:00',
        endTime: '11:30',
      },
    });
  }

  let scheduleMrSen2 = await prisma.classSchedule.findFirst({
    where: {
      courseId: secCourse.id,
      facultyId: mrSenFacultyProfile.id,
    },
  });

  if (!scheduleMrSen2) {
    scheduleMrSen2 = await prisma.classSchedule.create({
      data: {
        courseId: secCourse.id,
        facultyId: mrSenFacultyProfile.id,
        classroomId: room402.id,
        semesterId: semester.id,
        title: 'CS304 Lecture - Distributed Systems & Security (Mr. Sen)',
        dayOfWeek: 3, // Wednesday
        startTime: '14:00',
        endTime: '15:30',
      },
    });
  }

  console.log(`✓ Class Schedules assigned to Mr. Sen:`);
  console.log(`   - CS201: Mon 10:00-11:30 (Room 301) [Schedule ID: ${scheduleMrSen.id}]`);
  console.log(`   - CS304: Wed 14:00-15:30 (Room 402) [Schedule ID: ${scheduleMrSen2.id}]`);

  console.log('\n======================================================');
  console.log('DATABASE SEEDING COMPLETED SUCCESSFULLY!');
  console.log('======================================================');
  console.log('LOGIN CREDENTIALS (NEON AUTH / POSTGRESQL):');
  console.log('  1) Tiyasha Dewan');
  console.log('     Email: tiyasha.dewan@university.edu');
  console.log('     Student ID: STU-2026-003');
  console.log('     Password: password123');
  console.log('  2) Sobuj Dewan');
  console.log('     Email: sobuj.dewan@university.edu');
  console.log('     Student ID: STU-2026-004');
  console.log('     Password: password123');
  console.log('\n  3) Professor: Mr. Sen');
  console.log('     Email: mr.sen@university.edu');
  console.log('     Faculty ID: FAC-2026-002');
  console.log('     Password: password123');
  console.log('======================================================\n');
}

main()
  .catch((e) => {
    console.error('Seeding failed:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
