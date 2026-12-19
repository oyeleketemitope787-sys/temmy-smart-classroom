-- Temmy Smart Classroom — Production schema and security preflight
-- READ-ONLY. SELECT/catalog inspection only; this file contains no writes.
--
-- IMPORTANT:
-- 1. Do not run against TEST.
-- 2. Before running, confirm the Supabase Dashboard visibly shows the separate
--    project named "temmy-smart-classroom" and record its exact project ref.
-- 3. The Production project was last reported paused. Do not resume it without
--    the user's explicit approval. This script does not resume or modify a project.
-- 4. PostgreSQL output alone does not prove the Supabase project name/ref.

-- 1. Operator-visible connection context. Compare the project name/ref in the
--    Dashboard separately before trusting any result.
select current_database() as database_name,
       current_user as executing_role,
       current_schema() as current_schema,
       current_setting('TimeZone') as session_timezone,
       current_setting('server_version') as postgres_version,
       now() as checked_at;

-- 2. Presence and security posture of the existing and proposed application tables.
select n.nspname as schema_name,
       c.relname as relation_name,
       c.relkind as relation_kind,
       pg_get_userbyid(c.relowner) as relation_owner,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname in ('public','private')
  and c.relname = any(array[
    'teacher_profiles','classes','students','student_access',
    'point_transactions','student_point_accounts',
    'student_point_operation_requests','marketplace_rewards','purchases',
    'marketplace_purchase_requests','punctuality_records',
    'class_activities','student_activity_records',
    'class_academic_periods','class_period_student_aggregate_points',
    'class_period_point_events','class_period_audit_events',
    'class_period_leadership_roles','student_leadership_appointments',
    'student_portal_sessions','avatar_library','student_avatar_selections'
  ])
order by n.nspname, c.relname;

-- 3. Relevant columns, types and defaults. This is metadata only.
select table_schema, table_name, ordinal_position, column_name,
       data_type, udt_name, is_nullable, column_default
from information_schema.columns
where table_schema in ('public','private')
  and table_name = any(array[
    'teacher_profiles','classes','students','student_access',
    'point_transactions','student_point_accounts',
    'student_point_operation_requests','marketplace_rewards','purchases',
    'marketplace_purchase_requests','punctuality_records',
    'class_activities','student_activity_records',
    'class_academic_periods','class_period_student_aggregate_points',
    'class_period_point_events','class_period_audit_events',
    'class_period_leadership_roles','student_leadership_appointments',
    'student_portal_sessions','avatar_library','student_avatar_selections'
  ])
order by table_schema, table_name, ordinal_position;

-- 4. Constraints on the core points, class-period and leadership relations.
select n.nspname as schema_name, t.relname as table_name,
       con.conname as constraint_name, con.contype as constraint_type,
       pg_get_constraintdef(con.oid, true) as definition
from pg_constraint con
join pg_class t on t.oid = con.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname in ('public','private')
  and t.relname = any(array[
    'classes','students','point_transactions','student_point_accounts',
    'student_point_operation_requests','purchases','marketplace_purchase_requests',
    'class_academic_periods','class_period_student_aggregate_points',
    'class_period_point_events','class_period_leadership_roles',
    'student_leadership_appointments','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by n.nspname, t.relname, con.contype, con.conname;

-- 5. RLS policies on the affected relations.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname in ('public','private')
  and tablename = any(array[
    'teacher_profiles','classes','students','student_access',
    'point_transactions','student_point_accounts',
    'student_point_operation_requests','marketplace_rewards','purchases',
    'marketplace_purchase_requests','punctuality_records',
    'class_activities','student_activity_records',
    'class_academic_periods','class_period_student_aggregate_points',
    'class_period_point_events','class_period_audit_events',
    'class_period_leadership_roles','student_leadership_appointments',
    'student_portal_sessions','avatar_library','student_avatar_selections'
  ])
order by schemaname, tablename, policyname;

-- 6. User-defined triggers on the affected relations.
select n.nspname as schema_name, c.relname as table_name,
       t.tgname as trigger_name,
       pg_get_triggerdef(t.oid, true) as trigger_definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where not t.tgisinternal
  and n.nspname in ('public','private')
  and c.relname = any(array[
    'students','classes','point_transactions','student_access',
    'class_academic_periods','student_leadership_appointments'
  ])
order by n.nspname, c.relname, t.tgname;

-- 7. Definitions, owners, SECURITY DEFINER status, search_path and browser-role
--    EXECUTE privileges for the legacy point/access functions and new features.
select p.oid::regprocedure as function_signature,
       pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer,
       p.provolatile as volatility,
       p.proconfig as function_settings,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname = any(array[
    'record_student_point_transactions',
    'purchase_marketplace_reward',
    'refund_marketplace_purchase',
    'record_student_punctuality',
    'get_teacher_student_point_accounts',
    'get_student_point_account_summary',
    'verify_student_access_code',
    'get_student_point_history',
    'teacher_list_class_academic_periods',
    'teacher_save_class_academic_period',
    'teacher_get_class_period_student_scores',
    'teacher_set_period_leadership_role_title',
    'teacher_appoint_period_leader',
    'teacher_end_period_leadership_appointment',
    'teacher_get_period_leadership_summary',
    'student_portal_login_with_session',
    'get_student_avatar_state',
    'save_student_avatar_selection',
    'revoke_student_portal_session'
  ])
order by p.proname, p.oid::regprocedure::text;

-- 8. Effective table privileges for anon/authenticated on existing relevant tables.
select n.nspname as schema_name, c.relname as table_name,
       r.rolname as grantee,
       has_table_privilege(r.oid, c.oid, 'SELECT') as can_select,
       has_table_privilege(r.oid, c.oid, 'INSERT') as can_insert,
       has_table_privilege(r.oid, c.oid, 'UPDATE') as can_update,
       has_table_privilege(r.oid, c.oid, 'DELETE') as can_delete
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join pg_roles r
where n.nspname in ('public','private')
  and c.relkind in ('r','p')
  and c.relname = any(array[
    'point_transactions','student_point_accounts',
    'student_point_operation_requests','class_academic_periods',
    'class_period_student_aggregate_points','class_period_point_events',
    'class_period_audit_events','class_period_leadership_roles',
    'student_leadership_appointments','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
  and r.rolname in ('anon','authenticated','service_role','postgres')
order by n.nspname, c.relname, r.rolname;

-- 9. Migration-history existence check. If this relation exists, inspect its
--    contents separately; do not assume that manual SQL is represented there.
select to_regclass('supabase_migrations.schema_migrations')
  as supabase_cli_migration_history_table;

-- 10. Confirm the canonical time-zone names needed by the release policy exist.
--     The result does not decide which zone should govern each class.
select name
from pg_timezone_names
where name in ('UTC','Asia/Muscat','Europe/London','Africa/Lagos')
order by name;

-- End of read-only Production preflight. No schema/data has been changed.
