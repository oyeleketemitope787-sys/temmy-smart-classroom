-- Classroom Rules — TEST-only read-only postflight
-- Run only after the approved Classroom Rules migration succeeds in TEST.

SELECT jsonb_build_object(
  'tables', (
    SELECT jsonb_agg(jsonb_build_object(
      'table',c.relname,
      'owner',pg_get_userbyid(c.relowner),
      'rls_enabled',c.relrowsecurity,
      'rls_forced',c.relforcerowsecurity
    ) ORDER BY c.relname)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public'
      AND c.relname IN ('classroom_rules','student_classroom_rule_acknowledgements')
  ),
  'revision_columns', (
    SELECT jsonb_agg(jsonb_build_object(
      'table',table_name,'column',column_name,'type',data_type
    ) ORDER BY table_name,ordinal_position)
    FROM information_schema.columns
    WHERE table_schema='public'
      AND (
        (table_name='classroom_rules' AND column_name IN ('rules_revision','reminder_revision'))
        OR
        (table_name='student_classroom_rule_acknowledgements'
          AND column_name IN ('acknowledged_rules_revision','acknowledged_reminder_revision','acknowledged_at'))
      )
  ),
  'direct_table_privileges', (
    SELECT jsonb_agg(jsonb_build_object(
      'table',c.relname,
      'role',r.rolname,
      'select',has_table_privilege(r.oid,c.oid,'SELECT'),
      'insert',has_table_privilege(r.oid,c.oid,'INSERT'),
      'update',has_table_privilege(r.oid,c.oid,'UPDATE'),
      'delete',has_table_privilege(r.oid,c.oid,'DELETE')
    ) ORDER BY c.relname,r.rolname)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid=c.relnamespace
    CROSS JOIN pg_roles r
    WHERE n.nspname='public'
      AND c.relname IN ('classroom_rules','student_classroom_rule_acknowledgements')
      AND r.rolname IN ('anon','authenticated','service_role')
  ),
  'policies', (
    SELECT COALESCE(jsonb_agg(to_jsonb(p)),'[]'::jsonb)
    FROM pg_policies p
    WHERE p.schemaname='public'
      AND p.tablename IN ('classroom_rules','student_classroom_rule_acknowledgements')
  ),
  'class_rules', (
    SELECT jsonb_build_object(
      'rows',count(*),
      'classes',count(DISTINCT class_id),
      'eight_rule_arrays',count(*) FILTER (
        WHERE jsonb_typeof(rules)='array'
          AND jsonb_array_length(rules)=8
      ),
      'invalid_revision_rows',count(*) FILTER (
        WHERE rules_revision<1 OR reminder_revision<0
      ),
      'highest_rules_revision',max(rules_revision),
      'highest_reminder_revision',max(reminder_revision)
    )
    FROM public.classroom_rules
  ),
  'student_acknowledgements', (
    SELECT jsonb_build_object(
      'rows',count(*),
      'students',count(DISTINCT student_id),
      'classes',count(DISTINCT class_id),
      'invalid_revisions',count(*) FILTER (
        WHERE acknowledged_rules_revision<0
           OR acknowledged_reminder_revision<0
           OR acknowledged_at IS NULL
      )
    )
    FROM public.student_classroom_rule_acknowledgements
  ),
  'indexes', (
    SELECT jsonb_agg(jsonb_build_object(
      'name',indexname,
      'definition',indexdef
    ) ORDER BY indexname)
    FROM pg_indexes
    WHERE schemaname='public'
      AND tablename='student_classroom_rule_acknowledgements'
  ),
  'class_seed_trigger', (
    SELECT jsonb_build_object(
      'definition',pg_get_triggerdef(t.oid,true),
      'function_owner',pg_get_userbyid(p.proowner),
      'security_definer',p.prosecdef,
      'settings',p.proconfig,
      'anon_execute',has_function_privilege('anon',p.oid,'EXECUTE'),
      'authenticated_execute',has_function_privilege('authenticated',p.oid,'EXECUTE'),
      'service_role_execute',has_function_privilege('service_role',p.oid,'EXECUTE')
    )
    FROM pg_trigger t
    JOIN pg_proc p ON p.oid=t.tgfoid
    WHERE t.tgrelid='public.classes'::regclass
      AND t.tgname='classes_seed_default_classroom_rules'
      AND NOT t.tgisinternal
  ),
  'functions', (
    SELECT jsonb_agg(jsonb_build_object(
      'signature',p.oid::regprocedure::text,
      'owner',pg_get_userbyid(p.proowner),
      'security_definer',p.prosecdef,
      'volatility',p.provolatile,
      'settings',p.proconfig,
      'anon_execute',has_function_privilege('anon',p.oid,'EXECUTE'),
      'authenticated_execute',has_function_privilege('authenticated',p.oid,'EXECUTE'),
      'service_role_execute',has_function_privilege('service_role',p.oid,'EXECUTE'),
      'public_execute',EXISTS (
        SELECT 1
        FROM aclexplode(COALESCE(p.proacl,acldefault('f',p.proowner))) acl
        WHERE acl.grantee=0 AND acl.privilege_type='EXECUTE'
      )
    ) ORDER BY p.proname)
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname IN (
        'teacher_get_classroom_rules',
        'teacher_save_classroom_rules',
        'teacher_remind_classroom_rules',
        'get_student_classroom_rules',
        'acknowledge_student_classroom_rules',
        'seed_default_classroom_rules'
      )
  ),
  'foreign_keys', (
    SELECT jsonb_agg(jsonb_build_object(
      'table',t.relname,
      'constraint',con.conname,
      'definition',pg_get_constraintdef(con.oid,true)
    ) ORDER BY t.relname,con.conname)
    FROM pg_constraint con
    JOIN pg_class t ON t.oid=con.conrelid
    WHERE t.relnamespace='public'::regnamespace
      AND t.relname IN ('classroom_rules','student_classroom_rule_acknowledgements')
      AND con.contype='f'
  )
) AS classroom_rules_postflight;
