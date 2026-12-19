-- Temmy Smart Classroom: class academic periods and period Aggregate Points.
-- Target: temmy-smart-classroom-test only.
-- REVIEW DRAFT: verify project name/ref in Supabase Dashboard and SQL Editor before execution.
-- This migration is additive. It does not replace record_student_point_transactions().
--
-- Historical limitation:
-- point_transactions has no class_id. Do not backfill old transactions against a
-- student's current class because students may have transferred. This ledger records
-- new qualifying transactions with the student's class at insertion time only.

begin;

create table public.class_academic_periods (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  name text not null,
  start_date date not null,
  end_date date not null,
  is_active boolean not null default true,
  created_by uuid not null references public.teacher_profiles(id),
  updated_by uuid not null references public.teacher_profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint class_academic_periods_name_check
    check (length(btrim(name)) between 1 and 100),
  constraint class_academic_periods_dates_check
    check (end_date >= start_date),
  constraint class_academic_periods_id_class_unique
    unique (id, class_id)
);

create index class_academic_periods_class_dates_idx
  on public.class_academic_periods (class_id, start_date, end_date);

create table public.class_period_student_aggregate_points (
  academic_period_id uuid not null,
  class_id uuid not null,
  student_id uuid not null references public.students(id) on delete cascade,
  aggregate_points bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (academic_period_id, student_id),
  constraint class_period_points_period_class_fk
    foreign key (academic_period_id, class_id)
    references public.class_academic_periods(id, class_id)
    on delete cascade,
  constraint class_period_points_class_fk
    foreign key (class_id) references public.classes(id) on delete cascade
);

create index class_period_points_class_student_idx
  on public.class_period_student_aggregate_points
    (class_id, academic_period_id, aggregate_points desc);

create table public.class_period_point_events (
  point_transaction_id uuid primary key
    references public.point_transactions(id) on delete cascade,
  reverses_point_transaction_id uuid unique
    references public.point_transactions(id) on delete cascade,
  academic_period_id uuid not null,
  class_id uuid not null,
  student_id uuid not null references public.students(id) on delete cascade,
  aggregate_delta bigint not null check (aggregate_delta <> 0),
  created_at timestamptz not null,
  constraint class_period_point_events_period_class_fk
    foreign key (academic_period_id, class_id)
    references public.class_academic_periods(id, class_id)
    on delete cascade,
  constraint class_period_point_events_class_fk
    foreign key (class_id) references public.classes(id) on delete cascade
);

create index class_period_point_events_student_order_idx
  on public.class_period_point_events
    (academic_period_id, student_id, created_at, point_transaction_id);

create table public.class_period_audit_events (
  id uuid primary key default gen_random_uuid(),
  academic_period_id uuid not null,
  class_id uuid not null,
  actor_teacher_id uuid not null references public.teacher_profiles(id),
  student_id uuid references public.students(id) on delete cascade,
  related_record_id uuid,
  event_type text not null,
  reason text not null,
  before_data jsonb,
  after_data jsonb,
  created_at timestamptz not null default now(),
  constraint class_period_audit_events_period_class_fk
    foreign key (academic_period_id, class_id)
    references public.class_academic_periods(id, class_id)
    on delete cascade,
  constraint class_period_audit_events_class_fk
    foreign key (class_id) references public.classes(id) on delete cascade,
  constraint class_period_audit_events_reason_check
    check (length(btrim(reason)) between 1 and 1000)
);

create index class_period_audit_events_period_created_idx
  on public.class_period_audit_events (academic_period_id, created_at desc);

alter table public.class_academic_periods enable row level security;
alter table public.class_period_student_aggregate_points enable row level security;
alter table public.class_period_point_events enable row level security;
alter table public.class_period_audit_events enable row level security;

revoke all on table public.class_academic_periods
  from public, anon, authenticated;
revoke all on table public.class_period_student_aggregate_points
  from public, anon, authenticated;
revoke all on table public.class_period_point_events
  from public, anon, authenticated;
revoke all on table public.class_period_audit_events
  from public, anon, authenticated;

-- The teacher UI uses trusted SECURITY DEFINER RPCs for point awards, reversals,
-- punctuality and marketplace operations. Keep browser roles read-only on the
-- transaction history so a direct insert cannot bypass account/idempotency logic.
-- SELECT permissions/policies are left unchanged.
revoke insert, update, delete on table public.point_transactions
  from public, anon, authenticated;

-- Serialize active-period range checks by locking the parent class row.
create or replace function public.guard_class_academic_period_overlap()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  perform 1
  from public.classes as c
  where c.id = new.class_id
  for update;

  if not found then
    raise exception 'The selected class does not exist.';
  end if;

  if new.is_active is true and exists (
    select 1
    from public.class_academic_periods as p
    where p.class_id = new.class_id
      and p.is_active is true
      and p.id is distinct from new.id
      and p.start_date <= new.end_date
      and p.end_date >= new.start_date
  ) then
    raise exception 'This active period overlaps another active period for the class.';
  end if;

  return new;
end;
$function$;

revoke all on function public.guard_class_academic_period_overlap()
  from public, anon, authenticated;

create trigger class_academic_periods_guard_overlap
before insert or update of class_id, start_date, end_date, is_active
on public.class_academic_periods
for each row
execute function public.guard_class_academic_period_overlap();

-- The trigger observes point_transactions inserts without replacing the current
-- atomic RPC. Positive awards and activity-score deltas count; negative deductions
-- and marketplace purchases do not. Undo events reverse the original allocation
-- in the original class-period, even if the student has since transferred.
create or replace function public.apply_class_period_aggregate_point_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_class_id uuid;
  v_period_id uuid;
  v_period_count bigint;
  v_delta bigint;
  v_original public.class_period_point_events%rowtype;
  v_inserted integer := 0;
begin
  if new.action_type = 'undo' then
    if new.reverses_transaction_id is null then
      return new;
    end if;

    select e.*
      into v_original
    from public.class_period_point_events as e
    where e.point_transaction_id = new.reverses_transaction_id
      and e.student_id = new.student_id
    for update;

    if not found then
      return new;
    end if;

    v_delta := -v_original.aggregate_delta;

    insert into public.class_period_point_events (
      point_transaction_id,
      reverses_point_transaction_id,
      academic_period_id,
      class_id,
      student_id,
      aggregate_delta,
      created_at
    )
    values (
      new.id,
      new.reverses_transaction_id,
      v_original.academic_period_id,
      v_original.class_id,
      v_original.student_id,
      v_delta,
      new.created_at
    )
    on conflict do nothing;

    get diagnostics v_inserted = row_count;

    if v_inserted = 1 then
      insert into public.class_period_student_aggregate_points (
        academic_period_id, class_id, student_id, aggregate_points
      )
      values (
        v_original.academic_period_id,
        v_original.class_id,
        v_original.student_id,
        v_delta
      )
      on conflict (academic_period_id, student_id)
      do update set
        aggregate_points =
          public.class_period_student_aggregate_points.aggregate_points
          + excluded.aggregate_points,
        updated_at = now();
    end if;

    return new;
  end if;

  if new.action_type not in ('positive', 'activity_score')
     or new.points = 0 then
    return new;
  end if;

  -- Positive awards must be positive. Activity-score corrections may be signed.
  if new.action_type = 'positive' and new.points < 0 then
    return new;
  end if;

  select s.class_id
    into v_class_id
  from public.students as s
  where s.id = new.student_id
    and s.active is true;

  if not found then
    return new;
  end if;

  -- Match the parent-class-first lock order used by the points RPC and
  -- period editor. This also serializes direct inserts against period changes.
  perform 1
  from public.classes as c
  where c.id = v_class_id
  for update;

  if not found then
    return new;
  end if;

  -- Academic period dates are calendar dates. Use the transaction's UTC date
  -- explicitly so identical instants cannot be classified differently by session TZ.
  select count(*)
    into v_period_count
  from public.class_academic_periods as p
  where p.class_id = v_class_id
    and p.is_active is true
    and (new.created_at at time zone 'UTC')::date
        between p.start_date and p.end_date;

  if v_period_count = 0 then
    return new;
  end if;

  if v_period_count > 1 then
    raise exception 'More than one active academic period covers this transaction date.';
  end if;

  select p.id
    into v_period_id
  from public.class_academic_periods as p
  where p.class_id = v_class_id
    and p.is_active is true
    and (new.created_at at time zone 'UTC')::date
        between p.start_date and p.end_date;

  v_delta := new.points::bigint;

  insert into public.class_period_point_events (
    point_transaction_id,
    academic_period_id,
    class_id,
    student_id,
    aggregate_delta,
    created_at
  )
  values (
    new.id,
    v_period_id,
    v_class_id,
    new.student_id,
    v_delta,
    new.created_at
  )
  on conflict do nothing;

  get diagnostics v_inserted = row_count;

  if v_inserted = 1 then
    insert into public.class_period_student_aggregate_points (
      academic_period_id, class_id, student_id, aggregate_points
    )
    values (
      v_period_id, v_class_id, new.student_id, v_delta
    )
    on conflict (academic_period_id, student_id)
    do update set
      aggregate_points =
        public.class_period_student_aggregate_points.aggregate_points
        + excluded.aggregate_points,
      updated_at = now();
  end if;

  return new;
end;
$function$;

revoke all on function public.apply_class_period_aggregate_point_event()
  from public, anon, authenticated;

create trigger point_transactions_apply_class_period_aggregate
after insert on public.point_transactions
for each row
execute function public.apply_class_period_aggregate_point_event();

create or replace function public.teacher_list_class_academic_periods(
  p_class_id uuid
)
returns table (
  id uuid,
  class_id uuid,
  name text,
  start_date date,
  end_date date,
  is_active boolean,
  created_at timestamptz,
  updated_at timestamptz,
  active_student_count bigint
)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    p.id,
    p.class_id,
    p.name,
    p.start_date,
    p.end_date,
    p.is_active,
    p.created_at,
    p.updated_at,
    count(s.id) filter (where s.active is true)::bigint
  from public.class_academic_periods as p
  join public.classes as c on c.id = p.class_id
  left join public.students as s on s.class_id = c.id
  where auth.uid() is not null
    and c.teacher_id = auth.uid()
    and c.active is true
    and c.id = p_class_id
  group by p.id
  order by p.start_date desc, p.created_at desc;
$function$;

revoke all on function public.teacher_list_class_academic_periods(uuid)
  from public, anon;
grant execute on function public.teacher_list_class_academic_periods(uuid)
  to authenticated;

create or replace function public.teacher_save_class_academic_period(
  p_class_id uuid,
  p_period_id uuid,
  p_name text,
  p_start_date date,
  p_end_date date,
  p_is_active boolean,
  p_reason text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_period_id uuid;
  v_period public.class_academic_periods%rowtype;
  v_before jsonb;
  v_after jsonb;
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  if p_class_id is null
     or nullif(btrim(p_name), '') is null
     or length(btrim(p_name)) > 100
     or p_start_date is null
     or p_end_date is null
     or p_end_date < p_start_date
     or p_is_active is null
     or nullif(btrim(p_reason), '') is null then
    raise exception 'Class, period name, valid dates, active state and reason are required.';
  end if;

  perform 1
  from public.classes as c
  where c.id = p_class_id
    and c.teacher_id = v_teacher_id
    and c.active is true
  for update;

  if not found then
    raise exception 'The selected active class does not belong to this teacher.';
  end if;

  if p_period_id is null then
    insert into public.class_academic_periods (
      class_id, name, start_date, end_date, is_active, created_by, updated_by
    )
    values (
      p_class_id, btrim(p_name), p_start_date, p_end_date,
      p_is_active, v_teacher_id, v_teacher_id
    )
    returning id into v_period_id;

    select jsonb_build_object(
      'name', p_name,
      'start_date', p_start_date,
      'end_date', p_end_date,
      'is_active', p_is_active
    ) into v_after;

    insert into public.class_period_audit_events (
      academic_period_id, class_id, actor_teacher_id,
      event_type, reason, after_data
    )
    values (
      v_period_id, p_class_id, v_teacher_id,
      'period_created', btrim(p_reason), v_after
    );
  else
    select p.*
      into v_period
    from public.class_academic_periods as p
    join public.classes as c on c.id = p.class_id
    where p.id = p_period_id
      and p.class_id = p_class_id
      and c.teacher_id = v_teacher_id
      and c.active is true
    for update of p;

    if not found then
      raise exception 'The academic period was not found in this teacher''s class.';
    end if;

    v_before := jsonb_build_object(
      'name', v_period.name,
      'start_date', v_period.start_date,
      'end_date', v_period.end_date,
      'is_active', v_period.is_active
    );

    update public.class_academic_periods
    set name = btrim(p_name),
        start_date = p_start_date,
        end_date = p_end_date,
        is_active = p_is_active,
        updated_by = v_teacher_id,
        updated_at = now()
    where id = p_period_id
    returning id into v_period_id;

    v_after := jsonb_build_object(
      'name', btrim(p_name),
      'start_date', p_start_date,
      'end_date', p_end_date,
      'is_active', p_is_active
    );

    insert into public.class_period_audit_events (
      academic_period_id, class_id, actor_teacher_id,
      event_type, reason, before_data, after_data
    )
    values (
      v_period_id, p_class_id, v_teacher_id,
      'period_updated', btrim(p_reason), v_before, v_after
    );
  end if;

  return v_period_id;
end;
$function$;

revoke all on function public.teacher_save_class_academic_period(
  uuid, uuid, text, date, date, boolean, text
) from public, anon;
grant execute on function public.teacher_save_class_academic_period(
  uuid, uuid, text, date, date, boolean, text
) to authenticated;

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
        order by aggregate_points desc,
                 first_period_award_at asc nulls last,
                 first_period_award_transaction_id asc nulls last,
                 first_name asc,
                 last_name asc nulls last,
                 student_id asc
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

comment on table public.class_academic_periods is
  'Teacher-configured inclusive date ranges for class-scoped Aggregate Points and leadership.';
comment on table public.class_period_student_aggregate_points is
  'Separate Aggregate Points per class academic period; never used as Spendable Points.';
comment on table public.class_period_point_events is
  'Immutable allocation ledger for period Aggregate deltas, including reversals mapped to the original class-period.';
comment on function public.apply_class_period_aggregate_point_event() is
  'Atomically tracks qualifying point_transactions inserts in the active class period without replacing the existing points RPC.';

commit;
