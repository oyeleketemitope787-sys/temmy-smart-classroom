-- Temmy Smart Classroom — Classroom Rules (TEST only)
-- Implements the approved eight general classroom rules in both portals.
-- Each class has its own editable wording; the order and rule IDs stay fixed.
-- Deleting a class deletes its classroom_rules row through ON DELETE CASCADE.
-- No points, leadership appointments, student credentials or other features change.

BEGIN;

DO $preflight$
BEGIN
    IF to_regclass('public.classes') IS NULL
       OR to_regclass('public.students') IS NULL
       OR to_regclass('public.student_portal_sessions') IS NULL
    THEN
        RAISE EXCEPTION 'Required classes, students or student portal sessions table is missing.';
    END IF;

    IF to_regprocedure('public._get_student_id_from_portal_session(text)') IS NULL THEN
        RAISE EXCEPTION 'Required private student session validation helper is missing.';
    END IF;

    IF to_regclass('public.classroom_rules') IS NOT NULL THEN
        RAISE EXCEPTION 'public.classroom_rules already exists. Inspect it before applying this patch.';
    END IF;

    IF to_regprocedure('public.teacher_get_classroom_rules(uuid)') IS NOT NULL
       OR to_regprocedure('public.teacher_save_classroom_rules(uuid,jsonb)') IS NOT NULL
       OR to_regprocedure('public.get_student_classroom_rules(text)') IS NOT NULL
       OR to_regprocedure('public.seed_default_classroom_rules()') IS NOT NULL
    THEN
        RAISE EXCEPTION 'A Classroom Rules function already exists. Inspect it before applying this patch.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_trigger
        WHERE tgname = 'classes_seed_default_classroom_rules'
          AND NOT tgisinternal
    ) THEN
        RAISE EXCEPTION 'Trigger classes_seed_default_classroom_rules already exists. Inspect it before applying this patch.';
    END IF;
END;
$preflight$;

-- DESIGN REVISION REQUIRED BEFORE EXECUTION:
-- Add rules_revision/reminder_revision and a minimal student-per-class
-- acknowledgement table/RPCs to support first-login and teacher reminders.
-- This draft is intentionally not ready to execute.
CREATE TABLE public.classroom_rules (
    class_id uuid PRIMARY KEY
        REFERENCES public.classes(id) ON DELETE CASCADE,
    rules jsonb NOT NULL,
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT classroom_rules_eight_items_check
      CHECK (
        CASE
          WHEN jsonb_typeof(rules) = 'array'
          THEN jsonb_array_length(rules) = 8
          ELSE false
        END
      )
);

ALTER TABLE public.classroom_rules ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.classroom_rules
    FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.seed_default_classroom_rules()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
    INSERT INTO public.classroom_rules (class_id, rules)
    VALUES (
        NEW.id,
        '[{"id":"be-kind-and-respectful","title":"Be Kind and Respectful","description":"Treat everyone with kindness. Use polite words and good manners."},{"id":"listen-carefully","title":"Listen Carefully","description":"Give your full attention when the teacher or a classmate is speaking."},{"id":"be-prepared","title":"Be Prepared","description":"Come to class on time with your books, materials and a positive attitude."},{"id":"participate-actively","title":"Participate Actively","description":"Ask questions, share your ideas and do your best."},{"id":"think-positively","title":"Think Positively","description":"Mistakes are part of learning. Keep trying and never give up."},{"id":"keep-classroom-clean","title":"Keep Our Classroom Clean","description":"Take care of our classroom and use materials responsibly."},{"id":"work-cooperatively","title":"Work Cooperatively","description":"Be a good teammate. Support and encourage your classmates."},{"id":"do-your-best","title":"Do Your Best","description":"Set goals, stay focused and always strive to improve."}]'::jsonb
    )
    ON CONFLICT (class_id) DO NOTHING;

    RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.seed_default_classroom_rules()
    FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER classes_seed_default_classroom_rules
AFTER INSERT ON public.classes
FOR EACH ROW
EXECUTE FUNCTION public.seed_default_classroom_rules();

-- Populate the approved rules for existing classes without overwriting any row.
INSERT INTO public.classroom_rules (class_id, rules)
SELECT c.id, '[{"id":"be-kind-and-respectful","title":"Be Kind and Respectful","description":"Treat everyone with kindness. Use polite words and good manners."},{"id":"listen-carefully","title":"Listen Carefully","description":"Give your full attention when the teacher or a classmate is speaking."},{"id":"be-prepared","title":"Be Prepared","description":"Come to class on time with your books, materials and a positive attitude."},{"id":"participate-actively","title":"Participate Actively","description":"Ask questions, share your ideas and do your best."},{"id":"think-positively","title":"Think Positively","description":"Mistakes are part of learning. Keep trying and never give up."},{"id":"keep-classroom-clean","title":"Keep Our Classroom Clean","description":"Take care of our classroom and use materials responsibly."},{"id":"work-cooperatively","title":"Work Cooperatively","description":"Be a good teammate. Support and encourage your classmates."},{"id":"do-your-best","title":"Do Your Best","description":"Set goals, stay focused and always strive to improve."}]'::jsonb
FROM public.classes AS c
ON CONFLICT (class_id) DO NOTHING;

CREATE FUNCTION public.teacher_get_classroom_rules(
    p_class_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_teacher_id uuid := auth.uid();
    v_result jsonb;
BEGIN
    IF v_teacher_id IS NULL THEN
        RAISE EXCEPTION 'Teacher authentication is required.';
    END IF;

    IF p_class_id IS NULL THEN
        RAISE EXCEPTION 'A class is required.';
    END IF;

    SELECT jsonb_build_object(
        'class_id', c.id,
        'rules', r.rules,
        'updated_at', r.updated_at
    )
    INTO v_result
    FROM public.classes AS c
    JOIN public.classroom_rules AS r
      ON r.class_id = c.id
    WHERE c.id = p_class_id
      AND c.teacher_id = v_teacher_id
      AND c.active IS TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'The selected active class does not belong to this teacher or has no rules.';
    END IF;

    RETURN v_result;
END;
$function$;

CREATE FUNCTION public.teacher_save_classroom_rules(
    p_class_id uuid,
    p_rules jsonb
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_teacher_id uuid := auth.uid();
    v_expected_ids text[] := ARRAY[
        'be-kind-and-respectful',
        'listen-carefully',
        'be-prepared',
        'participate-actively',
        'think-positively',
        'keep-classroom-clean',
        'work-cooperatively',
        'do-your-best'
    ];
    v_ids text[];
    v_rules jsonb;
BEGIN
    IF v_teacher_id IS NULL THEN
        RAISE EXCEPTION 'Teacher authentication is required.';
    END IF;

    IF p_class_id IS NULL THEN
        RAISE EXCEPTION 'A class is required.';
    END IF;

    PERFORM 1
    FROM public.classes AS c
    WHERE c.id = p_class_id
      AND c.teacher_id = v_teacher_id
      AND c.active IS TRUE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'The selected active class does not belong to this teacher.';
    END IF;

    IF jsonb_typeof(p_rules) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'The classroom rules payload must be an array.';
    END IF;

    IF jsonb_array_length(p_rules) <> 8 THEN
        RAISE EXCEPTION 'Exactly eight classroom rules are required.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_array_elements(p_rules) AS item(value)
        WHERE jsonb_typeof(item.value) IS DISTINCT FROM 'object'
           OR nullif(btrim(item.value->>'id'), '') IS NULL
           OR nullif(btrim(item.value->>'title'), '') IS NULL
           OR length(btrim(item.value->>'title')) > 80
           OR nullif(btrim(item.value->>'description'), '') IS NULL
           OR length(btrim(item.value->>'description')) > 240
    ) THEN
        RAISE EXCEPTION 'Each rule needs a title (1–80 characters) and description (1–240 characters).';
    END IF;

    SELECT array_agg(item.value->>'id' ORDER BY item.ordinality)
    INTO v_ids
    FROM jsonb_array_elements(p_rules)
         WITH ORDINALITY AS item(value, ordinality);

    IF v_ids IS DISTINCT FROM v_expected_ids THEN
        RAISE EXCEPTION 'Rule identity and order are fixed. Edit only the eight titles and descriptions.';
    END IF;

    SELECT jsonb_agg(
        jsonb_build_object(
            'id', item.value->>'id',
            'title', btrim(item.value->>'title'),
            'description', btrim(item.value->>'description')
        )
        ORDER BY item.ordinality
    )
    INTO v_rules
    FROM jsonb_array_elements(p_rules)
         WITH ORDINALITY AS item(value, ordinality);

    INSERT INTO public.classroom_rules (class_id, rules, updated_at)
    VALUES (p_class_id, v_rules, pg_catalog.clock_timestamp())
    ON CONFLICT (class_id) DO UPDATE
      SET rules = EXCLUDED.rules,
          updated_at = EXCLUDED.updated_at;

    RETURN true;
END;
$function$;

CREATE FUNCTION public.get_student_classroom_rules(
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
    v_rules jsonb;
BEGIN
    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT jsonb_build_object('rules', r.rules)
    INTO v_rules
    FROM public.students AS s
    JOIN public.classes AS c
      ON c.id = s.class_id
     AND c.active IS TRUE
    JOIN public.classroom_rules AS r
      ON r.class_id = c.id
    WHERE s.id = v_student_id
      AND s.active IS TRUE;

    RETURN v_rules;
END;
$function$;

REVOKE ALL ON FUNCTION public.teacher_get_classroom_rules(uuid)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.teacher_save_classroom_rules(uuid,jsonb)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.get_student_classroom_rules(text)
    FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.teacher_get_classroom_rules(uuid)
    TO authenticated;
GRANT EXECUTE ON FUNCTION public.teacher_save_classroom_rules(uuid,jsonb)
    TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_student_classroom_rules(text)
    TO anon, authenticated;

COMMENT ON TABLE public.classroom_rules IS
    'One editable eight-rule set per class, visible to that class's teacher and students through scoped RPCs.';

COMMENT ON FUNCTION public.get_student_classroom_rules(text) IS
    'Returns only the classroom rules for the current student session class; never accepts a student or class ID from the client.';

COMMIT;
