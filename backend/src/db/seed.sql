-- Seed base courses, departments, and assignments for Localhost PostgreSQL

-- 1. CSE Department
INSERT INTO departments (id, name, code)
VALUES ('11111111-1111-1111-1111-111111111111', 'Computer Science & Engineering', 'CSE')
ON CONFLICT (id) DO NOTHING;

-- 2. Core CS Courses
INSERT INTO courses (id, course_code, course_name, department_id, year, semester)
VALUES 
    ('66666666-6666-6666-6666-666666666661', 'CS101', 'Programming Fundamentals', '11111111-1111-1111-1111-111111111111', '1st Year', 'Semester 1'),
    ('66666666-6666-6666-6666-666666666662', 'CS201', 'Data Structures & Algorithms', '11111111-1111-1111-1111-111111111111', '1st Year', 'Semester 1'),
    ('66666666-6666-6666-6666-666666666663', 'CS301', 'Computer Networks', '11111111-1111-1111-1111-111111111111', '2nd Year', 'Semester 3')
ON CONFLICT (id) DO NOTHING;
