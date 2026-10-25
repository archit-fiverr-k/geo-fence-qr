-- Supabase Schema for Dynamic Single-Use QR Attendance System MVP
-- Compatible with Supabase PostgreSQL and Row Level Security (RLS)

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. PROFILES (Tied directly to auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
    university_id VARCHAR(50) UNIQUE NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (role IN ('STUDENT', 'PROFESSOR', 'ADMIN')),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. DEPARTMENTS
CREATE TABLE IF NOT EXISTS public.departments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    code VARCHAR(50) UNIQUE NOT NULL
);

-- 3. STUDENTS
CREATE TABLE IF NOT EXISTS public.students (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    profile_id UUID UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
    roll_number VARCHAR(50) UNIQUE NOT NULL,
    department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    year VARCHAR(20) NOT NULL,       -- e.g. '1st Year'
    section VARCHAR(20) NOT NULL,    -- e.g. 'A'
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. PROFESSORS
CREATE TABLE IF NOT EXISTS public.professors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    profile_id UUID UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
    employee_id VARCHAR(50) UNIQUE NOT NULL,
    department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. COURSES
CREATE TABLE IF NOT EXISTS public.courses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    course_code VARCHAR(50) UNIQUE NOT NULL,
    course_name VARCHAR(255) NOT NULL,
    department_id UUID REFERENCES public.departments(id) ON DELETE SET NULL,
    year VARCHAR(20) NOT NULL,
    semester VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. PROFESSOR COURSE ASSIGNMENTS
CREATE TABLE IF NOT EXISTS public.course_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    course_id UUID REFERENCES public.courses(id) ON DELETE CASCADE,
    professor_id UUID REFERENCES public.professors(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(course_id, professor_id)
);

-- 7. STUDENT ENROLLMENT
CREATE TABLE IF NOT EXISTS public.enrollments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_id UUID REFERENCES public.students(id) ON DELETE CASCADE,
    course_id UUID REFERENCES public.courses(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(student_id, course_id)
);

-- 8. LECTURES
CREATE TABLE IF NOT EXISTS public.lectures (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    course_id UUID REFERENCES public.courses(id) ON DELETE CASCADE,
    professor_id UUID REFERENCES public.professors(id) ON DELETE CASCADE,
    class_date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    classroom VARCHAR(100) DEFAULT 'Room 101',
    status VARCHAR(30) DEFAULT 'SCHEDULED' CHECK (status IN ('SCHEDULED', 'ATTENDANCE_OPEN', 'COMPLETED', 'CANCELLED')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 9. ATTENDANCE SESSIONS
CREATE TABLE IF NOT EXISTS public.attendance_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    lecture_id UUID REFERENCES public.lectures(id) ON DELETE CASCADE,
    current_token_id UUID, -- References qr_tokens(id) deferrable
    status VARCHAR(20) DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'ENDED')),
    started_at TIMESTAMPTZ DEFAULT NOW(),
    ended_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 10. DYNAMIC QR TOKENS
CREATE TABLE IF NOT EXISTS public.qr_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    attendance_session_id UUID REFERENCES public.attendance_sessions(id) ON DELETE CASCADE,
    token VARCHAR(128) UNIQUE NOT NULL,
    sequence_number INT NOT NULL,
    status VARCHAR(20) DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'USED', 'EXPIRED')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    used_by UUID REFERENCES public.students(id) ON DELETE SET NULL
);

-- Add foreign key constraint to attendance_sessions for current_token_id
ALTER TABLE public.attendance_sessions
    DROP CONSTRAINT IF EXISTS fk_session_current_token,
    ADD CONSTRAINT fk_session_current_token
    FOREIGN KEY (current_token_id) REFERENCES public.qr_tokens(id) ON DELETE SET NULL;

-- 11. ATTENDANCE TABLE
CREATE TABLE IF NOT EXISTS public.attendance (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    lecture_id UUID REFERENCES public.lectures(id) ON DELETE CASCADE,
    student_id UUID REFERENCES public.students(id) ON DELETE CASCADE,
    attendance_session_id UUID REFERENCES public.attendance_sessions(id) ON DELETE CASCADE,
    qr_token_id UUID REFERENCES public.qr_tokens(id) ON DELETE SET NULL,
    status VARCHAR(20) DEFAULT 'PRESENT' CHECK (status IN ('PRESENT', 'ABSENT', 'LATE')),
    marked_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(lecture_id, student_id)
);

-- 12. AUDIT LOGS
CREATE TABLE IF NOT EXISTS public.attendance_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    attendance_id UUID REFERENCES public.attendance(id) ON DELETE CASCADE,
    action VARCHAR(50) NOT NULL CHECK (action IN ('QR_GENERATED', 'QR_SCANNED', 'ATTENDANCE_CREATED', 'QR_INVALIDATED', 'SESSION_STARTED', 'SESSION_ENDED')),
    performed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    metadata JSONB,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for ultra fast lookup
CREATE INDEX IF NOT EXISTS idx_qr_tokens_token ON public.qr_tokens(token);
CREATE INDEX IF NOT EXISTS idx_qr_tokens_session ON public.qr_tokens(attendance_session_id, status);
CREATE INDEX IF NOT EXISTS idx_attendance_lecture ON public.attendance(lecture_id);
CREATE INDEX IF NOT EXISTS idx_attendance_student ON public.attendance(student_id);
CREATE INDEX IF NOT EXISTS idx_sessions_lecture ON public.attendance_sessions(lecture_id, status);
CREATE INDEX IF NOT EXISTS idx_lectures_date_prof ON public.lectures(class_date, professor_id);

-- Enable Supabase Realtime publication on relevant tables
ALTER PUBLICATION supabase_realtime ADD TABLE public.attendance_sessions;
ALTER PUBLICATION supabase_realtime ADD TABLE public.qr_tokens;
ALTER PUBLICATION supabase_realtime ADD TABLE public.attendance;

-- Enable Row Level Security (RLS)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.professors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.course_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.enrollments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lectures ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.qr_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_logs ENABLE ROW LEVEL SECURITY;

-- Helper functions to get current user profile/role
CREATE OR REPLACE FUNCTION public.get_current_profile()
RETURNS public.profiles AS $$
    SELECT * FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1;
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Profiles Policies
CREATE POLICY "Users can view their own profile"
    ON public.profiles FOR SELECT
    USING (auth_user_id = auth.uid());

CREATE POLICY "Admins can view all profiles"
    ON public.profiles FOR SELECT
    USING ((SELECT role FROM public.profiles WHERE auth_user_id = auth.uid()) = 'ADMIN');

-- Courses & Departments Policies
CREATE POLICY "Public read for departments"
    ON public.departments FOR SELECT
    USING (true);

CREATE POLICY "Public read for courses"
    ON public.courses FOR SELECT
    USING (true);

-- Students Policies
CREATE POLICY "Students can view their student details"
    ON public.students FOR SELECT
    USING (profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid()));

CREATE POLICY "Professors can view student details"
    ON public.students FOR SELECT
    USING ((SELECT role FROM public.profiles WHERE auth_user_id = auth.uid()) IN ('PROFESSOR', 'ADMIN'));

-- Professors Policies
CREATE POLICY "Professors can view their professor details"
    ON public.professors FOR SELECT
    USING (profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid()));

CREATE POLICY "All authenticated users can view professors"
    ON public.professors FOR SELECT
    USING (auth.uid() IS NOT NULL);

-- Enrollments Policies
CREATE POLICY "Students can view their enrollments"
    ON public.enrollments FOR SELECT
    USING (student_id = (SELECT s.id FROM public.students s JOIN public.profiles p ON s.profile_id = p.id WHERE p.auth_user_id = auth.uid()));

CREATE POLICY "Professors can view enrollments for their courses"
    ON public.enrollments FOR SELECT
    USING ((SELECT role FROM public.profiles WHERE auth_user_id = auth.uid()) IN ('PROFESSOR', 'ADMIN'));

-- Lectures Policies
CREATE POLICY "Professors can view their own lectures"
    ON public.lectures FOR SELECT
    USING (professor_id = (SELECT pr.id FROM public.professors pr JOIN public.profiles p ON pr.profile_id = p.id WHERE p.auth_user_id = auth.uid()));

CREATE POLICY "Students can view lectures for their enrolled courses"
    ON public.lectures FOR SELECT
    USING (course_id IN (
        SELECT e.course_id FROM public.enrollments e
        JOIN public.students s ON e.student_id = s.id
        JOIN public.profiles p ON s.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));

-- Attendance Sessions Policies
CREATE POLICY "Professors can view and manage their attendance sessions"
    ON public.attendance_sessions FOR ALL
    USING (lecture_id IN (
        SELECT l.id FROM public.lectures l
        JOIN public.professors pr ON l.professor_id = pr.id
        JOIN public.profiles p ON pr.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));

CREATE POLICY "Students can read active attendance sessions for enrolled lectures"
    ON public.attendance_sessions FOR SELECT
    USING (lecture_id IN (
        SELECT l.id FROM public.lectures l
        JOIN public.enrollments e ON l.course_id = e.course_id
        JOIN public.students s ON e.student_id = s.id
        JOIN public.profiles p ON s.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));

-- QR Tokens Policies
-- Note: Direct token consumption is performed exclusively via Edge Function / RPC with SECURITY DEFINER
-- Professors can read QR tokens of their active sessions to display them on screen
CREATE POLICY "Professors can view QR tokens for their sessions"
    ON public.qr_tokens FOR SELECT
    USING (attendance_session_id IN (
        SELECT s.id FROM public.attendance_sessions s
        JOIN public.lectures l ON s.lecture_id = l.id
        JOIN public.professors pr ON l.professor_id = pr.id
        JOIN public.profiles p ON pr.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));

-- Attendance Policies
CREATE POLICY "Students can view their own attendance"
    ON public.attendance FOR SELECT
    USING (student_id = (
        SELECT s.id FROM public.students s
        JOIN public.profiles p ON s.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));

CREATE POLICY "Professors can view attendance for their lectures"
    ON public.attendance FOR SELECT
    USING (lecture_id IN (
        SELECT l.id FROM public.lectures l
        JOIN public.professors pr ON l.professor_id = pr.id
        JOIN public.profiles p ON pr.profile_id = p.id
        WHERE p.auth_user_id = auth.uid()
    ));
