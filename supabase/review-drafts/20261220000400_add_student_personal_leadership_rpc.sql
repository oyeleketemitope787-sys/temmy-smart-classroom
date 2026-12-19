-- Temmy Smart Classroom — private student leadership card RPC
-- Target: temmy-smart-classroom-test only.
-- This is an additive, narrowly scoped patch. The avatar tables, catalogue,
-- saved selections, avatar RPCs and session table already exist in TEST.
-- Do NOT run the all-in-one avatar/session migration or the avatar seed here.
--
-- This function accepts only the verified student's session token. It does
-- not accept a student ID and returns only that student's own current role key
-- and title. It does not return classmates, role holders or appointment history.

BEGIN;

DO $preflight$
BEGIN
    IF to_regclass('public.student_portal_sessions') IS NULL THEN
        RAISE EXCEPTION 'Required table public.student_portal_sessions is missing.';
    END IF;

    IF to_regclass('public.class_academic_periods') IS NULL
       OR to_regclass('public.student_leadership_appointments') IS NULL
       OR to_regclass('public.classes') IS NULL
       OR to_regclass('public.students') IS NULL
    THEN
        RAISE EXCEPTION 'Required class-period or leadership tables are missing.';
    END IF;

    IF to_regprocedure('public._get_student_id_from_portal_session(text)') IS NULL THEN
        RAISE EXCEPTION 'Required private student-session validation helper is missing.';
    END IF;

    IF to_regprocedure('public.get_student_my_leadership(text)') IS NOT NULL THEN
        RAISE EXCEPTION 'The personal leadership RPC already exists. Inspect its definition and grants; do not replace it.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'student_leadership_appointments'
          AND column_name = 'role_title_snapshot'
    ) OR NOT EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'class_academic_periods'
          AND column_name = 'is_active'
    ) THEN
        RAISE EXCEPTION 'The existing leadership schema does not match the reviewed RPC contract.';
    END IF;
END;
$preflight$;

CREATE FUNCTION public.get_student_my_leadership(
    p_session_token text
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_student_id uuid;
    v_role jsonb;
BEGIN
    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT jsonb_build_object(
        'role_key', appointment.role_key,
        'title', appointment.role_title_snapshot
    )
    INTO v_role
    FROM public.student_leadership_appointments AS appointment
    JOIN public.class_academic_periods AS period
      ON period.id = appointment.academic_period_id
     AND period.class_id = appointment.class_id
    JOIN public.students AS student
      ON student.id = appointment.student_id
     AND student.class_id = period.class_id
    JOIN public.classes AS class_row
      ON class_row.id = student.class_id
     AND class_row.active IS TRUE
    WHERE appointment.student_id = v_student_id
      AND appointment.ended_at IS NULL
      AND appointment.role_key IN (
          'captain',
          'disciplinary_prefect',
          'sanitary_prefect_1',
          'sanitary_prefect_2'
      )
      AND period.is_active IS TRUE
      AND student.active IS TRUE
    ORDER BY period.start_date DESC,
             appointment.appointed_at DESC,
             appointment.id DESC
    LIMIT 1;

    -- No active appointment returns SQL NULL; the student sees no leadership card.
    RETURN v_role;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_student_my_leadership(text)
    FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.get_student_my_leadership(text)
    TO anon, authenticated;

COMMENT ON FUNCTION public.get_student_my_leadership(text) IS
    'Returns only the caller session student own active-period leadership role key and title; never returns classmates or appointment history.';

COMMIT;
