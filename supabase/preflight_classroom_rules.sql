-- Classroom Rules — TEST-only read-only preflight
-- Confirm dashboard project name and ref: temmy-smart-classroom-test / askhdgmjqezvwavfhqzj.
-- Run before the Classroom Rules migration. This script does not modify data or schema.

SELECT jsonb_build_object(
  'project_target', jsonb_build_object(
    'expected_project', 'temmy-smart-classroom-test',
    'expected_ref', 'askhdgmjqezvwavfhqzj'
  ),
  'dependencies', jsonb_build_object(
    'classes_table', to_regclass('public.classes'),
    'students_table', to_regclass('public.students'),
    'student_sessions_table', to_regclass('public.student_portal_sessions'),
    'session_identity_helper', to_regprocedure('public._get_student_id_from_portal_session(text)')
  ),
  'class_columns', (
    SELECT jsonb_agg(a.attname ORDER BY a.attnum)
    FROM pg_attribute a
    WHERE a.attrelid='public.classes'::regclass
      AND a.attnum>0
      AND NOT a.attisdropped
      AND a.attname IN ('id','teacher_id','active')
  ),
  'existing_rules_objects', jsonb_build_object(
    'table',to_regclass('public.classroom_rules'),
    'teacher_get',to_regprocedure('public.teacher_get_classroom_rules(uuid)'),
    'teacher_save',to_regprocedure('public.teacher_save_classroom_rules(uuid,jsonb)'),
    'student_get',to_regprocedure('public.get_student_classroom_rules(text)'),
    'seed_function',to_regprocedure('public.seed_default_classroom_rules()'),
    'class_seed_trigger', EXISTS (
      SELECT 1 FROM pg_trigger t
      WHERE t.tgrelid='public.classes'::regclass
        AND t.tgname='classes_seed_default_classroom_rules'
        AND NOT t.tgisinternal
    )
  ),
  'existing_class_count', (SELECT count(*) FROM public.classes),
  'active_class_count', (SELECT count(*) FROM public.classes WHERE active IS TRUE)
) AS classroom_rules_preflight;
