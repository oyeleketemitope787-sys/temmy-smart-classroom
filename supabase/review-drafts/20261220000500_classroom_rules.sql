-- Temmy Smart Classroom — Classroom Rules with first-login and teacher reminders
-- TEST ONLY. Target: temmy-smart-classroom-test / askhdgmjqezvwavfhqzj.
-- Do not run in Production.
--
-- Approved behaviour:
-- * Teacher: full-page rules landing after each successful login; Skip for now
--   or Remind Students for one selected class.
-- * Student: full-page rules on first portal entry and after a teacher reminder;
--   student selects I Understand — Continue.
-- * Student acknowledgement state is private and only supports this display flow.
-- * Rules remain available from the student dashboard.
-- * No points, disciplinary actions, acknowledgement reports or push/email/SMS.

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

    IF to_regclass('public.classroom_rules') IS NOT NULL
       OR to_regclass('public.student_classroom_rule_acknowledgements') IS NOT NULL
    THEN
        RAISE EXCEPTION 'A Classroom Rules table already exists. Inspect it before applying this migration.';
    END IF;

    IF to_regprocedure('public.teacher_get_classroom_rules(uuid)') IS NOT NULL
       OR to_regprocedure('public.teacher_save_classroom_rules(uuid,jsonb)') IS NOT NULL
       OR to_regprocedure('public.teacher_remind_classroom_rules(uuid)') IS NOT NULL
       OR to_regprocedure('public.get_student_classroom_rules(text)') IS NOT NULL
       OR to_regprocedure('public.acknowledge_student_classroom_rules(text,bigint,bigint)') IS NOT NULL
       OR to_regprocedure('public.seed_default_classroom_rules()') IS NOT NULL
    THEN
        RAISE EXCEPTION 'A Classroom Rules function already exists. Inspect it before applying this migration.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_trigger
        WHERE tgname = 'classes_seed_default_classroom_rules'
          AND NOT tgisinternal
    ) THEN
        RAISE EXCEPTION 'Trigger classes_seed_default_classroom_rules already exists. Inspect it before applying this migration.';
    END IF;
END;
$preflight$;

CREATE TABLE public.classroom_rules (
    class_id uuid PRIMARY KEY
        REFERENCES public.classes(id) ON DELETE CASCADE,
    rules jsonb NOT NULL,
    rules_revision bigint NOT NULL DEFAULT 1
        CHECK (rules_revision >= 1),
    reminder_revision bigint NOT NULL DEFAULT 0
        CHECK (reminder_revision >= 0),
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

CREATE TABLE public.student_classroom_rule_acknowledgements (
    student_id uuid NOT NULL
        REFERENCES public.students(id) ON DELETE CASCADE,
    class_id uuid NOT NULL
        REFERENCES public.classes(id) ON DELETE CASCADE,
    acknowledged_rules_revision bigint NOT NULL DEFAULT 0
        CHECK (acknowledged_rules_revision >= 0),
    acknowledged_reminder_revision bigint NOT NULL DEFAULT 0
        CHECK (acknowledged_reminder_revision >= 0),
    acknowledged_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (student_id, class_id)
);

-- Supports class-scoped review and efficient ON DELETE CASCADE when a class is removed.
CREATE INDEX student_classroom_rule_acknowledgements_class_idx
    ON public.student_classroom_rule_acknowledgements (class_id, student_id);

ALTER TABLE public.classroom_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_classroom_rule_acknowledgements ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.classroom_rules
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON TABLE public.student_classroom_rule_acknowledgements
    FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.seed_default_classroom_rules()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
BEGIN
    INSERT INTO public.classroom_rules (class_id, rules)
    VALUES (NEW.id, '[{"id":"be-kind-and-respectful","title":"Be Kind and Respectful","description":"Treat everyone with kindness. Use polite words and good manners."},{"id":"listen-carefully","title":"Listen Carefully","description":"Give your full attention when the teacher or a classmate is speaking."},{"id":"be-prepared","title":"Be Prepared","description":"Come to class on time with your books, materials and a positive attitude."},{"id":"participate-actively","title":"Participate Actively","description":"Ask questions, share your ideas and do your best."},{"id":"think-positively","title":"Think Positively","description":"Mistakes are part of learning. Keep trying and never give up."},{"id":"keep-classroom-clean","title":"Keep Our Classroom Clean","description":"Take care of our classroom and use materials responsibly."},{"id":"work-cooperatively","title":"Work Cooperatively","description":"Be a good teammate. Support and encourage your classmates."},{"id":"do-your-best","title":"Do Your Best","description":"Set goals, stay focused and always strive to improve."}]'::jsonb)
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

-- Seed existing classes without overwriting any existing rules or revisions.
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
        'rules_revision', r.rules_revision,
        'reminder_revision', r.reminder_revision,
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

    UPDATE public.classroom_rules
    SET rules = v_rules,
        rules_revision = rules_revision + 1,
        updated_at = pg_catalog.clock_timestamp()
    WHERE class_id = p_class_id
      AND rules IS DISTINCT FROM v_rules;

    RETURN true;
END;
$function$;

CREATE FUNCTION public.teacher_remind_classroom_rules(
    p_class_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_teacher_id uuid := auth.uid();
    v_reminder_revision bigint;
    v_student_count integer;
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

    UPDATE public.classroom_rules
    SET reminder_revision = reminder_revision + 1
    WHERE class_id = p_class_id
    RETURNING reminder_revision INTO v_reminder_revision;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Classroom Rules have not been created for this class.';
    END IF;

    SELECT count(*)::integer
    INTO v_student_count
    FROM public.students AS s
    WHERE s.class_id = p_class_id
      AND s.active IS TRUE;

    RETURN jsonb_build_object(
        'reminder_revision', v_reminder_revision,
        'active_student_count', v_student_count
    );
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
    v_result jsonb;
BEGIN
    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT jsonb_build_object(
        'rules', r.rules,
        'rules_revision', r.rules_revision,
        'reminder_revision', r.reminder_revision,
        'needs_landing', (
            acknowledgement.student_id IS NULL
            OR acknowledgement.acknowledged_reminder_revision < r.reminder_revision
        )
    )
    INTO v_result
    FROM public.students AS s
    JOIN public.classes AS c
      ON c.id = s.class_id
     AND c.active IS TRUE
    JOIN public.classroom_rules AS r
      ON r.class_id = c.id
    LEFT JOIN public.student_classroom_rule_acknowledgements AS acknowledgement
      ON acknowledgement.student_id = s.id
     AND acknowledgement.class_id = c.id
    WHERE s.id = v_student_id
      AND s.active IS TRUE;

    RETURN v_result;
END;
$function$;

CREATE FUNCTION public.acknowledge_student_classroom_rules(
    p_session_token text,
    p_seen_rules_revision bigint,
    p_seen_reminder_revision bigint
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'pg_catalog'
AS $function$
DECLARE
    v_student_id uuid;
    v_class_id uuid;
    v_rules_revision bigint;
    v_reminder_revision bigint;
BEGIN
    v_student_id :=
        public._get_student_id_from_portal_session(p_session_token);

    IF v_student_id IS NULL THEN
        RETURN false;
    END IF;

    IF p_seen_rules_revision IS NULL OR p_seen_rules_revision < 1
       OR p_seen_reminder_revision IS NULL OR p_seen_reminder_revision < 0
    THEN
        RAISE EXCEPTION 'The displayed classroom rule revisions are invalid.';
    END IF;

    SELECT c.id, r.rules_revision, r.reminder_revision
    INTO v_class_id, v_rules_revision, v_reminder_revision
    FROM public.students AS s
    JOIN public.classes AS c
      ON c.id = s.class_id
     AND c.active IS TRUE
    JOIN public.classroom_rules AS r
      ON r.class_id = c.id
    WHERE s.id = v_student_id
      AND s.active IS TRUE
    FOR UPDATE OF r;

    IF NOT FOUND THEN
        RETURN false;
    END IF;

    IF p_seen_rules_revision > v_rules_revision
       OR p_seen_reminder_revision > v_reminder_revision
    THEN
        RAISE EXCEPTION 'The displayed rules are newer than the saved class rules. Refresh the rules and try again.';
    END IF;

    INSERT INTO public.student_classroom_rule_acknowledgements AS existing_ack (
        student_id,
        class_id,
        acknowledged_rules_revision,
        acknowledged_reminder_revision,
        acknowledged_at
    )
    VALUES (
        v_student_id,
        v_class_id,
        p_seen_rules_revision,
        p_seen_reminder_revision,
        pg_catalog.clock_timestamp()
    )
    ON CONFLICT (student_id, class_id) DO UPDATE
    SET acknowledged_rules_revision = GREATEST(
            existing_ack.acknowledged_rules_revision,
            EXCLUDED.acknowledged_rules_revision
        ),
        acknowledged_reminder_revision = GREATEST(
            existing_ack.acknowledged_reminder_revision,
            EXCLUDED.acknowledged_reminder_revision
        ),
        acknowledged_at = EXCLUDED.acknowledged_at;

    RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.teacher_get_classroom_rules(uuid)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.teacher_save_classroom_rules(uuid,jsonb)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.teacher_remind_classroom_rules(uuid)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.get_student_classroom_rules(text)
    FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.acknowledge_student_classroom_rules(text,bigint,bigint)
    FROM PUBLIC, anon, authenticated, service_role;

GRANT EXECUTE ON FUNCTION public.teacher_get_classroom_rules(uuid)
    TO authenticated;
GRANT EXECUTE ON FUNCTION public.teacher_save_classroom_rules(uuid,jsonb)
    TO authenticated;
GRANT EXECUTE ON FUNCTION public.teacher_remind_classroom_rules(uuid)
    TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_student_classroom_rules(text)
    TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.acknowledge_student_classroom_rules(text,bigint,bigint)
    TO anon, authenticated;

COMMENT ON TABLE public.classroom_rules IS
    'One editable eight-rule set per class with rule and reminder revisions.';

COMMENT ON TABLE public.student_classroom_rule_acknowledgements IS
    'Private per-student, per-class acknowledgement revisions used only for first-login and teacher reminder presentation; not a disciplinary record or compliance report.';

COMMENT ON FUNCTION public.get_student_classroom_rules(text) IS
    'Returns the current class rules and whether the current student session must see the first-login or teacher-reminder landing; never accepts a student or class ID.';

COMMENT ON FUNCTION public.acknowledge_student_classroom_rules(text,bigint,bigint) IS
    'Records only the displayed rule and reminder revisions for the student identified by the verified session token.';

COMMIT;
