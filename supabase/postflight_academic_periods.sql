-- Read-only postflight for migration 20261219000100.
-- Run only in project temmy-smart-classroom-test / askhdgmjqezvwavfhqzj.
-- All statements are SELECTs; this file does not modify schema or data.

-- 1. Required objects exist.
select
  to_regclass('public.class_academic_periods') as class_academic_periods,
  to_regclass('public.class_period_student_aggregate_points') as period_points,
  to_regclass('public.class_period_point_events') as period_point_events,
  to_regclass('public.class_period_audit_events') as period_audit_events;

-- 2. Core table security: RLS must be enabled on every new table.
select
  c.relname as table_name,
  c.relrowsecurity as rls_enabled,
  c.relforcerowsecurity as rls_forced,
  pg_get_userbyid(c.relowner) as table_owner
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in (
    'class_academic_periods',
    'class_period_student_aggregate_points',
    'class_period_point_events',
    'class_period_audit_events'
  )
order by c.relname;

-- 3. No direct browser-role table privileges should exist on new tables.
select
  table_name,
  has_table_privilege('anon', format('public.%I', table_name), 'SELECT') as anon_select,
  has_table_privilege('anon', format('public.%I', table_name), 'INSERT') as anon_insert,
  has_table_privilege('authenticated', format('public.%I', table_name), 'SELECT') as authenticated_select,
  has_table_privilege('authenticated', format('public.%I', table_name), 'INSERT') as authenticated_insert,
  has_table_privilege('authenticated', format('public.%I', table_name), 'UPDATE') as authenticated_update,
  has_table_privilege('authenticated', format('public.%I', table_name), 'DELETE') as authenticated_delete
from (
  values
    ('class_academic_periods'),
    ('class_period_student_aggregate_points'),
    ('class_period_point_events'),
    ('class_period_audit_events')
) as t(table_name)
order by table_name;

-- 4. The new triggers must be present exactly once.
select
  c.relname as table_name,
  t.tgname as trigger_name,
  pg_get_triggerdef(t.oid, true) as trigger_definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and not t.tgisinternal
  and (
    (c.relname = 'class_academic_periods'
      and t.tgname = 'class_academic_periods_guard_overlap')
    or
    (c.relname = 'point_transactions'
      and t.tgname = 'point_transactions_apply_class_period_aggregate')
  )
order by c.relname, t.tgname;

-- 5. New teacher RPCs: SECURITY DEFINER, empty search_path, authenticated only.
select
  p.oid::regprocedure as function_signature,
  pg_get_userbyid(p.proowner) as function_owner,
  p.prosecdef as security_definer,
  p.proconfig as function_settings,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'teacher_list_class_academic_periods',
    'teacher_save_class_academic_period',
    'teacher_get_class_period_student_scores'
  )
order by p.proname, p.oid::regprocedure::text;

-- 6. Existing transaction table privileges: preserve authenticated SELECT,
-- but anon SELECT and browser-role INSERT/UPDATE/DELETE must be false.
select
  has_table_privilege('anon', 'public.point_transactions', 'SELECT') as anon_select,
  has_table_privilege('anon', 'public.point_transactions', 'INSERT') as anon_insert,
  has_table_privilege('authenticated', 'public.point_transactions', 'SELECT') as authenticated_select,
  has_table_privilege('authenticated', 'public.point_transactions', 'INSERT') as authenticated_insert,
  has_table_privilege('authenticated', 'public.point_transactions', 'UPDATE') as authenticated_update,
  has_table_privilege('authenticated', 'public.point_transactions', 'DELETE') as authenticated_delete;

-- 7. Existing trusted writers must remain present, postgres-owned, SECURITY DEFINER,
-- and callable only by authenticated (not anon).
select
  p.oid::regprocedure as function_signature,
  pg_get_userbyid(p.proowner) as function_owner,
  p.prosecdef as security_definer,
  p.proconfig as function_settings,
  has_table_privilege(pg_get_userbyid(p.proowner),
    'public.point_transactions', 'INSERT') as owner_can_insert,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'record_student_point_transactions',
    'purchase_marketplace_reward',
    'refund_marketplace_purchase',
    'record_student_punctuality'
  )
order by p.proname, p.oid::regprocedure::text;

-- 8. Existing student point-account trigger must remain unchanged/present.
select
  c.relname as table_name,
  t.tgname as trigger_name,
  pg_get_triggerdef(t.oid, true) as trigger_definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and not t.tgisinternal
  and c.relname = 'students'
  and t.tgname = 'initialise_student_point_account_after_insert';
