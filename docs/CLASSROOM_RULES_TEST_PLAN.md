# Classroom Rules — TEST acceptance plan

## Approved scope

- Use only the approved eight general classroom rules from the user-supplied “Our Classroom Rules” card.
- Display the same rules in the Teacher Portal and Student Portal.
- Teacher has an Edit Rules button and can edit the title and description of each rule for the selected class.
- Keep the eight rule IDs, order and emoji identifiers fixed. Teacher edits wording only.
- Keep the heading “Our Classroom Rules”, supporting line “Respect • Learn • Support • Succeed”, footer “Good Choices, Bright Futures!” and platform motto “There's no smart classroom without smart rules.”
- Do not implement separate Mathematics rules, acknowledgement tracking, points penalties, disciplinary automation, rule deletion/reordering, or a multi-step approval workflow.

## Data and security

- Rules are class-specific; a teacher can read/update only their own active class.
- Student read RPC derives the student identity from the current verified student portal session token; it accepts no student ID or class ID from the browser.
- A student can retrieve only the rules for their own active class.
- The classroom_rules.class_id references classes.id ON DELETE CASCADE, so rules are removed when the class is permanently deleted.
- The rules table has RLS enabled, no browser policies and no direct anon/authenticated/service_role table privileges. Operations use narrow SECURITY DEFINER RPCs.
- Existing classes are seeded once without overwriting any existing rules. New classes receive the approved default rules through an additive class-insert trigger.

## TEST sequence

1. Confirm the project is temmy-smart-classroom-test / askhdgmjqezvwavfhqzj.
2. Run supabase/preflight_classroom_rules.sql and review dependencies and name collisions.
3. Apply only supabase/review-drafts/20261220000500_classroom_rules.sql in TEST.
4. Run supabase/postflight_classroom_rules.sql. Confirm table owner postgres, RLS enabled, no direct table access, all class rows have eight rules, trigger and three RPCs have expected owners/search paths/ACLs.
5. Open Teacher Portal → Classroom Rules. Verify the active class selector, eight defaults and Edit Rules modal.
6. Edit a title/description for QA class A, save, refresh and verify persistence.
7. Open another class and verify the first class's changes do not appear there.
8. Open Student Portal for a student in class A and verify the same saved rules.
9. Open a student in class B and verify they receive only class B rules.
10. Attempt invalid changes (missing rule, reordered ID, blank/oversized title or description); server must reject them without changing saved rules.
11. Verify logged-out teacher cannot edit. Verify a student session cannot retrieve another class's rules by changing client input; no such input is accepted by the student RPC.
12. Confirm the existing avatar, leadership, points, activities, messages and marketplace areas continue working.

## Not yet done

The migration remains a review candidate until the read-only preflight has been checked and the user explicitly approves TEST execution. Frontend browser tests begin after database RPCs are installed. Production remains untouched.
