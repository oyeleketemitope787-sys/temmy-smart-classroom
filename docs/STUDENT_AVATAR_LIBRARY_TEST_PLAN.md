# Student Avatar Library — TEST implementation and verification plan

**Target:** `temmy-smart-classroom-test` / `askhdgmjqezvwavfhqzj` only  
**Frontend:** separate TEST site, Pages branch `feature/student-avatar-library`  
**Status:** review candidate prepared; database migration not yet applied  
**Production:** untouched and out of scope

## Included

- 12 locally hosted WebP avatar assets under `assets/student-avatars/`.
- Student dashboard avatar display and “Change Avatar” picker.
- One saved avatar selection per student.
- Server-side session-token operations. Raw tokens are returned once, kept in browser memory and never stored in browser localStorage; only SHA-256 token hashes are stored in `student_portal_sessions`.
- Default avatar: Blue Hoodie.
- Students cannot upload artwork or directly read/write avatar tables. All data operations use narrow SECURITY DEFINER RPCs.
- Session revocation on logout, credential deactivation/hash change, credential-row deletion and student deactivation.

## Reviewed SQL files

1. `supabase/review-drafts/20261220000200_student_avatar_library.sql`
   - Creates the approved avatar catalogue and per-student selection.
   - Creates a separate student login function which reuses the existing `verify_student_access_code(text)` identity check and the existing `student_portal_sessions` table.
   - Adds session validation, get/save avatar RPCs, logout revocation and lifecycle revocation triggers.
   - Uses 12-hour session lifetime to match the already-existing `student_portal_sessions` exact-expiry constraint.
   - Does not replace or modify `verify_student_access_code(text)`, the old `student_portal_login(text)`, the existing access-code generator, points, classes, activities, games, messages or marketplace functions.
2. `supabase/review-drafts/20261220000300_student_avatar_catalogue_seed.sql`
   - Inserts 12 pre-approved catalogue rows only if the catalogue is empty.
   - Sets Blue Hoodie as the sole active default.

Both files remain in `review-drafts`, not `supabase/migrations`. Do not execute before the read-only preflight and explicit user approval.

## Mandatory preflight

Run `supabase/preflight_student_avatar_library.sql` in the SQL Editor after confirming the project name and ref in the Supabase Dashboard. Review:
- exact `student_portal_sessions` columns and its fixed 12-hour constraint;
- table owner, RLS, policies, indexes and anon/authenticated/service_role grants;
- existing triggers on `student_access`, `students`, `student_portal_sessions` and `classes`;
- existing login, access-code, cleanup and deactivation function definitions/grants;
- absence of avatar tables/functions/triggers with conflicting names.

Any unexpected same-name object or incompatible session constraint is a stop condition. Do not drop or replace an existing trigger/function to force the migration through.

## Controlled TEST installation

After reviewing preflight:
1. Run the avatar schema/session migration by itself in TEST.
2. Confirm it completes successfully before proceeding.
3. Run the catalogue seed separately.
4. Run postflight checks for two new tables, RLS, zero direct browser table privileges, expected function owners/search_path/grants, three lifecycle triggers and exactly 12 active catalogue rows with one active default.
5. Do not insert student avatar selections manually; exercise them through the live student portal.

## Browser acceptance tests

Use a dedicated QA student and their current access code. Do not post access codes or tokens in chat.

1. Correct access code logs the student into the portal and the avatar welcome panel displays Blue Hoodie by default.
2. All 12 catalogue images load; no broken image paths or external image hosts.
3. Selecting a different avatar saves and remains selected after logout and a fresh login.
4. A second QA student can select a different avatar; each selection remains independent.
5. Invalid/unknown access code does not return a student identity, session token or avatar data.
6. Expired, revoked, malformed or random session tokens cannot read the avatar catalogue or save a selection.
7. Logout revokes the current session; replaying the old token fails.
8. Updating/deactivating a student's access credential revokes outstanding avatar sessions. Deleting the access row also revokes sessions. Deactivating the student revokes sessions.
9. Direct anon/authenticated table access to `avatar_library` and `student_avatar_selections` is denied.
10. Existing student portal history, points, activities, assessments, Smart Games and messages continue to work after the login function switches to the session-issuing RPC.
11. Refresh during avatar browsing requires re-entry of the access code because the raw token is deliberately memory-only; no token is persisted to localStorage.
12. Regression-check the existing student access-code workflow and teacher credential display/copy/regeneration.

## Authentication boundary

The existing TEST `verify_student_access_code(text)` definition was previously inspected and does not enforce `student_access.expires_at`, `locked_until` or `failed_attempt_count`. This avatar work intentionally reuses its existing verification behaviour and does not change those controls. Do not represent this feature as fixing or newly enforcing access-code expiry/lockout; that is a separate security decision requiring its own review and approval.

## Personal leadership display

- The student leadership card appears only when the verified session's own student has an unended appointment in an active academic period in their current class.
- The card shows only the student's own role title, crown, ACTIVE label and the character quote: "Leadership is... Doing what is right, showing respect, taking responsibility and setting a good example every day. A true leader leads by example."
- Students with no current appointment see no leadership card and are not shown a directory, classmate names, classmate roles or leadership history.
- The session-bound RPC accepts only a session token, not a student ID. Its response contains only `role_key` and the student's own `title`.
- Test Class Captain, Disciplinary Prefect and both Sanitary Prefect roles. All appointed leaders receive the personal crown and quote; the title uses the teacher-approved snapshot.
- After ending or replacing an appointment, log out and back in: the former holder must no longer see the card and the new holder must see their own title. A closed/inactive period must not show the card.
- Math Champion remains the existing Aggregate Points reward level and is not changed by leadership assignment. The leadership crown and Math Champion reward remain separate.
- Verify two students in the same class: each session can retrieve only its own role, and neither response nor UI contains the other student's identity or role.

## Existing TEST installation and targeted leadership-card patch

A read-only TEST diagnostic confirmed that `avatar_library`, `student_avatar_selections` and `student_portal_sessions` already exist, owned by postgres and with RLS enabled. It confirmed 12 active catalogue rows, exactly one active default, and 2 saved student selections. Preserve both saved selections. Existing avatar login, avatar-state, save-selection, logout and private session-validation functions are present. Direct anon/authenticated/service_role table privileges on the avatar/session tables are all false.

The preflight did not find `get_student_my_leadership(text)`. Do not run the all-in-one avatar/session migration or catalogue seed against this existing installation: the tables and functions already exist and the seed has already been applied.

Use the narrow additive patch `supabase/review-drafts/20261220000400_add_student_personal_leadership_rpc.sql` only. It creates the missing session-bound RPC and grants EXECUTE to anon/authenticated student portal clients. It does not create or alter tables, saved selections, existing avatar RPCs, access-code verification or expiry behaviour. The patch stops if dependencies are absent or if the target function already exists.

After the patch, run the read-only `supabase/postflight_student_avatar_library.sql`. Confirm the personal RPC is postgres-owned SECURITY DEFINER, has `search_path=pg_catalog`, is not executable by PUBLIC/service_role, is executable by anon/authenticated, and returns only the current session student's `role_key` and `title`.

## Completion gate

The feature is complete only after the database preflight, migration, seed, security postflight, student browser tests and regression tests above pass on TEST. No Production database or website changes are included.
