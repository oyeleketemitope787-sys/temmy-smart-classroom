# Temmy Smart Classroom — Progressive Implementation Record

**Status:** Approved requirements recorded; implementation in progress  
**Working repository:** `oyeleketemitope787-sys/temmy-smart-classroom`  
**Working branch:** `cloud-test`  
**Production branch:** `main` — protected from changes during this work  
**Scope:** Temmy Smart Classroom only

## 1. Working agreement

The design-question phase is paused. Implement the decisions already approved, record progress here, and avoid reopening settled requirements. Ask the user only when an actual implementation blocker or consequential product choice cannot be resolved from the approved decisions and existing system.

Preserve working features and existing data. Inspect the current schema and code before changing them. Do not deploy to production without explicit approval.

## 2. Approved functional requirements

### 2.1 Activities and assessment

Implement the approved activity workflow within Temmy Smart Classroom:
- Activity creation and management, assignment and class/student eligibility.
- Six question formats: multiple choice, fill in the gaps, true/false, matching, short answer, and extended response/show your working.
- Question bank, reusable templates, question-level marks, topics/objectives, mathematical notation and media.
- One attempt per activity; teacher-authorised exceptional reopening only, with an audit record.
- Per-student server-controlled countdown timer; timer expiry preserves answers and locks editing.
- Autosave with server confirmation, safe offline recovery and stale-write protection.
- Student interface follows the approved screenshot: numbered question tiles are the sole navigation method (no Previous/Next buttons); answered tiles are green, current tile blue, unanswered tiles neutral. Students may revisit/change answers before submission or expiry.
- Submission confirmation, immutable submitted attempt, and status tracking.
- Teacher live monitoring shows progress/timer/status but not active answers.
- Hybrid marking, partial credit, optional negative marking (off by default), teacher feedback, controlled result publication and correction history.
- Reports and analytics based on valid graded records.
- Accessibility and differentiated versions as previously approved.

### 2.2 Aggregate and Spendable Points

These are two distinct balances and must never be conflated.

- **Aggregate Points** are the student's lifetime/period achievement measure used for reward levels, ranking and leadership. Marketplace purchases and ordinary spendable deductions never reduce Aggregate Points.
- **Spendable Points** are the available balance for marketplace purchases. Purchases and ordinary spendable deductions reduce Spendable Points only.
- A valid points award increases both Aggregate Points and Spendable Points.
- All balance-changing operations must be recorded in a trusted, auditable transaction ledger and executed server-side/atomically. Prevent duplicate awards, cross-student balance changes, negative spendable balances, and client-side balance manipulation.
- Achievement thresholds: Bronze 50+, Silver 100+, Gold 150+, Champion 500+.
- Class Champion ranking is based on Aggregate Points and is separate from the Champion achievement threshold; the highest Aggregate total in a class may be Class Champion even below 500.
- Aggregate and Spendable balances must be shown distinctly wherever students or teachers see points. Marketplace prices and purchase eligibility use Spendable Points only.

### 2.3 Student leadership

- Leadership roles: Captain, Disciplinary Prefect, Sanitary Prefect 1, Sanitary Prefect 2.
- Appointment milestones are ordered by server timestamps; deterministic ordering resolves simultaneous awards.
- A student may hold only one leadership position in an academic period.
- Rotation and appointment history must be preserved.
- Role titles and appointments are teacher-editable within authorised permissions.
- Formal corrections to points do not silently remove a previously earned leadership appointment.
- Fresh appointments are made for each academic period.
- A student transferring into a receiving class starts with zero Aggregate Points for that receiving class/period; historical records remain preserved.
- Class Champion ranking is separate from leadership appointments. Ties are resolved through the teacher's live task/decision process.
- Leadership settings, appointments, changes and reasons must be auditable.

## 3. Existing-system inspection baseline (2026-11-25)

The `cloud-test` branch currently contains a single-page `index.html` build labelled V8.9.2.

Initial code inspection found:
- The browser-side model still represents student points as a single `points` value.
- The student leaderboard and class summary use that single value.
- The visible reward-level UI currently shows Champion at 200+, which conflicts with the approved 500+ threshold.
- Marketplace UI describes purchases as spending points; it must be moved to Spendable Points.
- Teacher award actions insert rows into `point_transactions` and then update the local single balance. The ledger currently needs server-side rules/RPCs to guarantee both balances and atomicity.
- Activity records and activity-management code already exist, including `class_activities` and `student_activity_records`; the full workflow and schema must be inspected before extending it.
- Current branch tip at inspection: `004e4a34b20141889ebe46c91b8a700300d516b0`.
- Repository tree on this branch currently exposes `index.html` and `CNAME`; no migration directory was present in the branch tree at inspection.

These are inspection findings, not completed fixes. No production database or production branch changes have been made as part of this record.

## 4. Implementation sequence and progress

| Workstream | Planned work | Status |
|---|---|---|
| A. Baseline and record | Record approved requirements; inspect branch and current code/schema | In progress |
| B. Points foundation | Define Aggregate/Spendable ledger, summaries, trusted atomic award/deduction/purchase operations, migration and tests | In progress — schema and legacy purchase accounting inspection required before migration |
| C. Achievements and leadership | Thresholds, milestone ordering, class-period records, leadership appointments/history and teacher controls | In progress — Champion threshold corrected in UI to 500; leadership implementation pending schema inspection |
| D. Activity foundation | Activity/question schema and versioning; six formats; assignments and eligibility | Not started |
| E. Student assessment | Individual timers, autosave, offline recovery, navigation, submission and expiry | Not started |
| F. Teacher assessment | Live monitoring, grading, feedback, publication, interventions and audit | Not started |
| G. Portals and reporting | Separate balance displays, student/teacher dashboards, reports and exports | Not started |
| H. Verification | Functional, security, regression and realistic teacher/student testing | Not started |
| I. Release | Controlled deployment only after explicit user approval | Not started |

## 5. Safety and implementation rules

1. Work only on `cloud-test`; do not commit to or modify `main`.
2. Do not run unverified SQL against the live Supabase project.
3. Use a reviewed migration and isolated test fixtures before any live schema/data changes.
4. Keep Aggregate Points, Spendable Points, academic marks and behaviour/reward records semantically separate.
5. Preserve existing records and legacy compatibility; do not silently reset balances.
6. Make trusted server operations idempotent where retries are possible and protect against duplicate transactions.
7. Test one student independently from every other student; no bulk operation may leak balance changes across students.
8. Update this file after each meaningful implementation step with files changed, migration/function names, tests run, outcomes, commit SHA and unresolved blockers.
9. A commit to the development branch is not a production deployment.

## 6. Next concrete step

Complete the Live Activity schema and frontend compatibility design using the inspected activity tables, legacy RPCs, RLS policies, points RPC and current `index.html` workflows. Then prepare a reviewed additive migration for activity definitions/questions, per-student attempts, per-question autosave, server-authoritative timing/expiry, submission, marking and audit history. The final assessment-and-points operation must update the activity record and Aggregate/Spendable ledger atomically. Do not apply a migration until the design and SQL have been reviewed.


## 7. Progress update — 2026-11-25 (implementation pass 1)

- Updated `index.html` on `cloud-test` so the Champion achievement threshold is 500 Aggregate Points throughout the existing class summary, student leaderboard, reward-level helper, reports, student progress panel and student portal.
- Verified that the old 200-point Champion threshold no longer appears in the checked UI patterns.
- Commit: `e254e21b0edf313c0bf202febbd557372994e352`.
- No database migration or live data change has been applied.
- The separate Aggregate/Spendable ledger cannot safely be migrated from repository code alone: the hosted schema and existing marketplace purchase deduction function need read-only inspection first. Known existing objects include `students`, `point_transactions`, `purchases`, `marketplace_rewards`; `point_transactions` currently records a single signed `points` value. Existing historical purchases must not be double-counted or silently converted.
- Added read-only schema inspection script: `supabase/preflight_points_and_leadership.sql` (commit `8792bd611dc8b15138041aefd7e68551a7786ded`). It retrieves table columns, constraints, RLS policies, triggers and function bodies for points, marketplace, activity and leadership objects. It makes no changes.
- Next: run that preflight in the Supabase SQL Editor and use its results to write a reviewed, additive migration and server-side atomic RPCs. Keep `main` untouched.


## 8. Database preflight completed — 2026-11-25

The six original read-only preflight sections have now been run against the hosted Supabase project.

Confirmed findings:
- All inspected core tables have RLS enabled. Existing policies are teacher-oriented and scoped through each teacher's classes; there are no student-specific table policies in the inspected results. Student access currently relies on access-code SECURITY DEFINER functions and must be preserved/secured deliberately.
- No user-defined triggers were returned for the inspected points, purchase, student, or activity tables.
- Existing point history is stored in `point_transactions` as a single signed integer `points` amount. The existing marketplace purchase function calculates a balance from that legacy ledger, inserts a negative `marketplace_purchase` transaction and creates a purchase record.
- The existing purchase function is `public.purchase_marketplace_reward(uuid, uuid, uuid[])`, is SECURITY DEFINER, locks the request, reward and student rows, validates all selected students before processing, and stores a request result for retry idempotency. Preserve these protections when updating purchase accounting.
- The existing `submit_student_activity(text, uuid, text)` function rejects a previously submitted activity, but the inspected table has no unique constraint on `(activity_id, student_id)`; concurrent duplicate protection needs a database-level safeguard in the activity workstream.
- The proposed `student_point_accounts` and `student_leadership_appointments` tables do not currently exist.
- The original section-6 signature check used `to_regprocedure('public.purchase_marketplace_reward')` without argument types, so its NULL result did not establish absence. Section 5 supplied the exact existing signature.

A supplemental read-only script, `supabase/preflight_points_backfill.sql`, was added to inspect the legacy purchase-request table and constraints, classify existing point transactions by action/source, compare purchase totals with marketplace deductions, and verify the exact purchase function signature. This is required before selecting a safe, non-destructive opening-balance backfill rule.

No migration has been applied to Supabase and no production data has been changed.

- Supplemental preflight script commit: 44aa30a6801630973562a0c078b6a9651665e711
- Next: run the supplemental read-only script; use its results to finalize the additive points-account/ledger migration and preserve the existing purchase idempotency workflow.


## 9. Legacy points classification — 2026-11-25

The hosted ledger aggregation returned:
- `activity_score / game`: 5 positive transactions, +78 net.
- `activity_score / teacher`: 11 transactions (7 positive, 4 negative), +9 net.
- `marketplace_purchase / teacher`: 6 negative transactions, -210 net.
- `negative / teacher`: 37 negative transactions, -105 net.
- `positive / teacher`: 158 positive transactions, +671 net.
- `undo / teacher`: 25 transactions (9 positive, 16 negative), -74 net.

Totals across the entire database:
- Aggregate opening total under the approved rule (all legacy transactions except `marketplace_purchase`): +579.
- Spendable opening total (all signed legacy transactions including marketplace purchases): +369.

These are global totals only, not per-student balances. The migration must calculate each student's opening balances independently from that student's transaction rows. Historical marketplace deductions are excluded from Aggregate Points but remain deducted from Spendable Points. Existing non-marketplace positive, negative, activity and undo transactions contribute according to their signed amount, preserving the recorded history rather than guessing transaction intent.

The purchase function's exact signature is confirmed as `public.purchase_marketplace_reward(uuid, uuid, uuid[])`. Its request idempotency key is protected by primary key `(teacher_id, request_id)`.

Added a focused read-only reconciliation script, `supabase/preflight_points_reconciliation.sql`, to retrieve the request-table columns, per-student proposed opening balances, purchase-versus-deduction reconciliation by student, and exact purchase-function signature. It does not modify schema or data.

No points migration has been applied. Before choosing whether to backfill directly, verify the per-student reconciliation and ensure the proposed Spendable opening balance does not become negative; do not silently clamp or rewrite a legacy balance.

- Reconciliation script commit: 22b87ab52a63bfbf46030e086ed4232d821d053d
- Next: inspect the per-student results and purchase reconciliation; then implement the additive account ledger and update the existing purchase RPC without removing its idempotency/locking protections.


## 10. Per-student purchase reconciliation and account foundation — 2026-11-25

The focused read-only reconciliation returned eight students. Proposed opening balances are all non-negative:
- Student `04e6d02b…`: Aggregate 315; Spendable 315; 143 legacy transactions.
- Student `0cf1c3fc…`: Aggregate 210; Spendable 0; 74 legacy transactions.
- Three students have zero balances and no legacy transactions.
- Remaining students: Aggregate/Spendable 22/22 (9 transactions), 20/20 (12), and 12/12 (4).

The purchase-versus-deduction comparison returned one student with historical purchases: 6 purchase rows / 210 points and 6 marketplace deduction rows / 210 points; difference = 0. This reconciles the recorded historical marketplace spending for that student. The per-student account backfill rule is therefore supported by the inspected legacy data supplied so far.

Added the first additive migration file:
- `supabase/migrations/20261125000100_create_student_point_accounts.sql`
- Creates one account summary row per student with separate Aggregate and Spendable balances.
- Backfills each student's balances from their own legacy `point_transactions` rows; marketplace deductions are excluded from Aggregate and included in Spendable.
- Uses `ON CONFLICT DO NOTHING` so rerunning the backfill cannot overwrite a subsequently initialized account.
- Enables RLS and revokes direct browser-role access; future approved SECURITY DEFINER functions will provide the controlled application interface.
- Includes a transaction guard that aborts if any opening Spendable balance is negative.

Migration commit on `cloud-test`: `9455c490ccf8b717098d3ba5e34f3b602266b48b`.

**Important:** this is a repository migration file only. It has NOT been run against Supabase. Do not apply it to the hosted database yet. Next work is to inspect exact existing points RPC definitions and client call paths, then add atomic/idempotent award and purchase integration plus isolated tests before asking for migration review.


## 11. Atomic teacher transaction RPC prepared — 2026-11-25

Added `supabase/migrations/20261125000200_add_atomic_point_transaction_rpc.sql` on `cloud-test`.

The migration adds:
- `student_point_operation_requests`, keyed by `(teacher_id, request_id)`, to preserve request payloads/results and make retries idempotent.
- `record_student_point_transactions(uuid, uuid, jsonb)`, a SECURITY DEFINER RPC for non-marketplace teacher point transactions.
- Authenticated teacher check, active-class ownership validation, active-student/class validation, deterministic student/account row locking, duplicate-student rejection, request-payload reuse protection, negative Spendable guard, ledger inserts and atomic Aggregate/Spendable updates.
- RLS enabled and direct browser-role access revoked on the idempotency table; function execution granted only to authenticated users.

The RPC deliberately excludes `marketplace_purchase`; the existing purchase RPC must be updated separately while preserving its currently confirmed request-locking/idempotency behaviour. The browser UI still uses direct ledger inserts in award, undo and activity-score paths; those call sites must be switched to the new RPC before this migration is applied in any shared environment.

Commit: `567e7b9bf7576a9b036da781ef76fa4464a4b136`.

Validation status: reviewed statically against the inspected table/function architecture, but not executed against PostgreSQL/Supabase. It has not been applied to the hosted database. The exact hosted purchase function body and a complete test environment are still required before replacing purchase accounting and declaring the points workflow ready.



## 12. Teacher point-entry paths connected to atomic RPC — 2026-11-25

Updated `index.html` on `cloud-test`:
- Standard teacher awards now call `record_student_point_transactions` with a fresh request UUID, class ID and validated transaction entries instead of inserting directly into `point_transactions`.
- Undo now uses the same RPC and records the reversal as an `undo` transaction.
- Activity scoring now uses the same RPC for the score difference, preserving the existing activity-record rollback when the RPC reports an error.
- All three paths require a positive server confirmation before showing success or updating the local history.
- A source scan after the change found no remaining direct browser-side `INSERT` calls to `point_transactions`. The remaining ledger access in the file is read-only history/balance loading. Punctuality continues to use its existing dedicated `record_student_punctuality` RPC and was not changed.

Commit: `e0d2c03d2c4a83860ad5714c5646fc761f5a0f5f`.

Validation status:
- Verified the three intended call sites now invoke the atomic RPC and the old direct-insert calls are absent.
- This is a static source review only. No browser integration test or PostgreSQL execution has been performed because the migration is not applied to Supabase.
- The current class loader still calculates a single legacy balance from the transaction ledger; Aggregate/Spendable display separation is not yet complete.
- The existing marketplace purchase RPC remains unchanged and still calculates spendable funds from the legacy ledger. It must be replaced only after retrieving its exact hosted definition, preserving its locks and request idempotency.
- Activity score record updates and point RPC calls remain two sequential requests; a later hardening step should make score finalisation and its point delta one database transaction to remove any ambiguous network-failure window.

Next: implement a controlled server-side account-summary read for teacher/student views, then migrate the UI to display Aggregate and Spendable separately. In parallel, retrieve the full current `purchase_marketplace_reward(uuid,uuid,uuid[])` definition before preparing its replacement. Do not run either migration in Supabase yet.


## 13. Controlled teacher balance-summary RPC prepared — 2026-11-25

Added `supabase/migrations/20261125000300_add_teacher_point_account_summary_rpc.sql` on `cloud-test`.

The new `get_teacher_student_point_accounts()` RPC:
- Returns class ID, student ID, Aggregate Points and Spendable Points as separate values.
- Is SECURITY DEFINER with an empty search path.
- Returns only active students in active classes owned by the authenticated teacher.
- Uses zero defaults for a student account row not yet created; the atomic write RPC will initialise that account on the first point transaction.
- Revokes execution from PUBLIC and anon and grants it to authenticated users only.
- Does not grant direct browser access to `student_point_accounts`.

Commit: `9e13b824f96f8d09df678eb4575037bb0f2be0da`.

Validation: static SQL review only. The migration has not been executed in PostgreSQL/Supabase. The teacher UI has not yet been switched to this read RPC. The next UI pass must use Aggregate Points for ranking/reward levels and Spendable Points for marketplace selection and purchase affordance; the purchase RPC remains the final authority for affordability.


## 14. Teacher class loader and marketplace selector use separate balances — 2026-11-25

Updated `index.html` on `cloud-test`:
- Replaced the teacher class loader's legacy single-ledger sum with `get_teacher_student_point_accounts()`.
- Each cloud student now carries `aggregatePoints` and `spendablePoints` separately. The legacy `points` compatibility property is temporarily mapped to Aggregate Points so existing achievement/ranking/award screens continue to use the approved achievement measure while the remaining displays are migrated.
- Marketplace student selection now shows Spendable Points, while its displayed rank remains based on Aggregate Points.
- The purchase modal explicitly states that affordability is based on Spendable Points and that Supabase remains authoritative for all-or-nothing purchase validation.
- Static source scan confirmed the old class-loader aggregation from `point_transactions` and the old marketplace selector display of the single `points` value are gone.

Commit: `cb397c538f26108952638af60f2387e5ee385d83`.

Validation: static source review only. The summary RPC migration is not applied, so the new class loader cannot yet be exercised against the hosted database. Other student/teacher surfaces still need explicit Aggregate/Spendable labels and balances. The marketplace purchase RPC still needs to be updated to deduct Spendable only while preserving its existing request idempotency and locking. No Supabase changes have been made.


## 15. Marketplace purchase RPC updated for Spendable Points — 2026-11-25

The complete hosted definition of `public.purchase_marketplace_reward(uuid, uuid, uuid[])` was supplied and used as the source for the replacement. Added:

- `supabase/migrations/20261125000400_update_marketplace_purchase_spendable_account.sql`
- Preserves the existing authenticated-teacher check, request claim/row lock, request-detail reuse protection, completed-result replay, reward ownership/active check and reward lock, selected-student validation/locks, all-students-before-any-purchase validation, purchase records and result payload.
- Changes affordability checks to read `student_point_accounts.spendable_points`, not a sum of the legacy transaction ledger.
- Ensures any missing selected-student account is initialized from that student's own legacy transactions, with marketplace deductions excluded from Aggregate and included in Spendable.
- Locks account rows in deterministic student order.
- Inserts the same auditable negative marketplace transaction and purchase row, then decreases Spendable Points only. Aggregate Points are not modified.
- The account check constraint and row lock protect against a negative Spendable balance; all purchase inserts, account deductions and idempotency result storage remain in the same database transaction.

Migration commit on `cloud-test`: `9abe5f6f9006cf758c5256544dc69d59fe5fb7bc`.

Validation status: source-level review against the exact hosted function supplied by the user. It has not been executed in PostgreSQL, tested under concurrent requests, or applied to Supabase. The four points migrations remain repository files only. Before application, run the migrations in order in an isolated test database and verify: (1) a purchase lowers Spendable only; (2) Aggregate is unchanged; (3) insufficient funds for any selected student leaves every student's balances and purchase rows unchanged; (4) same request retry returns the stored result without a second deduction; (5) same request ID with different details is rejected; and (6) concurrent purchase/award operations cannot overspend.

Next: continue migrating remaining student and teacher balance displays to explicit Aggregate/Spendable labels, then prepare an isolated database verification checklist. Do not run these migrations against the hosted project until the complete migration set is reviewed and explicit approval is given.


## 16. Teacher-facing balance labels — 2026-11-25

Updated `index.html` on `cloud-test`:
- The main class leaderboard now labels its two balance columns as Aggregate Points and Spendable Points.
- Class summary now shows total Aggregate Points and total Spendable Points separately; average remains an Aggregate Points measure.
- Individual student history/profile now shows both balances separately, and reward progress is explicitly calculated from Aggregate Points.
- Teacher class cards now show both class totals.
- Existing rank and reward-level logic continues to use the compatibility `points` property, which the cloud class loader maps to Aggregate Points.

Commit: `e74aa58c24ca148c456d7a37af2871aa768af78d`.

Validation: reviewed the changed source sections and confirmed the old duplicate table/class-card markup was removed. No browser test has been run. The report renderer and student portal still need separate-balance labels/data. The student portal must receive its balances through a secure access-code RPC; it must not be given direct table access or infer Spendable Points from the visible transaction-history rows.

No Supabase migration has been applied.


## 17. Reports balance separation — 2026-11-25

Updated the teacher reports renderer in `index.html`:
- Shows total Aggregate Points and total Spendable Points separately.
- Average, ranking, top-student selection, and reward-level counts explicitly use Aggregate Points.
- Student report table displays both balances and the reward level derived from Aggregate Points.

Commit: `fbec646019b79e562149f90dbdcccc121fb44214`.

Source review completed; browser verification remains outstanding. The student portal balance display is not yet changed because it requires a secure access-code RPC that returns the account balances. The existing access-code verification function's exact definition must be inspected before designing that RPC. No Supabase migration has been applied.


## 18. Secure student point balances — 2026-11-25

The exact hosted definitions of both access-code functions were supplied and reviewed:
- `verify_student_access_code(text)` verifies the supplied code against the active access-code hash and returns the active student identity.
- `get_student_point_history(text)` uses that verifier to scope history to the verified student.

Added `supabase/migrations/20261125000500_add_student_point_account_summary_rpc.sql`:
- Adds `get_student_point_account_summary(text)`, a read-only SECURITY DEFINER RPC with an empty search path.
- Uses the existing `verify_student_access_code(text)` function and returns only Aggregate Points and Spendable Points for the verified active student.
- Returns zero balances if the student's account row has not yet been initialised.
- Revokes default/public execution and grants only the `anon` and `authenticated` roles needed by the access-code student portal. It does not grant direct access to `student_point_accounts`.

Updated the student portal in `index.html`:
- Loads the two balances through the new access-code RPC.
- Displays Aggregate Points and Spendable Points separately.
- Uses Aggregate Points for the student's reward level and reward progress.
- Keeps today's net transaction change separate from the two current balances.
- Shows an explicit error if the balance RPC cannot be loaded; it does not derive Spendable Points from the visible transaction history.
- Clears balance and history state on student logout.

Commits on `cloud-test`:
- Student portal UI: `55ce6d41d44332cec32bcf10229d4c6f2082dbd6`
- Student balance RPC migration: `23d787675ea89d4f6e7fa186b7aef5ab99f64ba2`

Validation status: source-level review only. The new migration has not been run against Supabase, and the portal change has not been browser-tested against the hosted database. All five points migrations remain repository files only; none has been applied. Next: review the complete migration set and perform isolated PostgreSQL tests before requesting approval to apply anything to the hosted project.


## 19. Five-migration static review and isolated test plan — 2026-11-25

Reviewed all five points migrations together and made two consistency corrections on `cloud-test`:

- In `20261125000200_add_atomic_point_transaction_rpc.sql`, student eligibility now requires `students.active IS TRUE`, matching the marketplace RPC, teacher balance summary and access-code verification. Previously, the award RPC treated a NULL active flag as active.
- In `20261125000400_update_marketplace_purchase_spendable_account.sql`, lazy account initialization now aggregates the student's complete legacy ledger, without filtering by the current teacher. This matches the global per-student account backfill and avoids silently omitting historical transactions if a student changes teacher/class.

Added `docs/POINTS_MIGRATION_TEST_PLAN.md` with:
- Required schema/role preconditions.
- Per-student backfill reconciliation queries.
- Functional tests for awards, deductions, undo, marketplace purchases, retries and mismatched request IDs.
- Teacher/student access and privilege checks.
- Multi-student rollback and concurrent spending tests.
- Post-test account-to-ledger reconciliation.

Commits on `cloud-test`:
- Active-student validation correction: `9fcc8d223065b418d83a266881634abe88a7027a`
- Complete-ledger lazy initialization correction: `e202aef27da33cbea89b14bc3ddaf9bb1c39cd53`
- Isolated verification plan: `64cb33e08139654d00d6e238b0a22a4c340fa8c2`

Review findings still requiring execution-based verification:
- The five SQL migrations have only been statically reviewed; no PostgreSQL/Supabase test database has been run.
- Confirm the test snapshot's exact foreign-key identity relationship between `teacher_profiles.id`, `auth.uid()` and `classes.teacher_id`.
- Exercise RPC grants and direct-table denials under real `anon` and `authenticated` roles.
- Exercise multi-session concurrent award/purchase calls; deterministic locking and SQL inspection alone do not prove race-safety.
- The activity score update and point-account RPC are separate browser requests and are not yet a single atomic transaction.

No migration has been applied to the hosted Supabase project. Production `main` remains untouched.


## 20. Five points migrations applied to isolated Supabase test project — 2026-11-25

The user confirmed the separate Supabase project `temmy-smart-classroom-test` is healthy and used its SQL Editor for the five points migrations. The project dashboard's branch selector displays `main` with a `PRODUCTION` label, but the Supabase project itself is the separately named test project; the live production project was not selected or modified.

Before migration execution, read-only checks confirmed the test project contains the expected baseline dataset:
- 8 students, 1 class, 2 teacher profiles.
- 242 point transactions, 6 purchases, 2 marketplace rewards, 3 class activities, 2 student activity records and 4 marketplace purchase requests.
- Per-student Aggregate/Spendable opening balances exactly matched the prior reconciliation; all Spendable balances were non-negative.
- The only student with purchases had 6 purchase rows / 210 points and 6 marketplace deduction transactions / 210 points; difference = 0.

The user then ran all five migrations successfully in `temmy-smart-classroom-test` (Supabase returned “Success. No rows returned” for each):
1. `20261125000100_create_student_point_accounts.sql` — account table and historical backfill. Post-migration query returned all 8 expected student balances, matching the pre-migration ledger calculation.
2. `20261125000200_add_atomic_point_transaction_rpc.sql` — atomic teacher point transaction RPC and idempotency table. A follow-up catalog check confirmed SECURITY DEFINER, empty search path, authenticated EXECUTE and no anon EXECUTE.
3. `20261125000300_add_teacher_point_account_summary_rpc.sql` — teacher summary RPC. Catalog/function-definition check confirmed SECURITY DEFINER, STABLE, empty search path, authenticated EXECUTE, no anon EXECUTE, and active teacher-owned class/student filtering.
4. `20261125000400_update_marketplace_purchase_spendable_account.sql` — marketplace RPC update. Catalog/function-definition check confirmed SECURITY DEFINER, empty search path, authenticated EXECUTE and no anon EXECUTE; inspected definition deducts Spendable only.
5. `20261125000500_add_student_point_account_summary_rpc.sql` — access-code student balance RPC. Catalog check confirmed SECURITY DEFINER, STABLE, empty search path, and EXECUTE for anon/authenticated as intentionally required by the student portal.

A small hardening edit was also made on `cloud-test` to the atomic RPC migration: JSON input array type and empty-array validation are now separate IF checks. This avoids relying on SQL boolean evaluation order when handling malformed JSON. The revised migration was used for the test-project application. Commit: `ccdf251` (verify exact full SHA from repository history if needed).

**Current verification boundary:** migration application, opening-balance reconciliation and function catalog/definition checks have passed. Actual behavioural tests have NOT yet been run. Still required: real access-code ownership test; direct table privilege denial; teacher-scope RPC test under authenticated identity; award/negative/undo and idempotency tests; purchase Spendable-only, insufficient-funds rollback and retry tests; account-to-ledger reconciliation after test transactions; ideally concurrent award/purchase tests using separate sessions. Browser integration of teacher/student UI against this test project is also outstanding.

No migration has been applied to the separate live production Supabase project. Do not deploy or alter production without explicit approval. The repository working branch remains `cloud-test`; production Git branch `main` remains untouched.



## 21. Punctuality point-account integration prepared — 2026-11-25

Inspected the exact hosted definition of `record_student_punctuality(uuid, uuid[], text, integer, date)`. The legacy function wrote directly to `point_transactions` and did not update `student_point_accounts`, which would leave Aggregate/Spendable balances stale after punctuality awards or adjustments.

The punctuality table has a primary key and a unique index on `(student_id, class_id, punctuality_date)`.

Added `supabase/migrations/20261125000600_route_punctuality_through_point_accounts.sql` on `cloud-test`:
- Replaces the punctuality function while preserving its return columns and recorded/updated/unchanged actions.
- Requires an active teacher-owned class and active students; rejects empty or duplicate student lists and invalid inputs.
- Locks the class row to serialize punctuality updates and avoid the absent-record insert race; locks each target student and existing punctuality row.
- Builds only the non-zero award/adjustment deltas and sends them through `record_student_point_transactions(uuid, uuid, jsonb)`.
- Because the nested RPC call is in the same PostgreSQL transaction, a rejected points change (including a negative Spendable result) rolls back the punctuality record changes too.
- Uses a fresh server-generated request UUID for the atomic points operation.

Migration commit: `971b77dc96b05ef1a91f187fcb458a3996042440`.

Validation status: static review only; this new migration has NOT been run in Supabase or tested with concurrent sessions. The six-migration set now needs a complete review and isolated behavioural tests. Do not apply this migration to any production project. The earlier five migrations are already applied only to the separately named `temmy-smart-classroom-test` project. GitHub `main` remains untouched.


### Follow-up static-review hardening for migration 006

A cross-RPC lock-order review found that the first draft locked punctuality students in caller-supplied array order, while marketplace and points operations lock students by ID. Updated migration 006 to lock and validate the complete student set in deterministic ID order before processing the punctuality rows. This reduces deadlock risk when punctuality overlaps marketplace or other points operations.

Updated migration commit: `afb9927ca375a4bee0c1c1456c0158ec22f27851`.

This remains static review only. Migration 006 is not applied; PostgreSQL execution and concurrent-session tests are still required.


### Punctuality RPC installed and rollback trial passed — 2026-11-25

In the isolated `temmy-smart-classroom-test` project, migration 006 was applied successfully. Read-only inspection confirmed the installed `record_student_punctuality` signature, `SECURITY DEFINER`, empty `search_path`, and nested call to `record_student_point_transactions`.

A transaction-wrapped trial for Code Final (initial Aggregate 22, Spendable 22) recorded an On Time award of +1. Inside the transaction both balances read 23. The transaction was explicitly rolled back. A subsequent independent query confirmed Aggregate 22, Spendable 22, zero punctuality records for 2026-11-25, and zero punctuality ledger entries for that date. This verifies the basic award path and rollback behaviour in the isolated project.

Next: test punctuality adjustment and unchanged paths within a transaction that is rolled back, then proceed to the other atomic point-operation and marketplace behavioural tests. No production database or GitHub `main` changes.


### Punctuality adjustment / unchanged trial passed — 2026-11-25

A transaction-wrapped trial for Code Final recorded On Time with +2 points, changed the same date's status to Late with 1 point (a -1 adjustment), and repeated the identical Late/1 submission. Temporary inspection showed Aggregate 23, Spendable 23, and exactly two punctuality transactions, consistent with the unchanged repeat creating no extra transaction. After rollback, an independent query confirmed Aggregate 22, Spendable 22, zero punctuality records, and zero punctuality transactions for the date.

### Generic atomic points RPC idempotency trial passed — 2026-11-25

Submitted the same `record_student_point_transactions` request twice using the same request UUID and identical payload, inside an explicitly rolled-back transaction. Temporary inspection showed Aggregate 23, Spendable 23, and exactly one matching ledger transaction, confirming an identical retry does not award twice. A subsequent independent query confirmed Aggregate 22, Spendable 22, and zero matching test transactions, verifying rollback.

Next: test that reusing the same request UUID with a different payload is rejected without changing balances or ledger entries. All tests remain isolated to `temmy-smart-classroom-test`; production remains untouched.


### Generic atomic points RPC rejects changed-payload request-ID reuse — 2026-11-25

In the isolated `temmy-smart-classroom-test` project, a transaction-wrapped test submitted a +1 request and then reused the same request UUID with a changed +2 payload. The PL/pgSQL test was written to re-raise a deliberate test-failure exception if the changed payload were accepted; the SQL script proceeded to its temporary balance query, indicating the changed-payload call was rejected as expected. Temporary balances were 23/23. After explicit rollback, an independent query confirmed Aggregate 22, Spendable 22, and zero matching test transactions. This verifies rejection of changed payload reuse and rollback.

The generic points RPC behavioural tests now cover identical-request idempotency, changed-payload rejection, and rollback. Next: proceed to marketplace purchase behaviour tests in the isolated project. No production database or GitHub `main` changes.


### Marketplace purchase spendable-only trial and rollback verified — 2026-11-25

In the isolated `temmy-smart-classroom-test` project, a transaction-wrapped purchase trial used Code Final (initial Aggregate 22, Spendable 22) to purchase the 20-point Oral 1 reward. Temporary inspection showed Aggregate 22 and Spendable 2, confirming the account update deducts Spendable only. After explicit rollback, an independent query confirmed Aggregate 22, Spendable 22, and zero matching purchases. The balance effect and rollback are verified; the returned purchase payload itself was not included in the shared SQL output.

Next: test insufficient Spendable balance rejection, then duplicate purchase request handling. No production database or GitHub `main` changes.


### Marketplace insufficient Spendable Points rejection and no-change verification — 2026-11-25

In the isolated `temmy-smart-classroom-test` project, Code Final (Aggregate 22, Spendable 22) attempted to purchase the 50-point Excellent Performance reward. The test returned the expected rejection: "Insufficient Spendable Points for at least one selected student. No purchase completed." A subsequent read-only query confirmed Aggregate 22, Spendable 22, and zero matching purchases. This verifies insufficient-balance rejection without account or purchase changes.

Next: test duplicate marketplace purchase request idempotency using a transaction-wrapped successful purchase trial and verify only one purchase/deduction occurs. No production database or GitHub `main` changes.


### Marketplace duplicate purchase idempotency and rollback verified — 2026-11-25

In the isolated `temmy-smart-classroom-test` project, Code Final (Aggregate 22, Spendable 22) submitted the same 20-point Oral 1 purchase request twice using an identical request UUID, reward ID, and student ID. Temporary inspection showed Aggregate 22, Spendable 2, and exactly one matching purchase. This confirms the duplicate request did not create a second purchase or second deduction. After explicit rollback, an independent query confirmed Aggregate 22, Spendable 22, and zero matching purchases.

Marketplace behavioural tests now cover spendable-only deduction, insufficient Spendable Points rejection with no changes, identical-request idempotency, and rollback. All tested changes were rolled back; the student's original balances remain 22/22. No production database or GitHub `main` changes.

Next implementation phase: inspect the activity scoring/review database flow and design a single transactional server-side operation that updates the activity record and points ledger atomically. Do not replace the current activity flow until its schema, triggers, and existing functions are inspected.


### Live Activity interface and workflow decisions documented — 2026-11-25

The approved Live Activity plan is recorded in `docs/LIVE_ACTIVITY_IMPLEMENTATION_PLAN.md` on `cloud-test`.

Confirmed requirements:
- Six formats: multiple choice, fill in the gaps, true/false, matching, short answer, and extended response/explain your work.
- The user-approved screenshot is the shared interface reference for all six formats.
- Countdown timer and progress indicator remain at the top.
- Numbered question tiles are the sole navigation method; no Previous/Next buttons.
- Answered = green, current = blue, unanswered = neutral.
- Teacher sets a configurable duration for each activity; no global fixed duration.
- Autosave and safe reconnect/resume preserve confirmed saved work; timer does not reset.
- At 00:00, saved work is automatically submitted, assessed where possible, and the attempt is locked. Unanswered questions receive no marks. Written responses requiring judgement remain pending teacher marking, including partial credit.
- Submission, expiry, grading, and points effects must be server-controlled and idempotent.
- Teacher monitoring may show progress/status but not active answers.

Implementation status: requirements/design documented; database and frontend implementation not yet started. Next action is to inspect the actual `class_activities` and `student_activity_records` schema, then inspect related functions/triggers/RLS and frontend workflow before drafting migrations. All work remains limited to `cloud-test` and `temmy-smart-classroom-test`; `main` and production remain untouched.

## 22. Existing Games system — inspection findings recorded — 2026-11-25

A dedicated audit has been created at `docs/GAME_SYSTEM_AUDIT.md`. It records the inspected game-session schema, functions, effective execution permissions, RLS posture, historical scoring observations, points-account integration risk, and the issues to address later.

**Sequencing decision:** Do not modify the Games system during Live Activity implementation. Finish, verify and stabilise Live Activity first; then return to Games using the audit as the baseline.

Key deferred findings:
- Student game-session creation and lookup functions are executable by `anon` and `authenticated`; teacher-created sessions require authentication.
- `record_student_game_result` is SECURITY DEFINER and executable by anonymous callers; it trusts caller-supplied game name, score and maximum score beyond basic numeric checks and session/game-ID matching.
- Game-result recording inserts directly into `point_transactions`. After the Aggregate/Spendable account foundation, this direct insert does not itself update `student_point_accounts`; Games must be routed through a trusted atomic points operation before the new account balances can be relied upon for game awards.
- `student_game_sessions` has a primary key and unique session-token constraint, but the inspection returned no foreign keys for `student_id` or `class_id`.
- RLS is enabled on `student_game_sessions`, with no table policies returned; student workflows currently operate through SECURITY DEFINER functions.
- Historical game transactions for the inspected student total +49 across three transactions; one historical reason records 24/15 and another 29/15. The current inspected function caps awards using `least(p_score, p_max_score)`; the historical entries may predate the current function or reflect different supplied maximums. Preserve them and investigate before changing scoring rules.

No Games code, schema, function, permission, or historical record has been modified. The audit is documentation only. GitHub `main` and production remain untouched.

## 23. Live Activity legacy workflow and compatibility inspection — 2026-11-25

The read-only inspection has now covered the legacy activity tables, their constraints/indexes, RLS policies, relevant functions, existing activity records, historical activity point transactions, the atomic points RPC, and the relevant teacher/student UI code in `index.html` on `cloud-test`.

### Existing teacher workflow in `index.html`

- Activity creation inserts a row directly into `class_activities` with `activity_type='live_task'`, title, description, maximum points, draft status, class and teacher.
- Launch changes `class_activities.status` to `live`; close changes it to `closed`.
- Teacher monitoring reads `student_activity_records` directly, scoped by activity and authenticated teacher.
- The monitoring UI currently displays submitted answers and allows the teacher to review/score them.
- Teacher scoring currently performs a direct update to `student_activity_records` first, then makes a separate RPC call to `record_student_point_transactions` for the score delta. If the points RPC fails, the browser attempts a compensating update to restore the previous record values.
- This is not one atomic database transaction. A network interruption or failed compensation can leave the score record and points ledger inconsistent. Replace this with a single server-side assessment RPC that validates the teacher/record/activity, applies the score/feedback, and records the points delta in the same PostgreSQL transaction.
- The current teacher activity UI has no configured per-activity duration, question editor, question bank, question-level marks, live attempt timer or active progress monitoring.

### Existing student workflow in `index.html`

- Student portal login uses `student_portal_login(p_access_code)`.
- Activity list loads through `get_student_live_activities(p_access_code)`.
- The existing student activity modal accepts one free-text response for the entire activity.
- Submission calls `submit_student_activity(p_access_code,p_activity_id,p_answer)`.
- Submitted responses become read-only; teacher feedback/score are shown when the record status is `scored`.
- There is no question-level response model, autosave, countdown, resume state, automatic expiry submission or six-format response interface in the inspected legacy workflow.

### Legacy compatibility requirements

- Preserve the existing three `class_activities` and two historical `student_activity_records` exactly; do not automatically convert their `live_task` type or historical text answers into the new question/attempt model.
- Keep `answer` available for legacy records.
- Do not remove or repurpose the legacy student RPCs until all callers and compatibility paths are handled.
- New Live Activity attempts should use a separate normalized question/attempt/answer structure and new controlled RPCs, linked to the existing activity identity where appropriate.
- Existing teacher activity monitoring and scoring should not be silently broken during the transition.

### Documentation consistency correction

The earlier progress record contained an obsolete line describing Previous/Next buttons. It has been corrected to match the later approved interface: numbered question tiles are the sole navigation method; there are no Previous/Next buttons. Answered/current/unanswered tile states remain green/blue/neutral.

### Next implementation design task

Prepare the detailed additive schema and RPC blueprint, including:
1. Activity configuration/versioning and six supported question types.
2. Per-question marks and validated question content/answer keys.
3. One student attempt per activity, with exceptional teacher-authorised audited reopening.
4. Per-question autosaved responses, optimistic/stale-write protection and save confirmation.
5. Server-authoritative start/deadline/expiry and safe reconnect completion.
6. Immutable submission cutoff and objective grading, with written/judgement responses pending teacher marking.
7. Atomic teacher assessment/score correction plus points-ledger/account update and idempotency.
8. Teacher monitoring that exposes progress/status but not active answers.
9. Strict SECURITY DEFINER function grants, constrained search paths, explicit teacher/student identity checks, and no direct student table access.
10. Compatibility and regression tests for all historical records and legacy RPC callers.

No activity schema or frontend changes were made in this inspection pass. All findings are read-only. Games remains deferred under `docs/GAME_SYSTEM_AUDIT.md`. GitHub `main` and production remain untouched.

## 24. Global Temmy Smart Classroom direction confirmed — 2026-11-25

The user explicitly confirmed that Temmy Smart Classroom is a global, all-subject education platform, not a Mathematics-only product and not restricted to one country or curriculum.

Product principles to carry into all future design and development:
- Support teaching and learning across all subjects and disciplines.
- Design for teachers and learners in different countries and education systems.
- Allow each teacher to select a preferred interface language. Language choice must be a core product capability, not a later visual patch.
- Keep interface language separate from educational content language: teachers may operate the platform in one language and create/deliver content in another.
- Design all UI strings, validation, notifications, accessibility labels and teacher/student workflows for localization.
- Use Unicode-safe storage/rendering and support mixed scripts, including right-to-left languages.
- Localize dates, times, numbers and decimal formats; keep server timestamps and timing/scoring authoritative.
- Do not hard-code assumptions about a single curriculum, grade naming system, date format, time zone, currency or school-week pattern.
- Use stable language-neutral codes for persisted types/statuses; translate display labels in the interface.
- Provide appropriate user-level language preferences, sensible school/class defaults and fallback behaviour when a translation is unavailable.
- Initial language list and rollout order remain to be decided; do not assume them.

These are platform-wide principles and apply to Live Activity, teacher/student portals, games, reporting, settings and future modules. They do not change the current approved Live Activity question formats or interface layout.

Updated `docs/LIVE_ACTIVITY_IMPLEMENTATION_PLAN.md` with the global product direction and specific localization/internationalization requirements for Live Activity.

**Next:** incorporate these requirements into the detailed Live Activity database/API design and establish reusable localization architecture before building UI changes. No code or database schema has been changed by this documentation update. GitHub `main` and production remain untouched.

## 25. Live Activity database/API blueprint prepared — 2026-11-25

Created `docs/LIVE_ACTIVITY_DATABASE_DESIGN.md` on `cloud-test` (commit `1881a637c43c0787eb6bfdbf062d6cc9457951ad`).

The design proposes an additive model:
- `class_activity_versions`: immutable published content/configuration snapshots, including per-activity duration.
- `class_activity_questions`: six stable language-neutral question type codes, Unicode question content, public response configuration and server-only answer keys.
- `student_activity_attempts`: one current attempt per student/activity, immutable version binding, server start/deadline, submission and grading state.
- `student_activity_answers`: one revisioned autosaved response per question/attempt, objective/teacher marks and feedback.
- `student_activity_events`: append-only audit history for submission, expiry, marking, correction and authorised reopening.

The blueprint defines teacher authoring/publication, student start/resume, revision-protected autosave, submission/expiry, safe teacher monitoring, teacher marking and atomic points integration RPC responsibilities. It records SECURITY DEFINER/search-path/grant/RLS expectations, idempotency and concurrency rules, candidate indexes, compatibility safeguards and test sequence.

Global Temmy requirements are built into the design: all subjects, international curricula, teacher-selected interface language independent of content language, Unicode/mixed-language content, RTL support, locale-aware formatting, configurable regional/academic structures and language-neutral persisted codes.

Important blockers are explicitly recorded rather than guessed:
1. Exact conversion from academic marks/partial marks to the existing activity reward points.
2. Verified unattended expiry worker capability for disconnected students.
3. Existing media/content and mathematical notation conventions.
4. Exact current-attempt/reopening state semantics.
5. Existing profile/preferences and frontend localization architecture.

No database migration, application code or live data was changed. The document is a design proposal pending review. Games remains deferred. GitHub `main` and production Supabase remain untouched.


## 26. Language preference architecture direction approved — 2026-11-25

The user approved the recommended first-stage scope: individual teacher preferences, individual student preferences and class defaults, while deferring school/organisation accounts and defaults. The design must retain a clean extension point for a future organisation-level fallback.

Read-only inspection established:
- `teacher_profiles.id` is aligned with `auth.uid()` through existing teacher profile RLS policies.
- `classes.teacher_id` references `teacher_profiles.id`; `students.class_id` references `classes.id`.
- `student_access.student_id` references `students.id` and is unique. Student language preference must attach to permanent `students.id`, never to a replaceable access credential.
- No organisation/settings table, language preference columns, matching language/locale routines, or relevant teacher/student/class triggers were found in the inspected public schema.
- `student_access` has no RLS policies returned by the inspection; keep student preference operations behind controlled RPCs and do not expose credential hashes.
- The existing `index.html` on `cloud-test` has no localization framework, translation resources, language selector, locale preference persistence or RTL direction handling. It uses browser-default `toLocaleString()` and two `localeCompare()` sort paths.

Created `docs/LOCALIZATION_ARCHITECTURE_DESIGN.md` on `cloud-test`. The proposal uses nullable BCP 47 language-tag fields on `teacher_profiles`, `students` and `classes`, with student resolution order individual -> class -> platform fallback and teacher resolution individual -> platform fallback. Exact supported-language list, platform fallback language and time-zone policy remain undecided. The proposal also defines shared translation resources, RTL/mixed-script handling, locale-aware formatting, controlled student RPCs, security requirements and staged rollout.

No SQL migration, application code or live data was changed. Before implementation, complete RLS/grants/function-ACL review, agree the language registry/fallback/time-zone policy, and resolve the Supabase project header ambiguity. All repository changes remain on `cloud-test`; GitHub `main` and production Supabase must remain untouched.

## 27. Dedicated localization preference RPCs approved — 2026-11-25

The user approved dedicated database RPCs for reading and writing all three first-stage language preferences:
- Teacher preference, using the authenticated teacher identity.
- Class default, with server-side verification that the authenticated teacher owns the class.
- Student preference, deriving the student from a verified access code rather than trusting a browser-supplied student ID.

These RPCs will be restricted to language-preference operations. Existing direct Supabase workflows for unrelated teacher profile, class and student information are to remain unchanged.

Read-only inspection of student_portal_login(text) and verify_student_access_code(text) confirmed that the login boundary returns stable student/class identity and does not return access-code hashes. Both existing functions are SECURITY DEFINER with search_path=public. Do not silently alter these legacy functions; new SECURITY DEFINER preference RPCs should use a restricted search path, fully qualified object references, minimal responses and explicit EXECUTE grants.

Documentation updated on cloud-test: docs/LOCALIZATION_ARCHITECTURE_DESIGN.md (commit afd7bd6705ce30b9241525daa648d6d8a182b6ae). No database migration, function, UI or data change has been made. GitHub main and production Supabase remain untouched.

Next: finish read-only review of the exact teacher/class/student preference write boundaries and settle the supported language registry, platform fallback and time-zone policy before drafting migration SQL.


## 28. Initial localization language registry and fallback approved — 2026-11-25

The user approved the initial supported interface-language registry and English platform fallback. The first-stage registry is:

| Language | BCP 47 tag |
|---|---|
| English | `en` |
| Arabic | `ar` |
| French | `fr` |
| Spanish | `es` |
| Portuguese | `pt` |
| Hindi | `hi` |
| Urdu | `ur` |
| Swahili | `sw` |
| Chinese (Simplified) | `zh-Hans` |

Platform fallback: English (`en`).

The registry remains extensible and must not be represented by a PostgreSQL enum. Registering a language does not claim that all interface screens are translated; translation-resource coverage must be tracked, and missing keys fall back to English while being surfaced during development/testing. Interface language remains independent of educational content language.

This approval settles the initial language registry and platform fallback only. The time-zone preference policy and translation-resource packaging/coverage rollout remain open. The detailed decision is recorded in `docs/LOCALIZATION_ARCHITECTURE_DESIGN.md`.

Documentation-only update on `cloud-test`; no migration, schema, app code, translation resources or user preference data changed. GitHub `main` and production Supabase remain untouched.

Next: decide the time-zone preference policy, then complete the remaining localization design and security review before drafting any migration.


## 29. Global time-zone preference policy approved — 2026-11-25

The user approved the time-zone design for the global platform:

- Store IANA time-zone identifiers (for example, `Asia/Muscat`, `Europe/London`, and `Africa/Lagos`), never fixed UTC offsets.
- Support individual teacher and student time-zone preferences and a class default time zone.
- Use individual preferences for personal date/time presentation; class defaults provide scheduling/context defaults where an individual preference is absent. Exact display-resolution rules must be made consistent across the UI/API.
- Server-side timestamps, deadlines, expiry instants, grading and points remain authoritative. Changing a display time zone must not move a deadline or reset a countdown.
- A device/browser time zone may be offered as an initial suggestion, but is not persisted as an authoritative preference without user confirmation.

Updated `docs/LOCALIZATION_ARCHITECTURE_DESIGN.md` on `cloud-test` (commit `1f98f94f0b4802487c6696f68ea217a2d811e22f`). This is a design decision only; no migration, application code or preference data has changed.

The initial language registry, English fallback, teacher/student/class preference scope, dedicated RPC boundary, and time-zone storage policy are now approved. Remaining design work includes translation-resource packaging/versioning and coverage/rollout targets, precise time-zone resolution in class-context views, and final security/compatibility review before migration drafting. GitHub `main` and production Supabase remain untouched.


## 30. Translation-resource architecture documented — 2026-11-25

Added the recommended translation-resource design to `docs/LOCALIZATION_ARCHITECTURE_DESIGN.md` on `cloud-test` (commit `77216d4decf07fd596f08fe320b39b722562511b`).

The design recommends:
- Source-controlled UTF-8 JSON resources separated by language and functional namespace, with English as the canonical key/fallback source.
- Stable semantic keys, named placeholders and ICU MessageFormat-compatible plural/select messages; the runtime parser/dependency must be evaluated and pinned before implementation.
- Central language metadata for BCP 47 tag, native name, text direction and translation coverage.
- Deterministic active-language -> English per-key fallback, safe missing-key diagnostics and measurable coverage by language/namespace.
- Automated resource validation, placeholder parity, duplicate-key checks, hard-coded UI-string review and RTL/mixed-script smoke tests.
- Reviewed, versioned resource bundles; no runtime external translation of classroom/student content.
- An incremental rollout recommendation beginning with shared English resources and Arabic RTL validation, then expanding the other approved languages.

This is a design recommendation, not a newly approved user constraint. No translation resource files, parser dependency, application code, UI, database migration or preference data were changed. All work remains on `cloud-test`; GitHub `main` and production Supabase remain untouched.

**Next:** continue the read-only security and compatibility review for the localization preference RPCs and time-zone resolution, then consolidate the final schema/API specification before any migration is drafted.

## 31. Localization time-zone resolution and compatibility safeguards documented — 2026-11-25

Expanded the localization design on cloud-test (commit 3ea34e440cd8ec1d870cae18d668f91db3dbf0f5) with deterministic time-zone display rules by context:
- Personal dashboards/history use the individual's explicit IANA preference; class-scoped items may use the class default where the individual has no preference.
- Class-wide timetables/events use the class time zone, with explicit labels when shown alongside personal-time equivalents.
- Activity deadlines remain immutable server instants; countdowns use server time and never change when display preferences change.
- Device time zone remains an unpersisted suggestion until user confirmation; UTC is the deterministic display fallback if no usable zone is available.
- Recurring local schedules retain the local wall time, recurrence rule and IANA zone; ambiguous/nonexistent daylight-saving times must be resolved explicitly.
- Interface locale and time zone remain independent settings.

### Compatibility/security review notes carried forward

- New preference RPCs remain narrowly scoped: teacher identity from auth.uid(); class ownership checked against the authenticated teacher; student identity derived only from a verified access code. No client-supplied student ID is authoritative.
- New SECURITY DEFINER routines must use an empty/restricted search_path, schema-qualified references, explicit identity/ownership checks, minimal response data, and explicit EXECUTE grants. Do not change legacy login functions or broaden direct access to student_access credentials.
- Existing direct workflows for unrelated teacher profile/class/student data remain unchanged.
- Read-only inspection of index.html confirms AUTH_REDIRECT_URL still points to the production classroom domain. This must be reviewed and changed to a test-only redirect before any browser authentication/UI testing; do not test the test project through the production redirect.
- The app remains a monolithic index.html with no localization framework/resources or language/time-zone selectors. No frontend localization work should begin until the safe test redirect and the implementation branch strategy are resolved.

No SQL, application code, redirect configuration, translation files or user preference data were changed in this review. GitHub main and production Supabase remain untouched.

**Next:** complete the exact preference RPC contract and schema naming/validation specification, then perform a final migration preflight against the isolated test project's identity, grants and current schema before writing SQL.

## 22. Global localization preference RPC and schema contract documented — 2026-11-25

Fetched the current localization design and implementation-progress files from GitHub `cloud-test`, then consolidated the approved language-preference boundary into a concrete API/schema specification.

Documented:
- Six proposed nullable preference fields: teacher/student individual interface language, class default interface language, and teacher/student/class IANA time zone.
- A non-enum language registry with the nine approved BCP 47 tags and English fallback.
- Exact six language RPC names, parameters, return contracts, caller roles and ownership/identity rules.
- Student identity derivation through the existing `verify_student_access_code(text)` helper; no client-supplied student ID.
- Teacher identity through `auth.uid()`; class default writes require server-side class ownership.
- Empty search path, schema-qualified references, minimal return data, explicit EXECUTE grants and no direct preference-table access for browser roles.
- A separate time-zone RPC contract is deliberately not folded into the approved language RPCs; its exact API boundary remains to be reviewed.
- A pre-migration checklist covering schema, grants, RLS, helper function ACLs, registry collisions, roles and test-project identity.

This is documentation/design only. No database field, registry table, RPC, SQL migration, application code or preference value has been created or changed. No SQL was run and no Supabase project was modified.

Commits on `cloud-test`:
- Localization contract: 072351a480fde95cde9d42b5eda779e7715d1f57
- Progress record: this documentation update (commit recorded in Git history)

Next: perform the final read-only test-project preflight against the exact current schema and function ACLs, then draft an additive migration for review. Do not apply it until the full SQL is reviewed and explicitly approved. GitHub `main` and production Supabase remain untouched.


### Read-only localization preflight prepared — 2026-11-25

Added `supabase/preflight_localization_preferences.sql` on `cloud-test`. The script is SELECT-only and checks:
- Current database/schema context.
- Existing columns, constraints and indexes on `teacher_profiles`, `students` and `classes`.
- Existing language/locale/time-zone registry-like tables and relations.
- RLS state, policies, table grants and column-level grants.
- Exact `verify_student_access_code(text)` definition, owner, SECURITY DEFINER setting, function configuration and EXECUTE ACL.
- Collisions with the six proposed language RPC names.
- Availability and role properties of `anon`, `authenticated`, `service_role` and `postgres`.
- Representative IANA time-zone catalog entries.

Commit: `b40e6d8b5e4f57edca94748d68ad84e91a79c8d2`.

The preflight has not been run. It must be run only after confirming the SQL Editor is connected to the separately named `temmy-smart-classroom-test` project. No database write, migration, preference field or RPC has been created. GitHub `main` and production Supabase remain untouched.


## Localization migration draft prepared — 2026-11-25

The user approved a narrowly scoped guard against direct browser-role changes to localization preference columns. Existing unrelated direct updates, RLS policies and legacy login functions are to remain unchanged.

Added draft `supabase/migrations/20261125000300_add_localization_preferences.sql` on `cloud-test`. It contains the language registry, nullable language/time-zone preference columns, language FKs, per-table preference write guards and the six approved language RPCs.

Updated `docs/LOCALIZATION_ARCHITECTURE_DESIGN.md` with the safeguard and the required review/test gates.

Commit for migration file: `43bd6c3e7db56963092433912c8f1daab25020fd`.
Design-document update commit: `01d634b2c679ca55162fb1076942e398e394180a`.

**Not applied:** this is repository-only SQL. No Supabase schema, function, trigger or preference data has been changed by this draft. Before execution, statically review the entire SQL and then test on the separately named `temmy-smart-classroom-test` project only. In particular verify the migration owner, invoker-trigger behaviour under actual API roles, unrelated-column compatibility, student access-code RPC behaviour, ownership checks, and all fallback paths. Confirm the dashboard project immediately before execution; the SQL itself cannot reliably distinguish two projects both named database `postgres`.

GitHub `main` and production Supabase remain untouched.


### Static review update — 2026-11-25

Reviewed the complete draft migration. Added preflight checks for collisions with both internal helper functions and required execution as `postgres`, so SECURITY DEFINER function ownership is explicit. Updated the architecture design with remaining verification gates, including real-role trigger tests and anonymous access-code abuse/rate-limit review.

Latest migration hardening commit: `25321d06e765373ddef4958f28687dc6a17e5b8a`.
Design review note commit: `0839ca808b337d1ea24d8e27e5309ac3ac20f53f`.

Still draft only. No SQL has been executed against Supabase. Do not apply until the test project is reconfirmed and the remaining security/behavioural review is completed.


### Student RPC security boundary — 2026-11-25

Following inspection of student access table grants, RLS, policies, login/verifier function ACLs and the browser login path, the migration was hardened:
- Student language RPCs now reject callers unless `auth.role() = 'service_role'`.
- Their EXECUTE grants are restricted to `service_role`; browser roles `anon` and `authenticated` are explicitly revoked.
- Commit: `851dca5d797d9b70e717ef433fefacd47a5fd326`.

Architecture documentation records the required server-side endpoint and persistent/distributed rate limiting. No Edge Function has been created or deployed yet. No database migration has been executed. Existing student login/verifier functions and browser login flow remain unchanged. Production remains untouched.


### Student Edge Function design — 2026-11-25

Added `docs/ADR_STUDENT_LOCALIZATION_EDGE_FUNCTION.md` (commit `23b99da1998fabad541065d0b3316100a138b4af`). It defines the proposed student-language endpoint contract, generic failure responses, server-only secrets, CORS/request validation, test cases, rollout gates and a shared atomic rate limiter. Upstash Redis is proposed subject to explicit user approval; a Postgres-backed atomic limiter remains an alternative. Example thresholds are proposals only.

No function source, credentials, Redis resources, deployment or database execution has been created. Production remains untouched.


### PostgreSQL student rate limiter design — 2026-11-25

User selected Supabase PostgreSQL instead of Upstash Redis. Added `docs/ADR_POSTGRES_STUDENT_RATE_LIMITER.md` (commit `40a21017a7ad6583eeb5428465c6e578cdf2d43f`). It proposes an atomic upsert-based shared limiter with separate HMAC source and credential fingerprints, dual windows, fail-closed behaviour, cleanup/capacity controls and tests. Example thresholds (20/source/10m, 100/source/hour, 5/credential/10m, 20/credential/hour) are provisional test values only, not production-approved. The trustworthiness of the client IP header must be verified on the exact hosted test endpoint; arbitrary XFF values are explicitly excluded.

No SQL migration, limiter table/function, Edge Function, secret or deployment has been created. No database changes have been applied. Production remains untouched.


### Draft PostgreSQL rate-limiter migration — 2026-11-25

Added `supabase/migrations/20261125000100_create_student_language_rate_limiter.sql` on `cloud-test` (initial commit `9102192aefa9da53d20a80aa3265863d741e7c8f`; SQL expression correction commit `9c6eaa189ccf70cec17fc0a73ca211cdf256ef89`). The draft creates a non-exposed `private` counter table, a service-role-only public RPC backed by atomic upserts, and a bounded cleanup RPC. It uses provisional test thresholds only. This is an unapplied draft and requires careful SQL/security review and test-project validation before execution. It assumes `public` is available for PostgREST RPC calls; API exposed-schema configuration remains unverified. Client-IP header trust and Edge Function implementation remain outstanding.

No migration has been executed; no schema/table/function has been created in the database. Production remains untouched.


### Rate limiter scope approved — 2026-11-25

User approved protecting the entire student access-code authentication pathway, not merely localization preference requests. The limiter should run before access-code verification in the existing student login flow. It should not require re-entering an access code for every request after a student session is established. The current SQL draft's `student_language_*` names are too narrow and must be generalized before application. Next: inspect the existing login Edge Function and frontend call path on `cloud-test`, then revise SQL and Edge Function integration together. No migration has been applied.


## 9. Environment verification update — 2026-12-19

- Inspected the published TEST site URL: `https://oyeleketemitope787-sys.github.io/temmy-smart-classroom-test/`.
- Confirmed it is served from repository `oyeleketemitope787-sys/temmy-smart-classroom-test`, branch `main`.
- Inspected both frontend source files: the published TEST site and `cloud-test` branch configure project ref `askhdgmjqezvwavfhqzj`.
- Reconciled this ref against the project-level screenshots and the earlier successful migration record in section 20: it belongs to the separate `temmy-smart-classroom-test` project in `ap-northeast-1`, not the separate `temmy-smart-classroom` project in `ap-southeast-1`.
- The Projects screenshot shows the separate `temmy-smart-classroom` project as paused. The `PRODUCTION` label previously observed was on the TEST project's internal `main` database branch and was incorrectly treated as the identity of the separate live Production project.
- The prior conclusion that the TEST app shared the live Production backend is superseded. TEST work may proceed against `askhdgmjqezvwavfhqzj` after a fresh Dashboard/SQL Editor name-and-ref check. Never select or modify the separate paused Production project.
- Prepared two additive review-draft migrations on `cloud-test`: `20261219000100_create_class_academic_periods_and_period_aggregate.sql` (class periods, period score/event ledger and transaction trigger) and `20261219000200_create_student_leadership_appointments.sql` (four roles, append-preserving appointments, title editing and audit). The period trigger deliberately leaves the current `record_student_point_transactions()` definition intact.
- Added `supabase/preflight_academic_period_leadership.sql` (read-only) and `docs/ACADEMIC_PERIOD_LEADERSHIP_TEST_PLAN.md` with preflight, functional, security and regression tests.
- These are repository drafts only. No SQL was executed and no database schema/data changed in this pass. The new event ledger intentionally does not backfill old transactions because class attribution is absent from the legacy ledger; transaction date comparisons currently use UTC and need timezone-boundary verification.

- Follow-up safe UI correction on `cloud-test`: updated the student reward progress denominator/label so the displayed fraction matches the next milestone (e.g. 0/50 toward Bronze), rather than showing a misleading fixed 0/500 while the copy says Bronze. Commit: `9d90ecf72eceacc4e55f02881075844190b49d3b`. This is not deployed to the published site.

- The supplied student-dashboard screenshot showed a reward-progress mismatch: “50 more points to Bronze” alongside “0 / 500 points”. The label is now corrected on `cloud-test` as recorded above; the published TEST site has not been changed.
- Safe work completed in this pass includes source/environment inspection, the branch-only reward-progress correction and documentation updates. No hosted database, published site, or production branch was changed.
- Next gate: continue leadership/academic-period implementation against the verified TEST project. First run the current read-only schema, trigger and RPC preflight in the `temmy-smart-classroom-test` SQL Editor; then prepare and review the additive migration. Keep all SQL/write actions confined to that project and keep the separate paused Production project untouched.


## 10. Environment identity correction — 2026-12-19

The prior section 9 conclusion that the TEST frontend shared the live Production backend is superseded. The user's project screenshots identify the two Supabase projects separately: `temmy-smart-classroom` in `ap-southeast-1` is paused; `temmy-smart-classroom-test` in `ap-northeast-1` is the non-paused TEST project with ref `askhdgmjqezvwavfhqzj`. The earlier record in section 20 independently confirms that the user ran the five points migrations successfully in the separately named TEST project and did not select the live Production project. The Supabase branch selector's `main / PRODUCTION` label inside the TEST project was not sufficient to classify the whole project as Production.

Both the TEST GitHub Pages source and development `cloud-test` source point to the TEST project ref. Continue with TEST implementation and verification only after rechecking the exact project name/ref in the dashboard before manual SQL execution. Keep the separate paused `temmy-smart-classroom` Production project untouched. This correction does not constitute approval to deploy to Production.


## 11. Academic-period and leadership implementation drafts — 2026-12-19

- Reconciled the Supabase environment records: TEST project is `temmy-smart-classroom-test` / `askhdgmjqezvwavfhqzj` in `ap-northeast-1`; the separate `temmy-smart-classroom` project in `ap-southeast-1` is paused.
- Added `supabase/migrations/20261219000100_create_class_academic_periods_and_period_aggregate.sql`: teacher-configured periods, inclusive date checks, active-period overlap guard, period-specific Aggregate score/event ledgers, original-period undo mapping, restricted score/period RPCs, and a point-transaction trigger. It does not replace the deployed `record_student_point_transactions()` function.
- The period migration revokes direct browser INSERT/UPDATE/DELETE on `point_transactions` while preserving existing SELECT access. Source inspection found teacher-facing point changes use trusted RPCs; direct browser references to `point_transactions` are reads only.
- Added `supabase/migrations/20261219000200_create_student_leadership_appointments.sql`: the four stable roles, per-period editable titles, snapshot-preserving appointment history, one active holder per role, one active role per student, atomic replacement/end RPCs and audit events.
- Added read-only preflight `supabase/preflight_academic_period_leadership.sql` and manual verification plan `docs/ACADEMIC_PERIOD_LEADERSHIP_TEST_PLAN.md`.
- Corrected the environment interpretation across the TEST repository's audit, grading, access-code, session, game and marketplace handover documents: the TEST project's internal `main / PRODUCTION` badge is not the separate paused main project. The TEST repository's documentation now points consistently to `temmy-smart-classroom-test` / `askhdgmjqezvwavfhqzj` for approved TEST work only.
- Reviewed transaction/class/period and leadership lock ordering; period score events are keyed by transaction ID and undo events map to the original period allocation. Existing negative deductions and marketplace transactions do not affect period Aggregate.
- Historical limitation recorded: because legacy `point_transactions` rows do not include `class_id`, do not backfill old rows using a student's current class. Period tracking begins with qualifying transactions after the period trigger is installed.
- Static source checks confirmed both migration files have balanced function delimiters and transaction wrappers, required role constraints and the intended insert trigger. No live PostgreSQL parser or database execution was available in this pass; SQL syntax/behaviour still require the read-only preflight and controlled TEST execution.
- **No SQL was executed and no database data/schema changed.** No frontend leadership UI has been committed yet. Continue only in `cloud-test` and the separate TEST project; the paused original project remains untouched.

## 12. Supabase TEST dashboard identity — user screenshot, 2026-12-19

The latest Supabase Project Overview screenshot confirms:
- Project name: `temmy-smart-classroom-test`.
- Project URL/ref: `https://askhdgmjqezvwavfhqzj.supabase.co` / `askhdgmjqezvwavfhqzj`.
- Region: `ap-northeast-1` (Northeast Asia / Tokyo).
- Status: Healthy.
- Compute: Nano.
- Supabase GitHub integration: no repository connected.
- Supabase database branches: none shown.
- Dashboard overview reports: no migrations and no backups.

This is project-level confirmation of the designated TEST target. The separate `temmy-smart-classroom` project in `ap-southeast-1` remains paused and off-limits.

The dashboard's “No migrations” overview is not treated as proof that no SQL was previously run manually in SQL Editor; earlier records report five points migrations were executed there. Nor does it show that current GitHub migration drafts have been applied. The live schema, deployed RPC definitions, triggers, grants and table existence must be verified by the read-only preflight before applying either new academic-period migration.

No GitHub-to-Supabase deployment integration is configured. GitHub commits to `cloud-test` therefore remain repository changes only; they do not automatically apply SQL or deploy the database. Both new academic-period/leadership migrations remain unapplied review drafts.

### Academic-period TEST preflight — results received 2026-12-19

Read-only results received from the user's Supabase SQL Editor session for the designated TEST project:

- Section 1: `current_database() = postgres`, role `postgres`, session timezone `UTC`. The dashboard project identity is separately confirmed as `temmy-smart-classroom-test` / `askhdgmjqezvwavfhqzj`.
- Section 2: required `classes`, `students`, `teacher_profiles` and `point_transactions` columns are present, including `created_at`, `reverses_transaction_id` and `reverses_action_type`.
- Section 5: `supabase_migrations.schema_migrations` is absent. This does not contradict the earlier manual SQL Editor migration record.
- Section 6: all five proposed academic-period/leadership tables are absent.
- Section 7: RLS is enabled on `point_transactions`, `student_point_accounts` and `student_point_operation_requests`; account and request tables show no direct policies. Point history currently has teacher INSERT and SELECT policies.
- Section 8: `anon` cannot SELECT or INSERT point history; `authenticated` can SELECT and INSERT, but cannot UPDATE or DELETE. The new period migration intentionally revokes direct browser-role INSERT/UPDATE/DELETE while preserving existing SELECT access. Before applying that hardening, verify every live writer is an appropriately owned SECURITY DEFINER RPC and no legitimate browser workflow depends on direct inserts.
- A prior result for Section 9 confirmed `record_student_point_transactions(uuid,uuid,jsonb)` can execute for `authenticated` and cannot execute for `anon`.

Still outstanding before migration approval: Section 3 full deployed function definitions; Section 4 existing user-defined trigger inventory; foreign-key/constraint and policy expression review; post-migration privilege and regression tests. No migration has been executed.

### Academic-period TEST preflight — Section 3 functions received 2026-12-19

The user supplied live `pg_get_functiondef` output for all four point-writing operations in TEST:

- `record_student_point_transactions(uuid,uuid,jsonb)`: SECURITY DEFINER, empty search_path; requires authenticated teacher identity; validates entries and reversal metadata; uses request idempotency; verifies active teacher-owned class and active students; locks original transactions and accounts; performs ledger inserts and global Aggregate/Spendable updates in one transaction.
- `purchase_marketplace_reward(uuid,uuid,uuid[])`: SECURITY DEFINER, empty search_path; uses teacher-scoped request idempotency, verifies reward/class/student ownership and active state, locks student accounts, checks Spendable affordability, inserts marketplace transaction/purchase linkage and deducts Spendable only.
- `refund_marketplace_purchase(uuid,uuid)`: SECURITY DEFINER, empty search_path; validates purchase ownership and exact original marketplace transaction, prevents duplicate reversal, locks the student account, inserts an `undo` transaction linked to the original marketplace transaction and restores Spendable only.
- `record_student_punctuality(uuid,uuid[],text,integer,date)`: SECURITY DEFINER, empty search_path; locks the teacher-owned class and active students, writes punctuality records/adjustments and invokes `record_student_point_transactions` inside the same transaction.

These bodies support retaining the existing RPCs unchanged. The period trigger returns without a score change for marketplace purchases and marketplace refunds because purchases have no period allocation to reverse. Positive/activity-score records and undo of an existing period allocation are handled by the new period event ledger.

Additional metadata is still required before deciding whether to revoke authenticated direct INSERT safely: confirm the actual owner of all four SECURITY DEFINER functions and the table privileges of each owner. Section 4 trigger inventory is also outstanding. No SQL has been executed.

- Section 4 trigger result received: among `students`, `point_transactions` and `classes`, the only user-defined trigger is `initialise_student_point_account_after_insert` on `students`, calling `initialise_student_point_account()`. No trigger exists on `point_transactions` or `classes`. The existing student account initialisation trigger is to remain unchanged. No duplicate period-score trigger was found.

- Function-owner/privilege query received: all four point-writing functions are owned by `postgres`, are SECURITY DEFINER with `search_path=""`, and their owner has INSERT on `public.point_transactions`. `authenticated` can execute all four; `anon` cannot. This verifies that the planned revocation of direct authenticated INSERT will not remove the trusted functions' underlying table INSERT permission.
- Combined with the Section 4 trigger inventory, no existing transaction trigger needs to be retained/merged. The existing student account-initialisation trigger remains unchanged.

- Final pre-migration checks completed: Section 4 found no existing trigger on `point_transactions` or `classes`; the only trigger is the current student account initializer. The function-owner query confirmed all four deployed points writers run SECURITY DEFINER as `postgres`, use an empty search_path, and their owner has INSERT privilege on `point_transactions`; authenticated can execute them, anon cannot.
- Reduced lock-order risk in period trigger draft: changed the trigger to lock the selected active period row `FOR SHARE` after reading the student's current class, instead of taking a class-row lock after the student may already be locked by marketplace purchase. Teacher period edits continue to lock class then update the period row.
- Revised migration 1 commit: `8cf56669b6f264e0c31ba28eac704a287407884d`.
- Migration 1 is now ready for controlled execution in the verified TEST project after one last visual confirmation of project name/ref in Dashboard and SQL Editor. Run migration 1 by itself; do not combine it with migration 2. After it succeeds, perform the migration-1 post-checks and behavioural tests before running migration 2.

- Added read-only migration-1 postflight: `supabase/postflight_academic_periods.sql` (commit `2786195a776193ad7e610860f3518999bee0f915`). It checks new table existence/RLS/grants, trigger definitions, teacher RPC owner/search_path/grants, preserved points-writer ownership and privileges, and the existing student-account initializer trigger.


## 2026-12-20 — Academic Periods, Aggregate Points and Leadership TEST completion

- Migration 1 and Migration 2 have been applied successfully to TEST project temmy-smart-classroom-test / askhdgmjqezvwavfhqzj. Production remains paused and untouched.
- Migration 1 passed all eight structural/security postflight checks and the controlled QA accounting tests: positive awards, negative behaviour deductions, signed activity-score corrections, marketplace purchase/refund isolation, exact award reversal, reversal after period closure, idempotency, and final score/event-ledger reconciliation.
- Migration 2 passed role seeding, table RLS/privilege checks, four teacher RPC security checks, title editing/audit, four appointments, appointment ending, atomic Captain replacement, preservation of history, restoration of the QA leadership arrangement, and point-correction leadership retention.
- Student transfer has been explicitly excluded from Temmy Smart Classroom scope; it belongs to Temmy Learning Hub.
- Corrected SQL issues discovered during TEST: reserved alias in Leadership summary (CURRENT_ROLE) and ambiguous ranking output-column reference in the period score RPC. The Leadership migration alias was corrected; the period score function was hotfixed in TEST and the base Migration 1 draft now contains the qualification for fresh installs.
- Added teacher-facing Academic Periods & Leadership UI in index.html and js/academic-periods.js on cloud-test. Static JavaScript syntax check passed. UI has not yet been browser-tested or deployed to the separate TEST frontend site.
- Remaining before Production readiness: TEST browser preview/end-to-end testing, regression suite, second-teacher authorization checks, UTC date-boundary/timezone decision, and a reconciled clean Production migration sequence. No Production writes or deployment have been performed.


## 2026-12-20 — Separate TEST frontend preview prepared

- The separate deployed TEST frontend repository (temmy-smart-classroom-test) uses a newer layout than the development source repository, so its existing page was not overwritten.
- Prepared draft pull request #7: https://github.com/oyeleketemitope787-sys/temmy-smart-classroom-test/pull/7 from branch academic-period-leadership-preview to main. The PR is open, draft, and unmerged.
- Preview branch includes the Academic Periods & Leadership tab, class/period selection, period details, score ranking, role title management, appointments/replacements/ending, appointment history and audit history.
- Preview source-level checks passed: JavaScript syntax, navigation wiring, module loading, all required teacher RPC calls, and no direct browser queries to protected period/leadership tables.
- TEST frontend deployment branch main has not been modified. Production remains untouched. Browser validation can begin only after the TEST preview PR is reviewed and merged/deployed to the TEST site.

## 2026-12-20 — Student Avatar Library final TEST preparation

- Confirmed the remaining pre-Production feature is the Student Avatar Library already represented in the separate TEST frontend.
- Verified the TEST Pages branch contains all 12 expected WebP assets in `assets/student-avatars/`; all seed paths match existing files.
- Static frontend review: all five inline scripts parse; avatar state/save/login/logout use authenticated RPC calls; no direct browser query to `avatar_library` or `student_avatar_selections`; raw avatar session tokens are held in memory and are not written to localStorage/sessionStorage.
- Reviewed the existing TEST `student_portal_sessions` schema previously inspected in the TEST project: token hash, created/expiry/revocation timestamps; exact 12-hour expiry check; SHA-256 hash-format check; student foreign key and unique token hash. The avatar login candidate sets `expires_at = created_at + 12 hours` using one captured timestamp to meet that constraint.
- Hardened the review migration: new functions use CREATE FUNCTION (fail on name collision rather than silently replace), existing triggers are not dropped, PUBLIC/anon/authenticated/service_role direct EXECUTE is revoked before only the intended browser RPC grants are added, and outstanding sessions are revoked on access credential update/deactivation, access-row deletion and student deactivation.
- Existing `verify_student_access_code(text)` and `student_portal_login(text)` are not replaced. Existing access-code expiry/lockout enforcement semantics are intentionally not changed by this feature. The previously inspected verify function did not itself enforce `expires_at`, `locked_until` or `failed_attempt_count`; this remains a separate authentication review item and is not claimed as fixed here.
- Added read-only TEST preflight: `supabase/preflight_student_avatar_library.sql`.
- Added review-only SQL candidates outside `supabase/migrations/`: `supabase/review-drafts/20261220000200_student_avatar_library.sql` and `supabase/review-drafts/20261220000300_student_avatar_catalogue_seed.sql`.
- Added read-only postflight: `supabase/postflight_student_avatar_library.sql`.
- Added acceptance plan: `docs/STUDENT_AVATAR_LIBRARY_TEST_PLAN.md`.
- No avatar database migration or seed has been executed. Next action is to review the read-only preflight output from the verified TEST project; after that, explicitly approve and run the schema/session migration, then run the catalogue seed separately. Complete database postflight and browser tests with a dedicated QA student before marking the feature complete.
- No Production repository, Production Supabase project, or Production website has been modified.

## 2026-12-20 — Personal student leadership display

- Implemented the student-facing personal leadership card in the TEST frontend branch `feature/student-avatar-library`.
- A student sees the card only when their own verified portal session has an unended appointment in an active academic period for their current class.
- The card displays only the student's own title, crown and ACTIVE status, plus the agreed character quote: “Leadership is doing what is right, showing respect, taking responsibility and setting a good example every day. A true leader leads by example.”
- No classmate directory, peer leadership names, peer appointment data or appointment history is returned to students.
- Added `get_student_my_leadership(text)` to the reviewed avatar/session TEST migration candidate. It accepts only a portal session token, resolves identity through `_get_student_id_from_portal_session`, and returns only `role_key` and the caller's own `title`. It is a volatile SECURITY DEFINER function because the session helper performs row locks; search_path is restricted to `pg_catalog`.
- Added the RPC to TEST preflight/postflight and added browser acceptance tests for all four roles, non-appointed students, replacement/ended appointments, cross-student privacy and separation from Math Champion.
- Frontend static validation passed: all five inline scripts parse. No direct browser table access or student-ID parameter is introduced.
- The database migration remains in `supabase/review-drafts/`; it has not been executed. The Student Avatar Library/portal-session preflight remains the next database action before explicit TEST migration approval. Production is untouched.

## 2026-12-20 — Diagnostic of existing avatar installation and targeted personal-leadership RPC

- Read-only TEST diagnostic confirmed `avatar_library`, `student_avatar_selections` and `student_portal_sessions` already exist with postgres ownership and RLS enabled.
- Existing catalogue is fully seeded: 12 rows, 12 active, exactly one active default. Two student avatar selections already exist; preserve them.
- Existing student portal session helper, avatar login, avatar read/save and logout RPCs are present. The session table retains its fixed 12-hour expiry constraint. Direct browser/service_role table access on the inspected avatar/session tables is false.
- The diagnostic did not find `get_student_my_leadership(text)`. Therefore the all-in-one avatar/session migration and catalogue seed must not be run on this existing database.
- Prepared narrow additive SQL candidate `supabase/review-drafts/20261220000400_add_student_personal_leadership_rpc.sql`. It validates dependencies, fails on an existing function, derives identity only through the existing verified session helper, returns only the caller's own role key/title for an active appointment and period, and grants EXECUTE only to anon/authenticated portal clients.
- No database write was performed. Next: run this targeted patch in TEST only after confirming the preflight output and target project; then run the read-only postflight and browser tests for all four role types, non-appointed students and cross-student privacy. No Production changes.

## 2026-12-20 — Classroom Rules final feature preparation

- User approved only the supplied eight-rule general classroom card. Separate Mathematics classroom rule sets are explicitly out of scope.
- Approved rule headings/descriptions and sequence are retained: Be Kind and Respectful; Listen Carefully; Be Prepared; Participate Actively; Think Positively; Keep Our Classroom Clean; Work Cooperatively; Do Your Best.
- Both portals use the same per-class rules. Teachers can edit each rule's title and description, while the eight rule identities, order and emoji icons remain fixed.
- Added the Classroom Rules teacher workspace/navigation and a class-specific Edit Rules modal to the TEST Pages branch `feature/student-avatar-library`.
- Added the personal Student Portal Classroom Rules card; the student RPC call passes only the current session token. The backend derives the student and class server-side and never accepts a client-supplied student/class identifier.
- Added motto: “There's no smart classroom without smart rules.” The approved support line and “Good Choices, Bright Futures!” footer are included.
- Prepared TEST-only review SQL `supabase/review-drafts/20261220000500_classroom_rules.sql`, read-only preflight/postflight scripts and the test plan. The table is class-linked with ON DELETE CASCADE, RLS enabled, no direct browser table privileges, an eight-rule default seed for existing/new classes, and teacher/student scoped SECURITY DEFINER RPCs.
- Frontend code is committed; all five inline scripts pass syntax parsing. GitHub Pages build was triggered and remains subject to completion check.
- Database SQL has not been executed. Next: verify Pages build, run the read-only TEST preflight, review its results, then obtain explicit approval before applying only the Classroom Rules patch in TEST. Production remains untouched.

## 2026-12-20 — Classroom Rules display frequency approved

- User chose **First student login and teacher reminders**.
- Teacher experience: after each successful teacher login, show a full-page Classroom Rules landing experience before the regular workspace. Teacher can Skip for now or Remind Students; reminder targets one selected class. The Edit Rules workspace remains accessible later.
- Student experience: show the full-page rules on the first successful Student Portal login for that class, then only after a teacher reminder. Student selects I Understand — Continue.
- Teacher reminders are class-specific and shown on the student's next Student Portal entry; no real-time push delivery is in scope.
- Rules page remains accessible from the student dashboard at all times.
- The minimum persistence needed to support this frequency is now in scope: rules_revision and reminder_revision per class, plus each student's acknowledged revisions/timestamp per class. This is not a compliance report, behaviour score, points penalty or disciplinary record.
- Editing rule wording increments rules_revision but does not itself force a student prompt; teacher can choose Remind Students when appropriate.
- Retain the presentation message “Teacher Cares & Wants The Best for YOU” as well as “There's no smart classroom without smart rules.”
- This is a design approval only. The existing SQL candidate and frontend page-level implementation do not yet implement the full landing/reminder/acknowledgement workflow and must be revised before execution/release. No database migration has been run for Classroom Rules. Production remains untouched.

## 2026-12-20 — First-login/reminder workflow implementation prepared

- Revised the Classroom Rules SQL candidate to include `rules_revision` and `reminder_revision` on each class rules row.
- Added private per-student/per-class acknowledgement state containing acknowledged rules revision, reminder revision and timestamp. The acknowledgement table has RLS enabled, no browser policies and no direct anon/authenticated/service_role table privileges; it cascades on class or student deletion.
- Added teacher RPC `teacher_remind_classroom_rules(uuid)`. It verifies active class ownership, increments only that class's reminder revision and returns only the active class student count.
- Updated `get_student_classroom_rules(text)` to derive the student/class through the verified portal session and return only that class's eight rules, revisions and a boolean indicating whether the first-login/reminder landing is due.
- Added `acknowledge_student_classroom_rules(text,bigint,bigint)`. It accepts a session token and the revisions actually displayed, not a student ID or class ID. It stores minimal acknowledgement state and prevents a reminder created after the student loaded the page from being incorrectly marked as seen.
- Updated preflight/postflight scripts and the acceptance plan for both tables, revisions, five portal RPCs, class-specific reminders and first-login-only acknowledgement.
- TEST frontend changes committed to `feature/student-avatar-library`: teacher full-page login landing with Skip for now / Remind Students, class picker, landing reminder plus workspace reminder action; student full-page first-login/reminder landing with I Understand — Continue, and persistent View Classroom Rules access from the dashboard. Student reminders are delivered on the next Student Portal login, not by interrupting an open session.
- Student state and acknowledgement calls are token-bound. Teacher calls verify auth-session ownership server-side through the RPCs. Existing avatar and leadership behaviour is unchanged.
- Static frontend JavaScript syntax checks currently pass for all five inline scripts. The TEST database migration is not executed; the GitHub Pages build and browser tests remain pending. Production is untouched.

## Final implementation verification notes — 2026-12-20

- The teacher rules landing is started immediately after the primary teacher class workspace render, before slower optional group/activity/marketplace loads complete.
- Teacher Skip/Remind dismissal is kept in per-tab sessionStorage for that authenticated teacher ID; it survives page refresh within that tab, and is cleared at sign-out or auth identity change so a new login sees the landing again.
- The student rules loading gate opens the full-page layer while the session-bound RPC resolves, preventing a brief dashboard flash before the first-login/reminder decision.
- Student rules are loaded before avatar and leadership panels so the required landing is shown promptly. If the RPC fails, the student layer closes and the dashboard shows a retry state rather than trapping the student.
- The persistent student View Classroom Rules action is view-only and does not create/alter acknowledgement state.
- Teacher reminder requests are guarded against duplicate clicks while the RPC is in flight.
- Both desktop and mobile layouts have responsive two-column/single-column rule cards, high-contrast navy/gold header and bold typography. The teacher-care slogan is present in teacher and student landing/card views.
- All five inline JavaScript blocks pass JavaScript syntax parsing in the current TEST branch.
- Static review of the SQL candidate passed structural checks: two tables, five scoped RPCs, RLS/no direct table grants, session-token-bound student identity, fixed rule order, revision semantics, class/student cascade deletion and read-only preflight/postflight. This is source inspection only, not a live PostgreSQL execution.
- GitHub Pages build and deployment completed successfully for TEST frontend commit `6d746733ac25add6f34d26eb723f3f7b5844973e` on `feature/student-avatar-library` (run `50561854667`). The page is deployed to the dedicated TEST GitHub Pages site; browser-level sign-in and interaction verification is still pending until the TEST database patch is applied.
- The TEST SQL migration remains an unexecuted review candidate until the read-only preflight output is checked. Production is untouched.
