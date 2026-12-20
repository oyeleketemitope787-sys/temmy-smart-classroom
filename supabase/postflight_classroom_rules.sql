-- Classroom Rules — TEST-only read-only postflight
-- Run only after the approved Classroom Rules SQL patch succeeds.

SELECT jsonb_build_object(
  'table', (
    SELECT jsonb_build_object(
      'owner',pg_get_userbyid(c.relowner),
      'rls_enabled',c.relrowsecurity,
      'rls_forced',c.relforcerowsecurity
    )
    FROM pg_class c
    WHERE c.oid='public.classroom_rules'::regclass
  ),
  'direct_table_privileges', (
    SELECT jsonb_agg(jsonb_build_object(
      'role',r.rolname,
      'select',has_table_privilege(r.oid,c.oid,'SELECT'),
      'insert',has_table_privilege(r.oid,c.oid,'INSERT'),
      'update',has_table_privilege(r.oid,c.oid,'UPDATE'),
      'delete',has_table_privilege(r.oid,c.oid,'DELETE')
    ) ORDER BY r.rolname)
    FROM pg_class c CROSS JOIN pg_roles r
    WHERE c.oid='public.classroom_rules'::regclass
      AND r.rolname IN ('anon','authenticated','service_role')
  ),
  'rows', (
    SELECT jsonb_build_object(
      'total',count(*),
      'classes',count(DISTINCT class_id),
      'valid_eight_rule_arrays',count(*) FILTER (
        WHERE jsonb_typeof(rules)='array'
          AND jsonb_array_length(rules)=8
      )
    )
    FROM public.classroom_rules
  ),
  'default_rules', (
    SELECT rules
    FROM public.classroom_rules
    ORDER BY class_id
    LIMIT 1
  ),
  'trigger', (
    SELECT jsonb_build_object(
      'definition',pg_get_triggerdef(t.oid,true),
      'function_owner',pg_get_userbyid(p.proowner),
      'security_definer',p.prosecdef,
      'settings',p.proconfig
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
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public'
      AND p.proname IN (
        'teacher_get_classroom_rules',
        'teacher_save_classroom_rules',
        'get_student_classroom_rules',
        'seed_default_classroom_rules'
      )
  ),
  'no_direct_browser_table_access', (
    SELECT NOT COALESCE(bool_or(
      has_table_privilege(r.oid,c.oid,'SELECT')
      OR has_table_privilege(r.oid,c.oid,'INSERT')
      OR has_table_privilege(r.oid,c.oid,'UPDATE')
      OR has_table_privilege(r.oid,c.oid,'DELETE')
    ),false)
    FROM pg_class c CROSS JOIN pg_roles r
    WHERE c.oid='public.classroom_rules'::regclass
      AND r.rolname IN ('anon','authenticated','service_role')
  )
) AS classroom_rules_postflight;
