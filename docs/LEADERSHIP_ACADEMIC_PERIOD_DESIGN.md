# Temmy Smart Classroom — Leadership and Academic Period Design

**Target branch:** `cloud-test`  
**Status:** Approved design committed; implementation held at the database integration gate because the published TEST frontend and `cloud-test` source both target a Supabase project previously labelled PRODUCTION.  
**Production:** `main` must remain untouched.

## 1. Approved behaviour

Leadership positions are independent:
- Captain
- Disciplinary Prefect
- Sanitary Prefect 1
- Sanitary Prefect 2

A crown identifies the current holder of a position. When a successor is officially appointed, the previous appointment is ended and the crown moves to the successor. The former holder remains in appointment history. Changing one position never changes another position.

A student may hold only one leadership position in a given class academic period. Fresh appointments are made for each academic period. Formal corrections to points do not silently remove an appointment. Teacher-approved changes must retain an audit reason.

Class Champion ranking remains separate from leadership appointments.

## 2. Academic periods

Teachers configure periods for each class using:
- period name (for example, Term 1);
- start date;
- end date;
- active/inactive state.

Dates are inclusive. A class may have only one active period at a time. Period boundaries must be validated, and overlapping active periods for the same class must be rejected. A period's identity is a stable UUID; changing its display name must not rewrite historical appointments or scores.

The first period is explicitly created by the teacher. Do not silently infer a school calendar or create a period from the device clock.

## 3. Period-specific Aggregate Points

Keep `student_point_accounts.aggregate_points` and `spendable_points` unchanged as the existing student-wide balances.

Add a separate period score keyed by:
- class_id;
- academic_period_id;
- student_id.

A valid points transaction contributes to the period Aggregate score only when it is recorded for a student who belongs to that class and an active period covers the server transaction timestamp.

Accounting follows the existing approved Aggregate policy:
- positive and activity_score awards increase period Aggregate Points;
- negative deductions do not reduce Aggregate Points;
- undo of positive/activity_score reverses the corresponding period Aggregate contribution;
- marketplace_purchase does not change Aggregate Points;
- undo of marketplace_purchase does not change Aggregate Points.

Spendable Points are never used for leadership eligibility or milestone ordering.

A transfer to another class starts with zero period Aggregate Points in the receiving class's period. Prior class-period scores and appointments remain historical. Do not recalculate old transactions against a student's current class.

## 4. Transaction integration requirement

The existing production-like hosted function definition for `record_student_point_transactions` is more complete than the older repository migration draft: it validates reversals, locks original transactions, checks request idempotency and performs account updates atomically.

Do not replace it with the older draft.

The period-score update must be integrated into the currently verified function body or a carefully designed database trigger that:
- uses the transaction's class and period context at insertion time;
- applies the exact Aggregate inclusion/reversal rules above;
- is transactionally atomic with the ledger and account updates;
- does not double-count retries;
- does not affect marketplace deductions;
- preserves historical class attribution on transfers.

Before implementation, inspect the current hosted trigger inventory and verify that the final approach cannot duplicate an existing period update.

## 5. Appointment history and current crowns

Use an append-preserving appointment history model. Each appointment should retain:
- appointment ID;
- class, academic period and student;
- stable role key and title snapshot at appointment time;
- appointed_at and ended_at server timestamps;
- appointing teacher;
- ending/replacement teacher where applicable;
- reason and audit metadata.

Enforce at database level:
- at most one active holder per role, class and academic period;
- at most one active leadership appointment per student, class and academic period;
- valid student/class/period relationships;
- teacher ownership of the class for every create, replace, end or settings operation.

Current crowns are derived from active appointments, not a permanent student award field. A replacement ends the previous appointment and creates the successor appointment in one transaction. Appointment history must never be deleted as a normal rotation action.

Role titles are teacher-editable through an authorised operation, while stable role keys remain unchanged.

## 6. Appointment selection and milestone ordering

The class-period Aggregate score is the only points measure used for leadership milestone ordering. Use server-recorded transaction timestamps and a deterministic tie-breaker (transaction UUID) for simultaneous milestones.

A teacher confirms the appointment. Do not automatically appoint a student solely because a client-side ranking changes. Once appointed, later formal points corrections do not silently revoke the appointment.

The exact candidate/eligibility presentation should expose the server-derived period score and milestone order, while leaving the appointment decision auditable.

## 7. Security

All new tables should have RLS enabled and no direct browser-role table grants. Use narrowly scoped SECURITY DEFINER RPCs with an empty search_path, fully qualified object names, explicit auth.uid() checks, teacher/class ownership checks, and restricted EXECUTE grants.

Never trust client-supplied teacher IDs, timestamps, Aggregate totals, appointment history, or current-holder flags. Server timestamps determine appointment and transaction ordering.

Keep the existing `student_point_accounts` and `student_point_operation_requests` inaccessible directly to anon/authenticated roles. Do not weaken their current RLS posture.

## 8. UI scope

Add a Leadership area to the teacher interface:
- class and academic-period selector;
- period setup/edit controls;
- four role cards showing current holder or vacant state;
- period Aggregate Points and deterministic milestone order;
- teacher appointment/replacement/end controls with required reason;
- role-title editing;
- appointment history.

Show a crown next to the current holder in the class student list/leaderboard and relevant student views. Crown state comes from the server's current-appointment query and refreshes after a successful appointment change. Do not infer crown state from points alone.

## 9. Required verification

Use an isolated disposable database with representative schema and test fixtures. Test:
1. teacher can create and edit periods only for their own class;
2. overlapping active periods are rejected;
3. each of the four roles has an independent current holder;
4. replacing one role moves only that role's crown;
5. a student cannot hold two roles in the same class-period;
6. another teacher cannot appoint or inspect restricted class records;
7. period Aggregate increments on positive/activity_score awards;
8. negative deductions and marketplace purchases do not reduce period Aggregate;
9. undo of positive/activity_score reverses period Aggregate exactly once;
10. request retry does not double-count period Aggregate;
11. student transfer starts at zero in receiving class-period and retains previous history;
12. formal points correction does not silently remove an appointment;
13. simultaneous milestone timestamps resolve deterministically;
14. inactive/expired periods do not receive new period score entries;
15. appointment replacement and history writes are atomic;
16. direct table access is denied to anon/authenticated;
17. existing points, marketplace, student access, and class deletion workflows remain unaffected.

## 10. Release gate

The previously reported Supabase project reference `askhdgmjqezvwavfhqzj` had a dashboard label reported as PRODUCTION. Read-only schema inspection does not establish that writes are safe. No migration, trigger, RPC, seed, or hosted database change may be applied until the isolated TEST target is positively verified.

**Environment verification update (2026-12-19):** The published GitHub Pages site `https://oyeleketemitope787-sys.github.io/temmy-smart-classroom-test/` is served from `oyeleketemitope787-sys/temmy-smart-classroom-test` (`main`). Its `index.html` hardcodes `https://askhdgmjqezvwavfhqzj.supabase.co`. The working `cloud-test` branch of `oyeleketemitope787-sys/temmy-smart-classroom` also hardcodes that same project URL. This confirms that neither the published TEST frontend nor the current development source is configured to a separate Supabase project. The prior dashboard label warning therefore remains unresolved and is now treated as a confirmed shared-backend mapping. No database migration, trigger, RPC, seed, or other hosted write is authorised until a separate isolated TEST project is provisioned/identified, its project reference and dashboard identity are verified, and the development source is deliberately pointed to it.

Do not deploy to `main` or production without explicit approval.