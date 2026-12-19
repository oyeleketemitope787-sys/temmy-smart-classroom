-- Temmy Smart Classroom — Student Avatar Library TEST postflight
-- READ-ONLY. Run only after the separately approved avatar migration and
-- catalogue seed have completed in temmy-smart-classroom-test.
-- Confirm project name/ref in the Dashboard before running.
-- This script performs SELECT/catalog inspection only.

-- 1. Required tables, owner and RLS.
select n.nspname as schema_name,
       c.relname as table_name,
       pg_get_userbyid(c.relowner) as table_owner,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('avatar_library','student_avatar_selections')
order by c.relname;

-- 2. Browser roles must have no direct table privileges.
select c.relname as table_name,
       r.rolname as role_name,
       has_table_privilege(r.oid, c.oid, 'SELECT') as can_select,
       has_table_privilege(r.oid, c.oid, 'INSERT') as can_insert,
       has_table_privilege(r.oid, c.oid, 'UPDATE') as can_update,
       has_table_privilege(r.oid, c.oid, 'DELETE') as can_delete
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join pg_roles r
where n.nspname = 'public'
  and c.relname in ('avatar_library','student_avatar_selections')
  and r.rolname in ('anon','authenticated','service_role')
order by c.relname, r.rolname;

-- 3. The student_portal_sessions fixed 12-hour expiry constraint must exist.
select con.conname,
       pg_get_constraintdef(con.oid, true) as definition
from pg_constraint con
where con.conrelid = 'public.student_portal_sessions'::regclass
  and con.conname = 'student_portal_sessions_fixed_expiry';

-- 4. New RPCs must be postgres-owned SECURITY DEFINER functions with a
--    pg_catalog-only search_path. Public/service_role execution is revoked;
--    anon/authenticated execution is granted only to the four browser RPCs.
select p.oid::regprocedure as function_signature,
       pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer,
       p.proconfig as function_settings,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_execute,
       EXISTS (
         SELECT 1
         FROM aclexplode(COALESCE(p.proacl, acldefault('f', p.proowner))) acl
         WHERE acl.grantee = 0
           AND acl.privilege_type = 'EXECUTE'
       ) as public_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'student_portal_login_with_session',
    '_get_student_id_from_portal_session',
    'get_student_avatar_state',
    'get_student_my_leadership',
    'save_student_avatar_selection',
    'revoke_student_portal_session',
    'revoke_student_portal_sessions_on_credential_change',
    'revoke_student_portal_sessions_on_credential_delete',
    'revoke_student_portal_sessions_on_student_deactivation'
  )
order by p.proname, p.oid::regprocedure::text;

-- 5. Required lifecycle triggers. Expect credential UPDATE, credential DELETE
--    and student deactivation revocation triggers.
select c.relname as table_name,
       t.tgname as trigger_name,
       pg_get_triggerdef(t.oid, true) as trigger_definition,
       pg_get_userbyid(p.proowner) as trigger_function_owner,
       p.prosecdef as trigger_function_security_definer,
       p.proconfig as trigger_function_settings
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
join pg_proc p on p.oid = t.tgfoid
where not t.tgisinternal
  and n.nspname = 'public'
  and t.tgname in (
    'student_access_revoke_portal_sessions',
    'student_access_revoke_portal_sessions_on_delete',
    'student_deactivation_revoke_portal_sessions'
  )
order by c.relname, t.tgname;

-- 6. Catalogue integrity. Expected: 12 active rows, exactly one active
--    default, no duplicate asset path and all paths use the local WebP folder.
select count(*) as catalogue_rows,
       count(*) filter (where active) as active_catalogue_rows,
       count(*) filter (where active and is_default) as active_defaults,
       count(*) filter (
         where asset_path !~ '^assets/student-avatars/[A-Za-z0-9_-]+[.]webp$'
       ) as invalid_asset_paths,
       count(distinct slug) as distinct_slugs,
       count(distinct asset_path) as distinct_asset_paths
from public.avatar_library;

-- 7. Expected catalogue entries and display order.
select slug, display_name, asset_path, active, is_default, display_order
from public.avatar_library
order by display_order, slug;

-- 8. Selection count only; do not expose student IDs or profile data.
select count(*) as student_avatar_selection_rows
from public.student_avatar_selections;

-- 9. Session records: only counts/status, never token hashes or student IDs.
select count(*) as total_session_rows,
       count(*) filter (where revoked_at is null and expires_at > now()) as active_unexpired_sessions,
       count(*) filter (where revoked_at is not null) as revoked_sessions,
       count(*) filter (where expires_at <= now()) as expired_sessions,
       count(*) filter (where token_hash !~ '^[0-9a-f]{64}$') as invalid_token_hash_rows
from public.student_portal_sessions;

-- End of read-only postflight.
