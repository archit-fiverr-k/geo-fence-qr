-- Supabase Seed Data for Testing & Demonstration
-- Creates dummy departments, courses, professors, students, and today's lectures.
-- Note: Replace UUIDs with actual auth.users ids after signing up or testing.

-- 1. Department
INSERT INTO public.departments (id, name, code)
VALUES ('11111111-1111-1111-1111-111111111111', 'Computer Science & Engineering', 'CSE')
ON CONFLICT (id) DO NOTHING;

-- 2. Demo Profiles (Mock auth users or linkable profiles)
-- Professor Sharma (prof@university.edu / password123)
-- Student Rahul (rahul@university.edu / password123)
-- Student Priya (priya@university.edu / password123)

INSERT INTO public.profiles (id, auth_user_id, university_id, full_name, email, role, is_active)
VALUES 
    ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'EMP001', 'Prof. Ramesh Sharma', 'prof@university.edu', 'PROFESSOR', true),
    ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'CS2026001', 'Rahul Kumar', 'rahul@university.edu', 'STUDENT', true),
    ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'CS2026002', 'Priya Singh', 'priya@university.edu', 'STUDENT', true)
ON CONFLICT (id) DO NOTHING;

-- 3. Professor Record
INSERT INTO public.professors (id, profile_id, employee_id, department_id)
VALUES ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'EMP001', '11111111-1111-1111-1111-111111111111')
ON CONFLICT (id) DO NOTHING;

-- 4. Student Records
INSERT INTO public.students (id, profile_id, roll_number, department_id, year, section)
VALUES 
    ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'CS001', '11111111-1111-1111-1111-111111111111', '1st Year', 'A'),
    ('ffffffff-ffff-ffff-ffff-ffffffffffff', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'CS002', '11111111-1111-1111-1111-111111111111', '1st Year', 'A')
ON CONFLICT (id) DO NOTHING;

-- 5. Courses
INSERT INTO public.courses (id, course_code, course_name, department_id, year, semester)
VALUES 
    ('22222222-2222-2222-2222-222222222222', 'CS101', 'Programming Fundamentals', '11111111-1111-1111-1111-111111111111', '1st Year', 'Semester 1'),
    ('33333333-3333-3333-3333-333333333333', 'CS201', 'Data Structures & Algorithms', '11111111-1111-1111-1111-111111111111', '1st Year', 'Semester 1')
ON CONFLICT (id) DO NOTHING;

-- 6. Professor Course Assignment
INSERT INTO public.course_assignments (course_id, professor_id)
VALUES 
    ('22222222-2222-2222-2222-222222222222', 'dddddddd-dddd-dddd-dddd-dddddddddddd'),
    ('33333333-3333-3333-3333-333333333333', 'dddddddd-dddd-dddd-dddd-dddddddddddd')
ON CONFLICT DO NOTHING;

-- 7. Student Enrollments
INSERT INTO public.enrollments (student_id, course_id)
VALUES 
    ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', '22222222-2222-2222-2222-222222222222'),
    ('ffffffff-ffff-ffff-ffff-ffffffffffff', '22222222-2222-2222-2222-222222222222'),
    ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', '33333333-3333-3333-3333-333333333333')
ON CONFLICT DO NOTHING;

-- 8. Today's Lectures
INSERT INTO public.lectures (id, course_id, professor_id, class_date, start_time, end_time, classroom, status)
VALUES 
    ('44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'dddddddd-dddd-dddd-dddd-dddddddddddd', CURRENT_DATE, '09:00:00', '11:00:00', 'Lab 3 (Ground Floor)', 'SCHEDULED'),
    ('55555555-5555-5555-5555-555555555555', '33333333-3333-3333-3333-333333333333', 'dddddddd-dddd-dddd-dddd-dddddddddddd', CURRENT_DATE, '11:30:00', '01:00:00', 'Room 204 (2nd Floor)', 'SCHEDULED')
ON CONFLICT (id) DO NOTHING;
