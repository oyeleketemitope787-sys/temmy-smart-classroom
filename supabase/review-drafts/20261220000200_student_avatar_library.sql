-- TEST FEATURE — Student Avatar Library
-- REVIEWED TEST CANDIDATE. DO NOT ADD TO supabase/migrations OR RUN UNTIL THE TEST PREFLIGHT IS REVIEWED AND THE USER EXPLICITLY APPROVES EXECUTION.
--
-- Creates an approved avatar catalogue and one saved avatar selection
-- per student. Students cannot upload avatar images or access these tables
-- directly. Student identity is derived from the existing access-code
-- verification function.
--
-- Artwork is maintained separately in:
--   assets/student-avatars/
--
-- No avatar records are seeded by this migration. Configure an approved
-- default avatar only after the artwork has been added and verified.
--
-- The existing verify_student_access_code() function is called without replacing
-- it. This migration does not change the established access-code expiry,
-- lockout, credential issuance, points, games, activities, messages or marketplace
-- behaviour. Any separate expiry/lockout remediation requires its own approval.
--
-- Apply only after separate authorization and a fresh TEST schema review.

BEGIN;

-- ---------------------------------------------------------------------
-- 1. Approved avatar catalogue
-- ---------------------------------------------------------------------

CREATE TABLE public.avatar_library (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    slug text NOT NULL UNIQUE,
    display_name text NOT NULL,
    asset_path text NOT NULL UNIQUE,
    active boolean NOT NULL DEFAULT false,
    is_default boolean NOT NULL DEFAULT false,
    display_order integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),

    CONSTRAINT avatar_library_slug_format_check
        CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),

    CONSTRAINT avatar_library_display_name_check
        CHECK (length(btrim(display_name)) BETWEEN 1 AND 80),

    CONSTRAINT avatar_library_asset_path_check
        CHECK (
            asset_path ~ '^assets/student-avatars/[A-Za-z0-9_-]+[.]webp$'
        ),

    CONSTRAINT avatar_library_display_order_check
        CHECK (display_order >= 0),

    CONSTRAINT avatar_library_default_must_be_active_check
        CHECK (NOT is_default OR active)
);

-- At most one active default avatar. Zero is permitted until artwork
-- and a default catalogue entry have been approved.
CREATE UNIQUE INDEX avatar_library_one_active_default_idx
    ON public.avatar_library (is_default)
    WHERE active = true AND is_default = true;

CREATE INDEX avatar_library_active_order_idx
    ON public.avatar_library (display_order, slug)
    WHERE active = true;

-- ---------------------------------------------------------------------
-- 2. One saved avatar selection per student
-- ---------------------------------------------------------------------

CREATE TABLE public.student_avatar_selections (
    student_id uuid PRIMARY KEY
        REFERENCES public.students(id) ON DELETE CASCADE,

    avatar_id uuid NOT NULL
        REFERENCES public.avatar_library(id) ON DELETE RESTRICT,

    selected_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX student_avatar_selections_avatar_id_idx
    ON public.student_avatar_selections (avatar_id);

-- ---------------------------------------------------------------------
-- 3. Direct table access restrictions
-- ---------------------------------------------------------------------

ALTER TABLE public.avatar_library ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_avatar_selections ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.avatar_library
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON TABLE public.student_avatar_selections
    FROM PUBLIC, anon, authenticated, service_role;

-- No direct table policies are created. Access is provided only through
-- the narrowly scoped SECURITY DEFINER RPC functions below.

-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- 4. Login and issue a separate short-lived portal session
-- ---------------------------------------------------------------------

CREATE FUNCTION public.student_portal_login_with_session(
    p_access_code text
)
RETURNS TABLE (
    student_id uuid,
    class_id uuid,
    class_name text,
    first_name text,
    last_name text,
    session_token text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_student RECORD;
    v_match RECORD;
    v_match_count integer := 0;
    v_class_name text;
    v_locked_class_id uuid;
    v_locked_student_id uuid;
    v_credential_active boolean;
    v_code_hash text;
    v_session_token text;
    v_token_hash text;
    v_created_at timestamptz;
BEGIN
    IF p_access_code IS NULL OR length(p_access_code) = 0 THEN
        RETURN;
    END IF;

    -- Count matches; never silently select an arbitrary student.
    FOR v_match IN
        SELECT verified.student_id, verified.class_id,
               verified.first_name, verified.last_name
        FROM public.verify_student_access_code(p_access_code) AS verified
    LOOP
        v_match_count := v_match_count + 1;

        IF v_match_count = 1 THEN
            v_student := v_match;
        ELSE
            RAISE EXCEPTION 'Ambiguous student access code';
        END IF;
    END LOOP;

    IF v_match_count = 0 THEN
        RETURN;
    END IF;

    -- Lock order: class -> student -> student_access.
    SELECT c.id, c.name
    INTO v_locked_class_id, v_class_name
    FROM public.classes AS c
    WHERE c.id = v_student.class_id
      AND c.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN;
    END IF;

    SELECT s.id
    INTO v_locked_student_id
    FROM public.students AS s
    WHERE s.id = v_student.student_id
      AND s.class_id = v_locked_class_id
      AND s.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN;
    END IF;

    SELECT sa.active, sa.code_hash
    INTO v_credential_active, v_code_hash
    FROM public.student_access AS sa
    WHERE sa.student_id = v_locked_student_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_credential_active IS DISTINCT FROM true
       OR extensions.crypt(p_access_code, v_code_hash) IS DISTINCT FROM v_code_hash
    THEN
        RETURN;
    END IF;

    -- Recheck uniqueness and identity after acquiring the locks.
    v_match_count := 0;

    FOR v_match IN
        SELECT verified.student_id
        FROM public.verify_student_access_code(p_access_code) AS verified
    LOOP
        v_match_count := v_match_count + 1;

        IF v_match_count > 1 THEN
            RAISE EXCEPTION 'Ambiguous student access code';
        END IF;

        IF v_match.student_id <> v_locked_student_id THEN
            RETURN;
        END IF;
    END LOOP;

    IF v_match_count <> 1 THEN
        RETURN;
    END IF;

    UPDATE public.student_access
    SET last_login_at = now(),
        updated_at = now()
    WHERE student_access.student_id = v_locked_student_id
      AND student_access.active = true;

    IF NOT FOUND THEN
        RETURN;
    END IF;

    v_session_token :=
        pg_catalog.encode(extensions.gen_random_bytes(32), 'hex');

    v_token_hash :=
        pg_catalog.encode(
            extensions.digest(
                pg_catalog.convert_to(v_session_token, 'UTF8'),
                'sha256'
            ),
            'hex'
        );

    v_created_at := now();

    INSERT INTO public.student_portal_sessions (
        student_id, token_hash, created_at, expires_at
    )
    VALUES (
        v_locked_student_id,
        v_token_hash,
        v_created_at,
        v_created_at + interval '12 hours'
    );

    RETURN QUERY
    SELECT
        v_student.student_id,
        v_student.class_id,
        v_class_name,
        v_student.first_name,
        v_student.last_name,
        v_session_token;
END;
$function$;

-- ---------------------------------------------------------------------
-- 5. Internal session validation helper
-- ---------------------------------------------------------------------

CREATE FUNCTION public._get_student_id_from_portal_session(
    p_session_token text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_token_hash text;
    v_student_id uuid;
    v_class_id uuid;
    v_locked_id uuid;
    v_session_id uuid;
BEGIN
    IF p_session_token IS NULL
       OR p_session_token !~ '^[0-9a-f]{64}$'
    THEN
        RETURN NULL;
    END IF;

    v_token_hash :=
        pg_catalog.encode(
            extensions.digest(
                pg_catalog.convert_to(p_session_token, 'UTF8'),
                'sha256'
            ),
            'hex'
        );

    -- Unlocked lookup is identification only, not authentication.
    SELECT ps.student_id, s.class_id
    INTO v_student_id, v_class_id
    FROM public.student_portal_sessions AS ps
    JOIN public.students AS s ON s.id = ps.student_id
    WHERE ps.token_hash = v_token_hash;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    -- Lock and validate parents before locking the session row.
    SELECT c.id
    INTO v_locked_id
    FROM public.classes AS c
    WHERE c.id = v_class_id
      AND c.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    SELECT s.id
    INTO v_locked_id
    FROM public.students AS s
    WHERE s.id = v_student_id
      AND s.class_id = v_class_id
      AND s.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    SELECT sa.student_id
    INTO v_locked_id
    FROM public.student_access AS sa
    WHERE sa.student_id = v_student_id
      AND sa.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    SELECT ps.id
    INTO v_session_id
    FROM public.student_portal_sessions AS ps
    WHERE ps.token_hash = v_token_hash
      AND ps.student_id = v_student_id
      AND ps.revoked_at IS NULL
      AND ps.expires_at > clock_timestamp()
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    RETURN v_student_id;
END;
$function$;


-- Revoke all avatar sessions when a credential is deactivated or its
-- hash changes (including successful access-code regeneration).

-- 6. Retrieve approved catalogue and current student's selection
-- ---------------------------------------------------------------------

CREATE FUNCTION public.get_student_avatar_state(
    p_session_token text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_student_id uuid;
    v_state jsonb;
BEGIN
    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT jsonb_build_object(
        'selected_avatar_id',
        COALESCE(selected_avatar.id, default_avatar.id),

        'avatars',
        COALESCE(
            (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'id', avatar.id,
                        'slug', avatar.slug,
                        'display_name', avatar.display_name,
                        'asset_path', avatar.asset_path,
                        'display_order', avatar.display_order,
                        'is_default', avatar.is_default
                    )
                    ORDER BY avatar.display_order, avatar.slug
                )
                FROM public.avatar_library AS avatar
                WHERE avatar.active = true
            ),
            '[]'::jsonb
        )
    )
    INTO v_state
    FROM (SELECT 1) AS singleton
    LEFT JOIN public.student_avatar_selections AS selection
      ON selection.student_id = v_student_id
    LEFT JOIN public.avatar_library AS selected_avatar
      ON selected_avatar.id = selection.avatar_id
     AND selected_avatar.active = true
    LEFT JOIN public.avatar_library AS default_avatar
      ON default_avatar.active = true
     AND default_avatar.is_default = true;

    -- If neither an active saved avatar nor an active default exists,
    -- selected_avatar_id is null. The client must handle that state.
    RETURN v_state;
END;
$function$;

-- ---------------------------------------------------------------------
-- 7. Return only the signed-in student's own current leadership role.
-- The browser supplies a bearer session token, never a student ID.
-- No other student's name, role or appointment history is returned.
-- ---------------------------------------------------------------------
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
     AND class_row.active = true
    WHERE appointment.student_id = v_student_id
      AND appointment.ended_at IS NULL
      AND period.is_active IS TRUE
      AND student.active IS TRUE
    ORDER BY period.start_date DESC,
             appointment.appointed_at DESC,
             appointment.id DESC
    LIMIT 1;

    RETURN v_role;
END;
$function$;

COMMENT ON FUNCTION public.get_student_my_leadership(text) IS
    'Returns only the caller session student own active-period leadership title and role key; never returns classmates or appointment history.';

-- ---------------------------------------------------------------------
-- 8. Save the current student's avatar selection
-- ---------------------------------------------------------------------

CREATE FUNCTION public.save_student_avatar_selection(
    p_session_token text,
    p_avatar_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_student_id uuid;
    v_saved_avatar_id uuid;
    v_selected_at timestamptz;
BEGIN
    IF p_avatar_id IS NULL THEN
        RETURN NULL;
    END IF;

    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN NULL;
    END IF;

    -- Only an active catalogue entry can be selected.
    PERFORM 1
    FROM public.avatar_library AS avatar
    WHERE avatar.id = p_avatar_id
      AND avatar.active = true
    FOR SHARE;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    INSERT INTO public.student_avatar_selections (
        student_id,
        avatar_id,
        selected_at
    )
    VALUES (
        v_student_id,
        p_avatar_id,
        now()
    )
    ON CONFLICT (student_id)
    DO UPDATE SET
        avatar_id = EXCLUDED.avatar_id,
        selected_at = now()
    RETURNING avatar_id, selected_at
    INTO v_saved_avatar_id, v_selected_at;

    RETURN jsonb_build_object(
        'avatar_id', v_saved_avatar_id,
        'selected_at', v_selected_at
    );
END;
$function$;

-- ---------------------------------------------------------------------
-- 8. Revoke the current avatar session on logout
-- ---------------------------------------------------------------------
-- Revocation is allowed even if the student or class has since become
-- inactive. Only the matching unrevoked, unexpired token is affected.

CREATE FUNCTION public.revoke_student_portal_session(
    p_session_token text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_token_hash text;
    v_rows bigint;
BEGIN
    IF p_session_token IS NULL
       OR p_session_token !~ '^[0-9a-f]{64}$'
    THEN
        RETURN false;
    END IF;

    v_token_hash :=
        pg_catalog.encode(
            extensions.digest(
                pg_catalog.convert_to(p_session_token, 'UTF8'),
                'sha256'
            ),
            'hex'
        );

    UPDATE public.student_portal_sessions
    SET revoked_at = now()
    WHERE token_hash = v_token_hash
      AND revoked_at IS NULL
      AND expires_at > now();

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    RETURN v_rows = 1;
END;
$function$;

-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------

-- ---------------------------------------------------------------------
-- 9. Revoke sessions when student credentials change
-- ---------------------------------------------------------------------

CREATE FUNCTION public.revoke_student_portal_sessions_on_credential_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
    IF (OLD.active IS TRUE AND NEW.active IS FALSE)
       OR OLD.code_hash IS DISTINCT FROM NEW.code_hash
    THEN
        UPDATE public.student_portal_sessions
        SET revoked_at = COALESCE(revoked_at, clock_timestamp())
        WHERE student_id = NEW.student_id
          AND revoked_at IS NULL;
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER student_access_revoke_portal_sessions
AFTER UPDATE OF active, code_hash
ON public.student_access
FOR EACH ROW
EXECUTE FUNCTION public.revoke_student_portal_sessions_on_credential_change();

REVOKE ALL ON FUNCTION
    public.revoke_student_portal_sessions_on_credential_change()
FROM PUBLIC, anon, authenticated, service_role;

-- Revoke sessions when a credential row is deleted as well. This prevents
-- an unexpired bearer token from becoming usable again if a credential row
-- is later recreated for the same student.
CREATE FUNCTION public.revoke_student_portal_sessions_on_credential_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
    UPDATE public.student_portal_sessions
    SET revoked_at = COALESCE(revoked_at, pg_catalog.clock_timestamp())
    WHERE student_id = OLD.student_id
      AND revoked_at IS NULL;

    RETURN OLD;
END;
$function$;

CREATE TRIGGER student_access_revoke_portal_sessions_on_delete
AFTER DELETE ON public.student_access
FOR EACH ROW
EXECUTE FUNCTION public.revoke_student_portal_sessions_on_credential_delete();

REVOKE ALL ON FUNCTION public.revoke_student_portal_sessions_on_credential_delete()
    FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 10. Revoke sessions when a student is deactivated
-- ---------------------------------------------------------------------

-- Revoke all avatar sessions when a student is deactivated.
-- Reactivation does not restore previously issued sessions.

CREATE FUNCTION public.revoke_student_portal_sessions_on_student_deactivation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $function$
BEGIN
    IF OLD.active IS TRUE AND NEW.active IS FALSE THEN
        UPDATE public.student_portal_sessions
        SET revoked_at = pg_catalog.now()
        WHERE student_id = NEW.id
          AND revoked_at IS NULL;
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER student_deactivation_revoke_portal_sessions
    AFTER UPDATE OF active ON public.students
    FOR EACH ROW
    WHEN (OLD.active IS TRUE AND NEW.active IS FALSE)
    EXECUTE FUNCTION public.revoke_student_portal_sessions_on_student_deactivation();

REVOKE ALL ON FUNCTION public.revoke_student_portal_sessions_on_student_deactivation()
    FROM PUBLIC, anon, authenticated, service_role;

-- 11. Explicit RPC execution privileges
-- ---------------------------------------------------------------------

-- Remove default PUBLIC execution and any previous browser-role grants.
REVOKE ALL ON FUNCTION
    public.student_portal_login_with_session(text)
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public._get_student_id_from_portal_session(text)
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.get_student_avatar_state(text)
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.save_student_avatar_selection(text, uuid)
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.get_student_my_leadership(text)
    FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON FUNCTION
    public.revoke_student_portal_session(text)
    FROM PUBLIC, anon, authenticated, service_role;

-- Browser roles may log in, use avatar operations, and revoke their
-- own bearer token. They cannot invoke the internal validation helper.
GRANT EXECUTE ON FUNCTION
    public.student_portal_login_with_session(text)
    TO anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.get_student_avatar_state(text)
    TO anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.save_student_avatar_selection(text, uuid)
    TO anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.get_student_my_leadership(text)
    TO anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.revoke_student_portal_session(text)
    TO anon, authenticated;

COMMIT;
