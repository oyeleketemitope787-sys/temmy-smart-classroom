-- Temmy Smart Classroom — Student Avatar Library TEST preflight
-- READ-ONLY. Run only against the verified TEST Supabase project:
--   temmy-smart-classroom-test / askhdgmjqezvwavfhqzj
--   project ref askhdgmjqezvwavfhqzj (ap-northeast-1)
-- Do not run this in Production. This file contains SELECT/catalog inspection only.

-- 1. Confirm the active SQL Editor context. Compare the Dashboard project
--    name and URL/ref separately; current_database() alone is not identity.
select current_database() as database_name,
       current_user as executing_role,
       current_setting('TimeZone') as session_timezone,
       now() as checked_at;

-- 2. Required relation presence, owner and RLS state.
select n.nspname as schema_name,
       c.relname as relation_name,
       c.relkind as relation_kind,
       pg_get_userbyid(c.relowner) as relation_owner,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname = any(array[
    'students','classes','student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by c.relname;

-- 3. Exact columns/defaults. The avatar migration expects the existing
--    student_portal_sessions columns listed below; confirm before any write.
select table_name, ordinal_position, column_name,
       data_type, udt_name, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name = any(array[
    'students','classes','student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by table_name, ordinal_position;

-- 4. Constraints and indexes for credentials and portal sessions.
select t.relname as table_name,
       con.conname as constraint_name,
       con.contype as constraint_type,
       pg_get_constraintdef(con.oid, true) as definition
from pg_constraint con
join pg_class t on t.oid = con.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
  and t.relname = any(array[
    'students','classes','student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by t.relname, con.contype, con.conname;

select tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename = any(array[
    'student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by tablename, indexname;

-- 5. Effective browser/service table privileges. Avatar tables must not
--    exist with direct anon/authenticated table access after installation.
select c.relname as table_name,
       pg_get_userbyid(c.relowner) as table_owner,
       r.rolname as role_name,
       has_table_privilege(r.oid, c.oid, 'SELECT') as can_select,
       has_table_privilege(r.oid, c.oid, 'INSERT') as can_insert,
       has_table_privilege(r.oid, c.oid, 'UPDATE') as can_update,
       has_table_privilege(r.oid, c.oid, 'DELETE') as can_delete
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join pg_roles r
where n.nspname = 'public'
  and c.relkind in ('r','p')
  and c.relname = any(array[
    'student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
  and r.rolname in ('anon','authenticated','service_role','postgres')
order by c.relname, r.rolname;

-- 6. RLS policies on credentials/sessions/avatar data.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename = any(array[
    'student_access','student_portal_sessions',
    'avatar_library','student_avatar_selections'
  ])
order by tablename, policyname;

-- 7. User-defined triggers on credential/session lifecycle tables. The new
--    migration plans to add credential-update, credential-delete and
--    student-deactivation revocation triggers. Any same-purpose trigger
--    must be reviewed, not silently replaced.
select c.relname as table_name,
       t.tgname as trigger_name,
       pg_get_triggerdef(t.oid, true) as trigger_definition,
       p.oid::regprocedure as trigger_function,
       pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer,
       p.proconfig as function_settings
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
join pg_proc p on p.oid = t.tgfoid
where not t.tgisinternal
  and n.nspname = 'public'
  and c.relname = any(array[
    'student_access','students','student_portal_sessions','classes'
  ])
order by c.relname, t.tgname;

-- 8. Existing authentication/session functions. Review exact definitions,
--    owners, SECURITY DEFINER search_path and effective grants.
select p.oid::regprocedure as function_signature,
       pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer,
       p.proconfig as function_settings,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_execute,
       pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname = any(array[
    'verify_student_access_code',
    'student_portal_login',
    'generate_student_access_code',
    'deactivate_student',
    'cleanup_student_portal_sessions',
    'student_portal_login_with_session',
    '_get_student_id_from_portal_session',
    'get_student_avatar_state',
    'save_student_avatar_selection',
    'revoke_student_portal_session',
    'revoke_student_portal_sessions_on_credential_change',
    'revoke_student_portal_sessions_on_credential_delete',
    'revoke_student_portal_sessions_on_student_deactivation'
  ])
order by p.proname, p.oid::regprocedure::text;

-- 9. Explicit name-collision checks for the proposed new avatar functions,
--    triggers and tables. Expected before installation: no rows / NULL values.
select
  to_regclass('public.avatar_library') as avatar_library,
  to_regclass('public.student_avatar_selections') as student_avatar_selections,
  to_regprocedure('public.student_portal_login_with_session(text)') as avatar_login_rpc,
  to_regprocedure('public._get_student_id_from_portal_session(text)') as session_helper,
  to_regprocedure('public.get_student_avatar_state(text)') as avatar_state_rpc,
  to_regprocedure('public.save_student_avatar_selection(text,uuid)') as avatar_save_rpc,
  to_regprocedure('public.revoke_student_portal_session(text)') as avatar_logout_rpc;

select c.relname as table_name, t.tgname as trigger_name
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where not t.tgisinternal
  and n.nspname = 'public'
  and t.tgname = any(array[
    'student_access_revoke_portal_sessions',
    'student_access_revoke_portal_sessions_on_delete',
    'student_deactivation_revoke_portal_sessions'
  ])
order by c.relname, t.tgname;

-- 10. Existing avatar catalogue/selection row counts only; no student IDs,
--    names, access codes or token hashes are returned.
select
  case when to_regclass('public.avatar_library') is null then NULL
       else (select count(*) from public.avatar_library) end as avatar_catalogue_rows,
  case when to_regclass('public.student_avatar_selections') is null then NULL
       else (select count(*) from public.student_avatar_selections) end as student_avatar_selection_rows;

-- End of read-only preflight. No schema/data is modified.
