-- Atomic Stored Procedures (RPCs) for Attendance Lifecycle
-- These functions guarantee atomic transactions, row-level locking (FOR UPDATE),
-- and tamper-proof security without exposing service-role keys to clients.

-- 1. Helper function to generate a secure random hex token
CREATE OR REPLACE FUNCTION public.generate_secure_qr_token()
RETURNS TEXT AS $$
BEGIN
    RETURN encode(gen_random_bytes(32), 'hex');
END;
$$ LANGUAGE plpgsql;

-- 2. CREATE ATTENDANCE SESSION
-- Called by Professor when clicking "START ATTENDANCE"
CREATE OR REPLACE FUNCTION public.rpc_create_attendance_session(
    p_lecture_id UUID,
    p_expiry_seconds INT DEFAULT 15
)
RETURNS JSONB AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_prof_id UUID;
    v_lecture_record RECORD;
    v_existing_session_id UUID;
    v_new_session_id UUID;
    v_token_id UUID;
    v_token_str TEXT;
    v_expires_at TIMESTAMPTZ;
BEGIN
    -- Authenticate
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'UNAUTHORIZED: Authentication required';
    END IF;

    -- Verify professor role and record
    SELECT pr.id INTO v_prof_id
    FROM public.professors pr
    JOIN public.profiles p ON pr.profile_id = p.id
    WHERE p.auth_user_id = v_user_id AND p.role = 'PROFESSOR';

    IF v_prof_id IS NULL THEN
        RAISE EXCEPTION 'FORBIDDEN: User is not an authorized professor';
    END IF;

    -- Verify lecture ownership
    SELECT * INTO v_lecture_record
    FROM public.lectures
    WHERE id = p_lecture_id AND professor_id = v_prof_id;

    IF v_lecture_record.id IS NULL THEN
        RAISE EXCEPTION 'FORBIDDEN: Professor is not assigned to this lecture or lecture does not exist';
    END IF;

    -- Check if active session already exists
    SELECT id INTO v_existing_session_id
    FROM public.attendance_sessions
    WHERE lecture_id = p_lecture_id AND status = 'ACTIVE'
    LIMIT 1;

    IF v_existing_session_id IS NOT NULL THEN
        -- If session exists, return current active token
        SELECT id, token, expires_at INTO v_token_id, v_token_str, v_expires_at
        FROM public.qr_tokens
        WHERE attendance_session_id = v_existing_session_id AND status = 'ACTIVE'
        ORDER BY sequence_number DESC
        LIMIT 1;

        RETURN jsonb_build_object(
            'session_id', v_existing_session_id,
            'token_id', v_token_id,
            'token', v_token_str,
            'expires_at', v_expires_at,
            'is_existing', true
        );
    END IF;

    -- Update lecture status
    UPDATE public.lectures
    SET status = 'ATTENDANCE_OPEN', updated_at = NOW()
    WHERE id = p_lecture_id;

    -- Create new attendance session
    INSERT INTO public.attendance_sessions (
        lecture_id,
        status,
        started_at
    ) VALUES (
        p_lecture_id,
        'ACTIVE',
        NOW()
    ) RETURNING id INTO v_new_session_id;

    -- Generate first secure QR token
    v_token_str := public.generate_secure_qr_token();
    v_expires_at := NOW() + (p_expiry_seconds || ' seconds')::INTERVAL;

    INSERT INTO public.qr_tokens (
        attendance_session_id,
        token,
        sequence_number,
        status,
        expires_at
    ) VALUES (
        v_new_session_id,
        v_token_str,
        1,
        'ACTIVE',
        v_expires_at
    ) RETURNING id INTO v_token_id;

    -- Link current token to session
    UPDATE public.attendance_sessions
    SET current_token_id = v_token_id
    WHERE id = v_new_session_id;

    -- Audit log
    INSERT INTO public.attendance_logs (
        action,
        performed_by,
        metadata
    ) VALUES (
        'SESSION_STARTED',
        (SELECT id FROM public.profiles WHERE auth_user_id = v_user_id),
        jsonb_build_object(
            'lecture_id', p_lecture_id,
            'session_id', v_new_session_id,
            'token_id', v_token_id
        )
    );

    RETURN jsonb_build_object(
        'session_id', v_new_session_id,
        'token_id', v_token_id,
        'token', v_token_str,
        'sequence_number', 1,
        'expires_at', v_expires_at,
        'is_existing', false
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 3. SCAN ATTENDANCE QR (ATOMIC CONSUMPTION & NEXT QR GENERATION)
-- Called when a student scans a QR code
CREATE OR REPLACE FUNCTION public.rpc_scan_attendance_qr(
    p_token TEXT,
    p_expiry_seconds INT DEFAULT 15
)
RETURNS JSONB AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_student_id UUID;
    v_student_name TEXT;
    v_token_row public.qr_tokens%ROWTYPE;
    v_session_row public.attendance_sessions%ROWTYPE;
    v_lecture_row public.lectures%ROWTYPE;
    v_course_name TEXT;
    v_course_code TEXT;
    v_enrollment_exists BOOLEAN;
    v_attendance_exists BOOLEAN;
    v_new_token_str TEXT;
    v_new_token_id UUID;
    v_new_expires_at TIMESTAMPTZ;
    v_new_seq INT;
    v_attendance_id UUID;
BEGIN
    -- 1. Authenticate user
    IF v_user_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'UNAUTHORIZED', 'message', 'Authentication required.');
    END IF;

    -- 2. Verify role = STUDENT and retrieve student record
    SELECT s.id, p.full_name INTO v_student_id, v_student_name
    FROM public.students s
    JOIN public.profiles p ON s.profile_id = p.id
    WHERE p.auth_user_id = v_user_id AND p.role = 'STUDENT';

    IF v_student_id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'FORBIDDEN', 'message', 'Only enrolled students can mark attendance.');
    END IF;

    -- 3 & 4. Find QR token and lock row to prevent race conditions
    SELECT * INTO v_token_row
    FROM public.qr_tokens
    WHERE token = p_token
    FOR UPDATE;

    IF v_token_row.id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_QR', 'message', 'This QR code is not recognized or invalid.');
    END IF;

    -- 5. Verify token status is ACTIVE
    IF v_token_row.status = 'USED' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'QR_ALREADY_USED', 'message', 'This QR code has already been scanned and consumed.');
    ELSIF v_token_row.status = 'EXPIRED' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'QR_EXPIRED', 'message', 'This QR code has expired. Please scan the current QR code.');
    ELSIF v_token_row.status != 'ACTIVE' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_QR', 'message', 'QR code is inactive.');
    END IF;

    -- 6. Verify token has not expired by timestamp
    IF NOW() > v_token_row.expires_at THEN
        UPDATE public.qr_tokens SET status = 'EXPIRED' WHERE id = v_token_row.id;
        RETURN jsonb_build_object('success', false, 'error_code', 'QR_EXPIRED', 'message', 'QR code expired. Please scan the latest QR on the screen.');
    END IF;

    -- 7 & 8. Find attendance session and verify ACTIVE
    SELECT * INTO v_session_row
    FROM public.attendance_sessions
    WHERE id = v_token_row.attendance_session_id;

    IF v_session_row.id IS NULL OR v_session_row.status != 'ACTIVE' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'ATTENDANCE_ENDED', 'message', 'Attendance session has ended or is not active.');
    END IF;

    -- 9 & 10. Find lecture and verify
    SELECT * INTO v_lecture_row
    FROM public.lectures
    WHERE id = v_session_row.lecture_id;

    IF v_lecture_row.id IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'CLASS_NOT_FOUND', 'message', 'Class lecture not found.');
    END IF;

    -- Get Course Details
    SELECT course_name, course_code INTO v_course_name, v_course_code
    FROM public.courses
    WHERE id = v_lecture_row.course_id;

    -- 11. Verify student is enrolled in the course
    SELECT EXISTS (
        SELECT 1 FROM public.enrollments
        WHERE student_id = v_student_id AND course_id = v_lecture_row.course_id
    ) INTO v_enrollment_exists;

    IF NOT v_enrollment_exists THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'NOT_ENROLLED', 'message', 'You are not enrolled in ' || COALESCE(v_course_name, 'this course') || '.');
    END IF;

    -- 12. Verify student has not already attended this lecture
    SELECT EXISTS (
        SELECT 1 FROM public.attendance
        WHERE lecture_id = v_lecture_row.id AND student_id = v_student_id
    ) INTO v_attendance_exists;

    IF v_attendance_exists THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'ALREADY_MARKED', 'message', 'You have already marked attendance for this class.');
    END IF;

    -- 13. Atomically mark current QR token USED
    UPDATE public.qr_tokens
    SET status = 'USED',
        used_at = NOW(),
        used_by = v_student_id
    WHERE id = v_token_row.id;

    -- 14. Create attendance record
    INSERT INTO public.attendance (
        lecture_id,
        student_id,
        attendance_session_id,
        qr_token_id,
        status,
        marked_at
    ) VALUES (
        v_lecture_row.id,
        v_student_id,
        v_session_row.id,
        v_token_row.id,
        'PRESENT',
        NOW()
    ) RETURNING id INTO v_attendance_id;

    -- 15. Generate next QR token atomically
    v_new_seq := v_token_row.sequence_number + 1;
    v_new_token_str := public.generate_secure_qr_token();
    v_new_expires_at := NOW() + (p_expiry_seconds || ' seconds')::INTERVAL;

    INSERT INTO public.qr_tokens (
        attendance_session_id,
        token,
        sequence_number,
        status,
        expires_at
    ) VALUES (
        v_session_row.id,
        v_new_token_str,
        v_new_seq,
        'ACTIVE',
        v_new_expires_at
    ) RETURNING id INTO v_new_token_id;

    -- Update session with new token
    UPDATE public.attendance_sessions
    SET current_token_id = v_new_token_id
    WHERE id = v_session_row.id;

    -- 16. Audit Log
    INSERT INTO public.attendance_logs (
        attendance_id,
        action,
        performed_by,
        metadata
    ) VALUES (
        v_attendance_id,
        'ATTENDANCE_CREATED',
        (SELECT id FROM public.profiles WHERE auth_user_id = v_user_id),
        jsonb_build_object(
            'token_consumed', v_token_row.token,
            'next_sequence', v_new_seq,
            'student_name', v_student_name,
            'course', v_course_name
        )
    );

    -- Return success payload
    RETURN jsonb_build_object(
        'success', true,
        'attendance_id', v_attendance_id,
        'course_name', v_course_name,
        'course_code', v_course_code,
        'student_name', v_student_name,
        'marked_at', NOW(),
        'next_sequence_number', v_new_seq
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 4. END ATTENDANCE SESSION
-- Called when Professor clicks "END ATTENDANCE"
CREATE OR REPLACE FUNCTION public.rpc_end_attendance_session(
    p_session_id UUID
)
RETURNS JSONB AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_prof_id UUID;
    v_session_record public.attendance_sessions%ROWTYPE;
    v_lecture_record public.lectures%ROWTYPE;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'UNAUTHORIZED: Authentication required';
    END IF;

    SELECT pr.id INTO v_prof_id
    FROM public.professors pr
    JOIN public.profiles p ON pr.profile_id = p.id
    WHERE p.auth_user_id = v_user_id AND p.role = 'PROFESSOR';

    IF v_prof_id IS NULL THEN
        RAISE EXCEPTION 'FORBIDDEN: User is not an authorized professor';
    END IF;

    SELECT * INTO v_session_record
    FROM public.attendance_sessions
    WHERE id = p_session_id
    FOR UPDATE;

    IF v_session_record.id IS NULL THEN
        RAISE EXCEPTION 'CLASS_NOT_FOUND: Attendance session not found';
    END IF;

    -- Verify professor owns the lecture
    SELECT * INTO v_lecture_record
    FROM public.lectures
    WHERE id = v_session_record.lecture_id AND professor_id = v_prof_id;

    IF v_lecture_record.id IS NULL THEN
        RAISE EXCEPTION 'FORBIDDEN: Professor is not assigned to this lecture';
    END IF;

    -- End session
    UPDATE public.attendance_sessions
    SET status = 'ENDED',
        ended_at = NOW()
    WHERE id = p_session_id;

    -- Expire all pending active tokens for this session
    UPDATE public.qr_tokens
    SET status = 'EXPIRED'
    WHERE attendance_session_id = p_session_id AND status = 'ACTIVE';

    -- Update lecture status
    UPDATE public.lectures
    SET status = 'COMPLETED',
        updated_at = NOW()
    WHERE id = v_session_record.lecture_id;

    -- Audit log
    INSERT INTO public.attendance_logs (
        action,
        performed_by,
        metadata
    ) VALUES (
        'SESSION_ENDED',
        (SELECT id FROM public.profiles WHERE auth_user_id = v_user_id),
        jsonb_build_object('session_id', p_session_id, 'lecture_id', v_session_record.lecture_id)
    );

    RETURN jsonb_build_object(
        'success', true,
        'message', 'Attendance session successfully ended'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- 5. REFRESH / ROTATE QR TOKEN IF EXPIRED (OPTIONAL HELPER)
CREATE OR REPLACE FUNCTION public.rpc_refresh_qr_token_if_expired(
    p_session_id UUID,
    p_expiry_seconds INT DEFAULT 15
)
RETURNS JSONB AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_current_token RECORD;
    v_new_token_str TEXT;
    v_new_token_id UUID;
    v_new_expires_at TIMESTAMPTZ;
    v_new_seq INT;
BEGIN
    SELECT * INTO v_current_token
    FROM public.qr_tokens
    WHERE attendance_session_id = p_session_id AND status = 'ACTIVE'
    ORDER BY sequence_number DESC
    LIMIT 1
    FOR UPDATE;

    IF v_current_token.id IS NOT NULL AND NOW() > v_current_token.expires_at THEN
        UPDATE public.qr_tokens SET status = 'EXPIRED' WHERE id = v_current_token.id;

        v_new_seq := v_current_token.sequence_number + 1;
        v_new_token_str := public.generate_secure_qr_token();
        v_new_expires_at := NOW() + (p_expiry_seconds || ' seconds')::INTERVAL;

        INSERT INTO public.qr_tokens (
            attendance_session_id,
            token,
            sequence_number,
            status,
            expires_at
        ) VALUES (
            p_session_id,
            v_new_token_str,
            v_new_seq,
            'ACTIVE',
            v_new_expires_at
        ) RETURNING id INTO v_new_token_id;

        UPDATE public.attendance_sessions
        SET current_token_id = v_new_token_id
        WHERE id = p_session_id;

        RETURN jsonb_build_object(
            'rotated', true,
            'token_id', v_new_token_id,
            'token', v_new_token_str,
            'sequence_number', v_new_seq,
            'expires_at', v_new_expires_at
        );
    END IF;

    RETURN jsonb_build_object('rotated', false);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
