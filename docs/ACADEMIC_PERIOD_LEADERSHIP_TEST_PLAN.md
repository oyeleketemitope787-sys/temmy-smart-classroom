# Academic Period and Leadership — TEST Plan

**Target:** Supabase project `temmy-smart-classroom-test`, ref `askhdgmjqezvwavfhqzj` only.  
**Code branch:** `cloud-test`.  
**Production:** The separate `temmy-smart-classroom` project is paused and must remain untouched.  
**Status:** SQL migrations are repository review drafts only. They have not been executed by this change.

## Before any SQL execution

1. Open the Supabase Dashboard project named `temmy-smart-classroom-test`.
2. Confirm project reference `askhdgmjqezvwavfhqzj` and region `ap-northeast-1`.
3. Open that project's SQL Editor and recheck its displayed project name/reference.
4. Run `supabase/preflight_academic_period_leadership.sql` and retain the output.
5. Confirm the deployed `record_student_point_transactions` definition still includes the previously reviewed reversal validation, request idempotency, deterministic locks and atomic account updates.
6. Confirm no existing user-defined point_transactions trigger already updates a period ledger.
7. Do not select, resume, query-write, or otherwise modify the separate paused `temmy-smart-classroom` project.

## Migration order

1. `20261219000100_create_class_academic_periods_and_period_aggregate.sql`
2. `20261219000200_create_student_leadership_appointments.sql`

Do not run migration 2 unless migration 1 completed and its post-migration checks passed. These files do not replace the existing points RPC.

## Academic period tests

- Teacher can list/create/edit periods only for an active class they own.
- Period name, inclusive start date, inclusive end date and active flag persist.
- Invalid date ranges are rejected.
- Two active periods with overlapping inclusive date ranges for the same class are rejected, including concurrent creation attempts.
- Non-overlapping active periods are allowed; an inactive period does not receive new period Aggregate events.
- Renaming a period does not change its UUID or historical events.
- Other teachers cannot read or edit the period through the RPCs.
- Direct anon/authenticated table access is denied; only the narrow authenticated RPCs are callable.

## Period Aggregate accounting tests

Run with disposable TEST students and record all transaction IDs.

- Positive award during an active period increments that student's period Aggregate exactly once.
- Activity-score positive delta increments period Aggregate.
- Activity-score negative correction changes period Aggregate by the signed correction.
- Negative behaviour deduction does not reduce period Aggregate.
- Marketplace purchase does not change period Aggregate.
- Undo of a period positive award reverses the exact original period allocation once.
- Undo of a marketplace purchase does not change period Aggregate.
- Retry of a previously completed points request does not duplicate the period event.
- Reversal after the period closes still reverses the original period allocation.
- Student transaction after transfer is attributed to the receiving class's active period; the old class-period total remains unchanged.
- A transaction outside an active period's inclusive date range does not create a period event.
- Calendar-date comparison uses the transaction's UTC date (`created_at AT TIME ZONE 'UTC'`). Validate period-boundary behaviour against this rule before release; a later class-time-zone integration may change the calendar-date interpretation.
- Reconciliation: each score row equals the sum of its period event deltas.

**Historical limitation:** Existing `point_transactions` rows do not contain `class_id`. The migration intentionally does not backfill old transactions because a student's current class cannot safely establish the class they belonged to when an older transaction was created. Period Aggregate tracking begins with qualifying transactions inserted after the trigger is installed. Do not invent or infer historical class attribution.

## Leadership tests

- Each period starts with the four stable roles: Captain, Disciplinary Prefect, Sanitary Prefect 1, Sanitary Prefect 2.
- A teacher can rename a role title with a required audit reason; stable role key and earlier title snapshots remain unchanged.
- Teacher can appoint a student only within their own class and period.
- A student cannot hold two active roles in one class-period.
- Each role can have at most one active holder.
- Appointing a successor ends the previous holder's appointment and creates the new appointment atomically; only that role's crown moves.
- Ending an appointment requires a reason and preserves its history.
- A later points correction does not automatically remove an appointment.
- A new academic period has fresh, independent appointments.
- Another teacher cannot inspect or mutate appointment details.
- Class deletion cascades the new class-period scores, events, leadership settings, appointments and audit rows in accordance with the existing full class-deletion requirement.

## Regression tests

- Existing points award, undo, punctuality, activity-score, marketplace purchase and refund operations still complete with their existing validation/idempotency behavior.
- Global Aggregate/Spendable account values remain correct.
- Marketplace still changes Spendable only.
- Student access-code login, history, point summary, class operations and existing activity workflows remain unchanged.
- No client can directly write balances, point transaction history, period events, period settings, appointments or audit rows. Existing authenticated SELECT access to point history remains intact.

## Release boundary

A successful migration application is not production approval. Keep all implementation and behavioural testing inside the separately named TEST project. No deployment to production is authorized by this plan.


## Additional implementation safeguards — 2026-12-19

- Before the period trigger is enabled, verify that browser roles cannot directly INSERT/UPDATE/DELETE `point_transactions`; the migration revokes those privileges and preserves SELECT history reads. All visible teacher point mutations in both repositories were inspected and use RPC calls.
- Confirm deployed points-writing functions execute as trusted SECURITY DEFINER owners so their inserts continue to work after browser table-write privileges are revoked.
- Confirm class-first lock ordering across points, period editing and leadership appointment operations, and run concurrent overlap/appointment tests in TEST.

## Live preflight evidence update — 2026-12-19

The TEST database has returned the following read-only results:

- All four live points writers (`record_student_point_transactions`, `purchase_marketplace_reward`, `refund_marketplace_purchase`, `record_student_punctuality`) are SECURITY DEFINER with `search_path=""`.
- Their supplied definitions show the existing teacher authentication, ownership checks, idempotency, row locking and atomic point-ledger/account operations. The existing definitions must remain unchanged during the first migration.
- Direct authenticated INSERT on `point_transactions` is currently permitted, while authenticated UPDATE/DELETE and all anon history access are denied. Browser-source inspection shows point-history access is read-only and teacher mutations call RPCs. The migration proposes revoking direct browser-role INSERT as well as UPDATE/DELETE.
- Before applying that revoke, inspect the actual function owners and verify each owner has INSERT privilege on `public.point_transactions`. Do not rely on SECURITY DEFINER alone without checking ownership/grants.
- Existing trigger inventory (Section 4) remains outstanding.

- Final function-owner check passed: all four deployed points-writing functions are owned by `postgres`, SECURITY DEFINER with empty search_path, have owner INSERT privilege on `point_transactions`, are executable by `authenticated`, and are not executable by `anon`.
- Section 4 trigger inventory passed: the only inspected trigger is `initialise_student_point_account_after_insert` on `students`; no existing `point_transactions` or `classes` trigger was found.
- Lock-order improvement applied to migration 1: the period-scoring trigger now locks only the matching academic-period row `FOR SHARE`, rather than taking a second class-row lock after the student lock. This avoids a class/student lock cycle with the existing marketplace purchase RPC. Period edit/save remains class-first, then period-row update.
