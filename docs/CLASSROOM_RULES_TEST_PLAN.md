# Classroom Rules — TEST acceptance plan

## Approved scope

- Use only the approved eight general classroom rules from the user-supplied “Our Classroom Rules” card.
- Display the same rules in the Teacher Portal and Student Portal.
- Teacher has an Edit Rules button and can edit the title and description of each rule for the selected class. The teacher can also issue a class-specific reminder from the landing page or Classroom Rules workspace.
- Keep the eight rule IDs, order and emoji identifiers fixed. Teacher edits wording only.
- Keep the heading “Our Classroom Rules”, supporting line “Respect • Learn • Support • Succeed”, footer “Good Choices, Bright Futures!” and platform motto “There's no smart classroom without smart rules.”
- Do not implement separate Mathematics rules, teacher-facing acknowledgement reports, points penalties, disciplinary automation, rule deletion/reordering, push/email/SMS delivery, real-time interruption of already-open student sessions, or a multi-step approval workflow. Only minimal per-student acknowledgement state required for first-login/reminder display is in scope.

## Approved display and reminder behaviour

### Teacher landing experience
- After every successful teacher login, show a full-page Classroom Rules landing experience before the normal teacher workspace.
- Show the selected class's eight rules, the approved headings/values, and the messages "Teacher Cares & Wants The Best for YOU" and "There's no smart classroom without smart rules."
- Provide **Skip for now** and **Remind Students** actions. Skipping continues to the regular teacher dashboard without sending a reminder.
- Remind Students is class-specific. The teacher selects the target class (default to the currently selected class) and can issue a reminder from the landing experience or the Classroom Rules page.
- A reminder is queued for every student in that class and is shown the next time each student opens the Student Portal. It does not expose one student's acknowledgement state to another student.
- The Classroom Rules workspace remains accessible from teacher navigation. Its **Edit Rules** button continues to edit titles/descriptions for the selected class.

### Student landing experience
- On the student's first successful Student Portal login for their class, show the full-page Classroom Rules experience before the normal student dashboard.
- After that first acknowledgement, do not show it on every login.
- Show it again when the teacher issues a new reminder for that student's class.
- Student action: **I Understand — Continue**. Store only the minimum acknowledgement state needed to avoid repeatedly showing the same rules/reminder; this is not a behaviour score, disciplinary record, or teacher-facing compliance report.
- Keep a persistent **View Classroom Rules** access point on the student dashboard so the student can revisit them at any time.
- The reminder is delivered on the student's next Student Portal entry, not as an immediate real-time push while the portal is already open.

### Minimal state required
- Each class rules record needs a monotonically increasing `rules_revision` and `reminder_revision`.
- Each student/class pair needs only the last acknowledged rules revision and reminder revision, plus acknowledgement timestamp.
- Editing rule wording increments `rules_revision`; it does not automatically force another landing prompt. The teacher can choose **Remind Students** when they want students to revisit the changed rules.
- Remind Students increments the class `reminder_revision`. On next portal entry, students whose acknowledged reminder revision is behind see the landing prompt.
- The student read and acknowledgement RPCs derive the student ID from the verified portal session token; clients cannot submit a student ID or class ID.
- Teacher reminder/edit RPCs verify ownership of the active class through `auth.uid()`.
- No reminder notifications, email/SMS, acknowledgement leaderboard, points penalties, behaviour scoring or disciplinary automation are included.

## Data and security

- Rules are class-specific; a teacher can read/update only their own active class.
- Student read and acknowledgement RPCs derive the student identity from the current verified student portal session token; they accept no student ID or class ID from the browser.
- A student can retrieve only the rules for their own active class.
- The classroom_rules.class_id references classes.id ON DELETE CASCADE, so rules and their per-student acknowledgement state are removed when the class is permanently deleted.
- Both rules and acknowledgement tables have RLS enabled, no browser policies and no direct anon/authenticated/service_role table privileges. Operations use narrow SECURITY DEFINER RPCs.
- The acknowledgement table stores only student/class keys, last acknowledged rules/reminder revisions and timestamp, with a class-leading index to support cascade deletion. No browser role can read it directly; the student RPC derives identity from the verified portal session.
- Teacher reminder RPC returns only the reminder revision and active class student count, not individual acknowledgement details.
- Existing classes are seeded once without overwriting any existing rules. New classes receive the approved default rules through an additive class-insert trigger.
- Class reminder state is shared by the teacher's class; each student's acknowledgement is private.

## TEST sequence

1. Confirm the project is temmy-smart-classroom-test / askhdgmjqezvwavfhqzj.
2. Run supabase/preflight_classroom_rules.sql and review dependencies and name collisions.
3. Apply only supabase/review-drafts/20261220000500_classroom_rules.sql in TEST.
4. Run supabase/postflight_classroom_rules.sql. Confirm both tables are postgres-owned with RLS enabled, no direct browser access, class rules have eight items and positive revisions, acknowledgement rows contain only revision state, trigger and all five portal RPCs have expected owners/search paths/ACLs.
5. Verify the full-page teacher rules landing appears after each successful teacher login. Skip for now enters the normal workspace and does not create a reminder. Refreshing the page after Skip must not reopen it in the same tab; signing out and signing in again must show it again.
6. Verify Remind Students selects a class, increments only that class's reminder revision, confirms delivery on each student's next Student Portal entry, and prevents accidental duplicate reminders during one in-flight request.
7. Open Teacher Portal → Classroom Rules. Verify the active class selector, eight defaults and Edit Rules modal.
8. Edit a title/description for QA class A, save, refresh and verify persistence; confirm the revision increments but no student prompt is forced until the teacher reminds.
9. Open another class and verify the first class's changes and reminder revision do not appear there.
10. First Student Portal login for a student in class A must show the full-page rules before the dashboard; I Understand — Continue records the displayed rules/reminder revisions for that student and class.
11. Subsequent login without a new reminder must go directly to the dashboard. A teacher reminder sent while the student is signed in must not interrupt the current session; it must show on the next login. A reminder for class A must not affect class B.
12. Attempt invalid changes (missing rule, reordered ID, blank/oversized title or description); server must reject them without changing saved rules.
13. Verify logged-out teacher cannot edit. Verify a student session cannot retrieve another class's rules by changing client input; no such input is accepted by the student RPC.
14. Verify View Classroom Rules remains available on the student dashboard even after acknowledgement. Confirm the student can view the current wording without acknowledging again.
15. Confirm edits increment rules_revision but do not force a prompt until the teacher sends a reminder; a reminder increments reminder_revision.
16. Confirm the existing avatar, leadership, points, activities, messages and marketplace areas continue working.

## Not yet done

The migration remains a review candidate until the read-only preflight has been checked and the user explicitly approves TEST execution. Frontend browser tests begin after database RPCs are installed. Production remains untouched.
