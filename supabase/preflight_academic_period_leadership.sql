-- Read-only preflight for academic-period Aggregate Points and leadership.
-- Run only after selecting project temmy-smart-classroom-test
-- (Supabase ref askhdgmjqezvwavfhqzj) in the dashboard and SQL Editor.
-- This script contains SELECT statements only. It does not change schema or data.

-- 1. Operator-visible connection metadata. Confirm the Dashboard project/ref separately;
-- PostgreSQL database name alone does not identify a Supabase project.
select current_database() as database_name,
       current_user as database_role,
       current_setting('TimeZone') as session_timezone,
       now() as checked_at;

-- 2. Required existing tables and columns.
select table_name, ordinal_position, column_name, data_type, udt_name,
       is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and (
    (table_name = 'classes' and column_name in ('id','teacher_id','active'))
    or (table_name = 'students' and column_name in ('id','class_id','first_name','last_name','active'))
    or (table_name = 'teacher_profiles' and column_name = 'id')
    or (table_name = 'point_transactions' and column_name in (
      'id','student_id','teacher_id','points','action_type','created_at',
      'reverses_transaction_id','reverses_action_type'
    ))
  )
order by table_name, ordinal_position;

-- 3. Actual deployed points RPC definition; compare with the repository draft.
select p.oid::regprocedure as function_signature,
       p.prosecdef as security_definer,
       p.proconfig as function_settings,
       pg_get_functiondef(p.oid) as function_definition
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

-- 4. Existing user-defined triggers on transaction and student/class tables.
select c.relname as table_name,
       t.tgname as trigger_name,
       pg_get_triggerdef(t.oid, true) as trigger_definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and not t.tgisinternal
  and c.relname in ('point_transactions','students','classes')
order by c.relname, t.tgname;

-- 5. Check whether Supabase CLI migration history is present. This is only a
-- metadata existence check; it does not imply that SQL manually run in the
-- Dashboard SQL Editor was or was not executed.
select to_regclass('supabase_migrations.schema_migrations')
  as supabase_cli_migration_history_table;

-- 6. Existing period/leadership objects (expected to be absent before migrations).
select to_regclass('public.class_academic_periods') as class_academic_periods,
       to_regclass('public.class_period_student_aggregate_points') as period_points,
       to_regclass('public.class_period_point_events') as period_point_events,
       to_regclass('public.class_period_leadership_roles') as leadership_roles,
       to_regclass('public.student_leadership_appointments') as leadership_appointments;

-- 7. Existing RLS and policy posture for the ledger tables. Do not weaken existing
-- policies or add browser-role table access as part of this feature.
select c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced,
       p.polname as policy_name,
       p.polcmd as command
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
left join pg_policy p on p.polrelid = c.oid
where n.nspname = 'public'
  and c.relname in (
    'point_transactions','student_point_accounts',
    'student_point_operation_requests'
  )
order by c.relname, p.polname;

-- 8. Confirm browser roles cannot mutate the transaction history directly.
-- Expected after the new migration: INSERT/UPDATE/DELETE are false for anon/authenticated.
select
  has_table_privilege('anon', 'public.point_transactions', 'SELECT') as anon_can_select_history,
  has_table_privilege('anon', 'public.point_transactions', 'INSERT') as anon_can_insert_history,
  has_table_privilege('authenticated', 'public.point_transactions', 'SELECT') as authenticated_can_select_history,
  has_table_privilege('authenticated', 'public.point_transactions', 'INSERT') as authenticated_can_insert_history,
  has_table_privilege('authenticated', 'public.point_transactions', 'UPDATE') as authenticated_can_update_history,
  has_table_privilege('authenticated', 'public.point_transactions', 'DELETE') as authenticated_can_delete_history;

-- 9. Existing function grants for the points RPC.
select p.oid::regprocedure as function_signature,
       r.rolname as grantee,
       has_function_privilege(r.rolname, p.oid, 'EXECUTE') as can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
cross join pg_roles r
where n.nspname = 'public'
  and p.proname = 'record_student_point_transactions'
  and r.rolname in ('anon','authenticated')
order by r.rolname;
