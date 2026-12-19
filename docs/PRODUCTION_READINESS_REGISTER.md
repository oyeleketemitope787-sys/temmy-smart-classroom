# Temmy Smart Classroom — Production Readiness Register

**Assessment date:** 2026-12-20  
**Working branch:** `cloud-test`  
**Status:** RELEASE PREPARATION ONLY — **NO-GO for Production deployment today**  
**Scope:** Temmy Smart Classroom only. Temmy Learning Hub remains a separate system.

> This register does not authorize resuming the paused Production Supabase project, running SQL, changing Production settings, merging to the Production branch, or deploying the Production website.

## 1. Environment and source boundaries

| Item | Current evidence | Release treatment |
|---|---|---|
| TEST Supabase | Project `temmy-smart-classroom-test`, ref `askhdgmjqezvwavfhqzj`, region `ap-northeast-1`. The TEST SQL Editor/session and applied migrations are documented in the implementation record. | TEST only. Never reuse its project URL/key for Production. |
| Separate Production Supabase | Project named `temmy-smart-classroom`, region `ap-southeast-1`, last user-supplied dashboard evidence showed it paused. Its project ref has not yet been recorded in this release assessment. | Do not resume or access until explicitly authorised. Confirm project name and ref before any operation. |
| Development source | `oyeleketemitope787-sys/temmy-smart-classroom`, branch `cloud-test`. At assessment it was 383 commits ahead and 2 behind `main`; the branches have diverged. | Continue preparation on `cloud-test`; do not merge the branch wholesale. |
| Existing Production website source | `oyeleketemitope787-sys/temmy-smart-classroom`, branch `main`; root `CNAME` contains `classroom.stgloriousschool.org`. The current `index.html` is an older 46 KB “Temmy Smart Classroom — Final” build. Static inspection found browser `localStorage` usage, no Supabase client/URL, and messaging copy stating that secure cloud authentication/database activation is future work. | Not equivalent to the verified TEST app. Do not treat this branch as a ready-to-launch cloud frontend. Confirm the live Pages source and DNS before cutover. |
| Production repository branch controls | GitHub's branch response reported `protected: false` for `main`, and the repository rulesets endpoint returned an empty list. The integration could not read detailed branch-protection settings (403). | Do not assume `main` is protected. Before launch, an owner should configure required PR review/status checks and block direct pushes. No branch settings were changed in this preparation pass. |
| Deployed TEST frontend | `oyeleketemitope787-sys/temmy-smart-classroom-test`, Pages source branch `feature/student-avatar-library`, root folder. The leadership UI and full-width layout refinements are present on this branch; latest Pages build `50547755992` completed successfully. | Candidate reference implementation for a Production frontend release, not a file to copy unchanged: it contains TEST Supabase URL/publishable key and TEST auth redirect settings. |
| Production domain | The repository CNAME records `classroom.stgloriousschool.org`. | Verify the actual Pages configuration, DNS, HTTPS, authentication redirect allow-list and rollback path before changing anything. |

## 2. TEST database work verified

The following items are recorded as applied to the TEST project, not Production:

### Points foundation

1. `20261125000100_create_student_point_accounts.sql`
2. `20261125000200_add_atomic_point_transaction_rpc.sql`
3. `20261125000300_add_teacher_point_account_summary_rpc.sql`
4. `20261125000400_update_marketplace_purchase_spendable_account.sql`
5. `20261125000500_add_student_point_account_summary_rpc.sql`
6. `20261125000600_route_punctuality_through_point_accounts.sql`

The five initial points migrations and the punctuality integration were applied and behaviour-tested in TEST. The recorded tests include opening-balance reconciliation, Spendable-only marketplace deductions, insufficient-balance rejection, purchase retry/idempotency, point request idempotency, punctuality award/adjustment/unchanged behaviour and rollback checks.

### Academic periods and leadership

7. `20261219000100_create_class_academic_periods_and_period_aggregate.sql`
8. `20261219000200_create_student_leadership_appointments.sql`

Both were applied and exercised in TEST. Recorded QA includes period overlap protection, Aggregate/Spendable separation, positive and activity-score entries, deductions and marketplace isolation, reversal and post-closure reversal, request idempotency, score/event reconciliation, four role seed/appointments, one-role-per-student, role replacement, ended appointment history, title snapshots and audit events.

9. `20261220000100_fix_period_score_rpc_column_qualification.sql`

This was a corrective hotfix applied to TEST after the earlier Migration 1 function produced an ambiguous-column error. The corrected base Migration 1 file on `cloud-test` now contains the qualification. **For a clean Production installation, use the corrected base Migration 1 and do not also run this TEST-only hotfix.** If Production preflight discovers an already-installed older function, reconcile its exact definition and prepare a targeted forward fix instead of blindly applying either file.

The TEST academic-period ledger intentionally does not backfill historical point transactions into periods because those legacy rows do not identify the class at transaction time. New eligible transactions are attributed after the period trigger is installed.

## 3. Migration packaging risks

Two files currently share version prefixes with other migration files:

- `20261125000100_create_student_language_rate_limiter.sql` and `20261125000100_create_student_point_accounts.sql`
- `20261125000300_add_localization_preferences.sql` and `20261125000300_add_teacher_point_account_summary_rpc.sql`

The language rate-limiter and localization files were not part of the documented TEST five-plus-one points migration application. Their application status and release scope are unconfirmed. The rate-limiter file is explicitly marked TEST-project-only; the localization SQL remains a separate draft requiring its own complete review and test evidence.

**Do not include either unconfirmed file in the Production migration batch.** Before adopting Supabase CLI migration deployment, normalise the approved release migrations to unique, strictly ordered version identifiers and reconcile the target project's migration history. The TEST project has no `supabase_migrations.schema_migrations` table in the recorded preflight because the SQL was applied manually in the SQL Editor. Do not run `supabase db push` or assume an empty migration history means an empty schema.

## 4. Production database gates

All of the following must be completed against the separately confirmed Production project before any write:

- Confirm exact Production project name, project ref, region, status and database connection identity from the Supabase Dashboard. The ref is not recorded here.
- Obtain an approved, verified backup/snapshot and document restore/PITR availability, retention and recovery owner. TEST's dashboard previously showed no backups; this says nothing about the Production project's current backup status.
- Run the read-only script `supabase/preflight_production_readiness.sql` and capture its output.
- Compare the Production schema, constraints, indexes, RLS policies, triggers, function owners, SECURITY DEFINER settings, search paths and grants with the expected baseline. Do not infer Production schema from TEST.
- Reconcile every existing student account and legacy point transaction before any Aggregate/Spendable account backfill. Check purchase records against marketplace deduction rows so historical purchases are not double-counted.
- Verify all existing point writers and student access-code/session functions. Preserve existing login verification and student flows; do not change expiry semantics as part of an unrelated release.
- Verify the proposed revocation of direct browser INSERT/UPDATE/DELETE on `point_transactions` cannot break any legitimate writer. Trusted PostgreSQL-owned SECURITY DEFINER functions must retain the underlying INSERT privilege.
- Confirm there is no unexpected pre-existing period/leadership object, trigger or similarly named RPC that would collide or double-count.
- Agree the academic-period date-boundary rule. The current period migration compares transaction dates in UTC; the class-local IANA time-zone policy is not yet reconciled with this implementation. Do not silently assume the database UTC date equals a school's local calendar date.
- Produce a unique, repeatable migration bundle and exact execution order based on the real Production schema/history. Apply one reviewed migration at a time with postflight checks; stop immediately on any unexpected result.

## 5. Frontend and feature-completeness gates

The active TEST frontend is the best current visual reference, but it is not ready to copy directly into Production:

- Replace the TEST Supabase URL and TEST publishable key with the confirmed Production project's public configuration. Do not place a service-role key in browser code.
- Replace the TEST auth redirect URL with the confirmed Production domain and configure the matching Supabase redirect allow-list, site URL and OAuth/email callback settings as applicable.
- Verify production CORS, auth providers, storage buckets, policies, Edge Functions and public assets. TEST data, access codes, tokens and student records must not be copied to Production.
- The Production repository's current `main/index.html` is a localStorage-oriented prototype and is not the current cloud application. Promote the tested application deliberately through a separate release branch/PR; do not merge the 383-commit-diverged `cloud-test` branch wholesale.
- Student Avatar Library UI is present in the active TEST Pages branch, but its backend SQL files are explicitly labelled **REVIEW FILE ONLY — DO NOT EXECUTE**. The review migration defines avatar catalogue/selection and student portal session-token RPCs; the catalogue seed is also a review-only draft. Before the avatar UI is included in Production, either complete separate security review, migration approval, TEST application, seed review and browser tests, or deliberately exclude/disable that unfinished avatar workflow in the Production release.
- The live browser screenshots confirm the Academic Periods & Leadership page, period ranking, four role cards, appointment history and audit history. The layout refinement is deployed to TEST. The candidate-picker interaction and full end-to-end appointment flow still need an explicit browser smoke test.
- Run the final second-teacher authorization test for period/leadership reads and changes. The current QA class evidence is from one teacher.
- Complete the agreed regression suite across teacher login, student access-code login, class/student management, point award/undo, activity scoring, punctuality, marketplace purchase/refund, transaction history, reports, student portal, class deletion and the existing Games/Activities workflows.
- Keep class transfer out of Temmy Smart Classroom scope; it belongs to Temmy Learning Hub.

## 6. Suggested controlled release sequence

1. Confirm the intended Production website/repository and exact paused Supabase project identity.
2. Confirm backups and a tested recovery method before any schema/data write.
3. Run the Production read-only preflight. Reconcile schema, legacy points, function definitions, grants, RLS, triggers and migration history.
4. Resolve UTC versus class-local period date boundaries and final feature scope (including Student Avatar Library).
5. Prepare a unique, reviewed Production migration bundle. Use the corrected base academic-period migration; exclude the TEST-only hotfix on a clean install.
6. Create a Production-specific frontend release branch from the tested TEST frontend, replacing only environment configuration and any features not approved for launch. Preserve the current Production site and its rollback commit.
7. Apply migrations to Production in the approved order, one at a time, with an immediate postflight and reconciliation after each stage.
8. Deploy the Production frontend only after database functions, grants, storage/auth settings and smoke tests are ready.
9. Run post-deploy smoke tests and the regression checklist. Monitor logs, authentication failures, point-ledger deltas and marketplace outcomes.
10. Record the final go/no-go decision, commit SHAs, migration versions, backups, test outputs, deploy URL and rollback action.

Database rollback must not be improvised with destructive DROP statements. Prefer a tested restore/recovery procedure or a reviewed forward fix; preserve audit and point-ledger data. A frontend rollback to the previous known-good commit is a separate control and should not be confused with a database rollback.

## 7. Current decision

**NO-GO for Production deployment at this assessment.** This is a release-readiness finding, not a rejection of the completed Leadership feature.

The next safe milestone is a Production identity confirmation and read-only schema preflight. No Production project has been resumed, selected for SQL, changed, or deployed as part of this assessment.
