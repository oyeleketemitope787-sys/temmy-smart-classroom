-- Classroom Rules — TEST-only read-only preflight
-- Confirm in Supabase Dashboard: temmy-smart-classroom-test
-- Project reference: askhdgmjqezvwavfhqzj
-- SELECT/catalog inspection only; this script performs no changes.

SELECT jsonb_build_object(
  'connection', jsonb_build_object(
    'database', current_database(),
    'role', current_user,
    'timezone', current_setting('TimeZone'),
    'checked_at', now()
  ),
  'expected_project', jsonb_build_object(
    'name', 'temmy-smart-classroom-test',
    'reference', 'askhdgmjqezvwavfhqzj'
  ),
  'dependencies', jsonb_build_object(
    'classes_table', to_regclass('public.classes'),
    'students_table', to_regclass('public.students'),
    'student_sessions_table', to_regclass('public.student_portal_sessions'),
    'student_session_helper', to_regprocedure('public._get_student_id_from_portal_session(text)')
  ),
  'required_class_columns', (
    SELECT jsonb_agg(a.attname ORDER BY a.attnum)
    FROM pg_attribute a
    WHERE a.attrelid=to_regclass('public.classes')
      AND a.attnum>0
      AND NOT a.attisdropped
      AND a.attname IN ('id','teacher_id','active')
  ),
  'existing_classroom_rules_objects', jsonb_build_object(
    'classroom_rules_table', to_regclass('public.classroom_rules'),
    'acknowledgements_table', to_regclass('public.student_classroom_rule_acknowledgements'),
    'teacher_get', to_regprocedure('public.teacher_get_classroom_rules(uuid)'),
    'teacher_save', to_regprocedure('public.teacher_save_classroom_rules(uuid,jsonb)'),
    'teacher_remind', to_regprocedure('public.teacher_remind_classroom_rules(uuid)'),
    'student_get', to_regprocedure('public.get_student_classroom_rules(text)'),
    'student_acknowledge', to_regprocedure('public.acknowledge_student_classroom_rules(text,bigint,bigint)'),
    'seed_function', to_regprocedure('public.seed_default_classroom_rules()'),
    'seed_trigger', EXISTS (
      SELECT 1
      FROM pg_trigger t
      WHERE t.tgrelid='public.classes'::regclass
        AND t.tgname='classes_seed_default_classroom_rules'
        AND NOT t.tgisinternal
    )
  ),
  'class_counts', jsonb_build_object(
    'all_classes',(SELECT count(*) FROM public.classes),
    'active_classes',(SELECT count(*) FROM public.classes WHERE active IS TRUE),
    'archived_classes',(SELECT count(*) FROM public.classes WHERE active IS FALSE)
  )
) AS classroom_rules_preflight;
