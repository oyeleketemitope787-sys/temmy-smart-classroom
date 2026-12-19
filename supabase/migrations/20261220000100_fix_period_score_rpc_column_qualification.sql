-- Temmy Smart Classroom TEST hotfix: remove PL/pgSQL output-column ambiguity
-- Target: temmy-smart-classroom-test / askhdgmjqezvwavfhqzj only.
-- Apply after migration 20261219000100 if that migration was applied before
-- the qualified ORDER BY correction.
-- This replaces only the period score-listing RPC; it does not alter data,
-- point balances, triggers, tables, or the existing points-writing RPC.

begin;

create or replace function public.teacher_get_class_period_student_scores(
  p_period_id uuid
)
returns table (
  student_id uuid,
  first_name text,
  last_name text,
  is_active boolean,
  is_current_class_member boolean,
  aggregate_points bigint,
  period_rank bigint,
  first_period_award_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  select p.class_id
    into v_class_id
  from public.class_academic_periods as p
  join public.classes as c on c.id = p.class_id
  where p.id = p_period_id
    and c.teacher_id = v_teacher_id;

  if not found then
    raise exception 'The academic period was not found in this teacher''s classes.';
  end if;

  return query
  with candidates as (
    select
      s.id as student_id,
      s.first_name,
      s.last_name,
      s.active as is_active,
      (s.class_id = v_class_id) as is_current_class_member,
      coalesce(points.aggregate_points, 0)::bigint as aggregate_points,
      first_event.created_at as first_period_award_at,
      first_event.point_transaction_id as first_period_award_transaction_id
    from public.students as s
    left join public.class_period_student_aggregate_points as points
      on points.academic_period_id = p_period_id
     and points.student_id = s.id
    left join lateral (
      select e.created_at, e.point_transaction_id
      from public.class_period_point_events as e
      where e.academic_period_id = p_period_id
        and e.student_id = s.id
        and e.aggregate_delta > 0
      order by e.created_at, e.point_transaction_id
      limit 1
    ) as first_event on true
    where s.class_id = v_class_id
       or points.student_id is not null
  ),
  ranked as (
    select
      candidates.*,
      row_number() over (
        order by candidates.aggregate_points desc,
                 candidates.first_period_award_at asc nulls last,
                 candidates.first_period_award_transaction_id asc nulls last,
                 candidates.first_name asc,
                 candidates.last_name asc nulls last,
                 candidates.student_id asc
      ) as period_rank
    from candidates
  )
  select
    ranked.student_id,
    ranked.first_name,
    ranked.last_name,
    ranked.is_active,
    ranked.is_current_class_member,
    ranked.aggregate_points,
    ranked.period_rank,
    ranked.first_period_award_at
  from ranked
  order by ranked.period_rank;
end;
$function$;

revoke all on function public.teacher_get_class_period_student_scores(uuid)
  from public, anon;
grant execute on function public.teacher_get_class_period_student_scores(uuid)
  to authenticated;

commit;
