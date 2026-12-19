-- Temmy Smart Classroom: student leadership roles and appointment history.
-- Target: temmy-smart-classroom-test only.
-- REVIEW DRAFT: apply only after the academic-period/period-points migration is reviewed.
-- Existing global points and class Champion logic are not modified.

begin;

create table public.class_period_leadership_roles (
  academic_period_id uuid not null
    references public.class_academic_periods(id) on delete cascade,
  role_key text not null,
  title text not null,
  updated_by uuid not null references public.teacher_profiles(id),
  updated_at timestamptz not null default now(),
  primary key (academic_period_id, role_key),
  constraint class_period_leadership_role_key_check
    check (role_key in (
      'captain',
      'disciplinary_prefect',
      'sanitary_prefect_1',
      'sanitary_prefect_2'
    )),
  constraint class_period_leadership_role_title_check
    check (length(btrim(title)) between 1 and 60)
);

create table public.student_leadership_appointments (
  id uuid primary key default gen_random_uuid(),
  academic_period_id uuid not null,
  class_id uuid not null,
  student_id uuid not null references public.students(id) on delete cascade,
  role_key text not null,
  role_title_snapshot text not null,
  appointed_by uuid not null references public.teacher_profiles(id),
  appointed_at timestamptz not null default now(),
  appointment_reason text not null,
  ended_by uuid references public.teacher_profiles(id),
  ended_at timestamptz,
  end_reason text,
  constraint student_leadership_appointments_period_class_fk
    foreign key (academic_period_id, class_id)
    references public.class_academic_periods(id, class_id)
    on delete cascade,
  constraint student_leadership_appointments_role_fk
    foreign key (academic_period_id, role_key)
    references public.class_period_leadership_roles(academic_period_id, role_key)
    on delete cascade,
  constraint student_leadership_appointments_title_check
    check (length(btrim(role_title_snapshot)) between 1 and 60),
  constraint student_leadership_appointments_reason_check
    check (length(btrim(appointment_reason)) between 1 and 1000),
  constraint student_leadership_appointments_end_check
    check (
      (ended_at is null and ended_by is null and end_reason is null)
      or
      (ended_at is not null and ended_by is not null
       and end_reason is not null and length(btrim(end_reason)) between 1 and 1000)
    )
);

create unique index student_leadership_one_active_holder_per_role
  on public.student_leadership_appointments (academic_period_id, role_key)
  where ended_at is null;

create unique index student_leadership_one_active_role_per_student
  on public.student_leadership_appointments (academic_period_id, student_id)
  where ended_at is null;

create index student_leadership_appointments_history_idx
  on public.student_leadership_appointments
    (academic_period_id, appointed_at desc, id desc);

alter table public.class_period_leadership_roles enable row level security;
alter table public.student_leadership_appointments enable row level security;

revoke all on table public.class_period_leadership_roles
  from public, anon, authenticated;
revoke all on table public.student_leadership_appointments
  from public, anon, authenticated;

-- Seed the four stable roles for existing periods and every future period.
create or replace function public.seed_class_period_leadership_roles()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.class_period_leadership_roles (
    academic_period_id, role_key, title, updated_by
  )
  values
    (new.id, 'captain', 'Captain', new.created_by),
    (new.id, 'disciplinary_prefect', 'Disciplinary Prefect', new.created_by),
    (new.id, 'sanitary_prefect_1', 'Sanitary Prefect 1', new.created_by),
    (new.id, 'sanitary_prefect_2', 'Sanitary Prefect 2', new.created_by)
  on conflict (academic_period_id, role_key) do nothing;

  return new;
end;
$function$;

revoke all on function public.seed_class_period_leadership_roles()
  from public, anon, authenticated;

create trigger class_academic_periods_seed_leadership_roles
after insert on public.class_academic_periods
for each row
execute function public.seed_class_period_leadership_roles();

insert into public.class_period_leadership_roles (
  academic_period_id, role_key, title, updated_by
)
select
  p.id,
  role.role_key,
  role.title,
  p.created_by
from public.class_academic_periods as p
cross join (
  values
    ('captain'::text, 'Captain'::text),
    ('disciplinary_prefect'::text, 'Disciplinary Prefect'::text),
    ('sanitary_prefect_1'::text, 'Sanitary Prefect 1'::text),
    ('sanitary_prefect_2'::text, 'Sanitary Prefect 2'::text)
) as role(role_key, title)
on conflict (academic_period_id, role_key) do nothing;

create or replace function public.teacher_set_period_leadership_role_title(
  p_period_id uuid,
  p_role_key text,
  p_title text,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
  v_old_title text;
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  if p_period_id is null
     or p_role_key is null
     or nullif(btrim(p_title), '') is null
     or length(btrim(p_title)) > 60
     or nullif(btrim(p_reason), '') is null then
    raise exception 'Period, role, title and reason are required.';
  end if;

  select p.class_id
    into v_class_id
  from public.class_academic_periods as p
  join public.classes as c on c.id = p.class_id
  where p.id = p_period_id
    and c.teacher_id = v_teacher_id
    and c.active is true;

  if not found then
    raise exception 'The academic period was not found in this teacher''s active classes.';
  end if;

  perform 1
  from public.classes as c
  where c.id = v_class_id
    and c.teacher_id = v_teacher_id
    and c.active is true
  for update;

  if not found then
    raise exception 'The selected class is no longer active or owned by this teacher.';
  end if;

  perform 1
  from public.class_academic_periods as p
  where p.id = p_period_id
    and p.class_id = v_class_id
  for update;

  if not found then
    raise exception 'The academic period is no longer available.';
  end if;

  select r.title
    into v_old_title
  from public.class_period_leadership_roles as r
  where r.academic_period_id = p_period_id
    and r.role_key = p_role_key
  for update;

  if not found then
    raise exception 'The selected leadership role is invalid for this period.';
  end if;

  if v_old_title = btrim(p_title) then
    return;
  end if;

  update public.class_period_leadership_roles
  set title = btrim(p_title),
      updated_by = v_teacher_id,
      updated_at = now()
  where academic_period_id = p_period_id
    and role_key = p_role_key;

  insert into public.class_period_audit_events (
    academic_period_id, class_id, actor_teacher_id,
    event_type, reason, before_data, after_data
  )
  values (
    p_period_id, v_class_id, v_teacher_id,
    'leadership_role_title_updated', btrim(p_reason),
    jsonb_build_object('role_key', p_role_key, 'title', v_old_title),
    jsonb_build_object('role_key', p_role_key, 'title', btrim(p_title))
  );
end;
$function$;

revoke all on function public.teacher_set_period_leadership_role_title(
  uuid, text, text, text
) from public, anon;
grant execute on function public.teacher_set_period_leadership_role_title(
  uuid, text, text, text
) to authenticated;

create or replace function public.teacher_appoint_period_leader(
  p_period_id uuid,
  p_student_id uuid,
  p_role_key text,
  p_reason text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
  v_period_active boolean;
  v_role_title text;
  v_existing public.student_leadership_appointments%rowtype;
  v_student_active_appointment uuid;
  v_new_appointment_id uuid;
  v_now timestamptz := clock_timestamp();
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  if p_period_id is null
     or p_student_id is null
     or nullif(btrim(p_role_key), '') is null
     or nullif(btrim(p_reason), '') is null then
    raise exception 'Period, student, role and appointment reason are required.';
  end if;

  select p.class_id, p.is_active
    into v_class_id, v_period_active
  from public.class_academic_periods as p
  join public.classes as c on c.id = p.class_id
  where p.id = p_period_id
    and c.teacher_id = v_teacher_id
    and c.active is true;

  if not found then
    raise exception 'The academic period was not found in this teacher''s active classes.';
  end if;

  -- Lock in the same parent-class -> period -> student order as period edits.
  perform 1
  from public.classes as c
  where c.id = v_class_id
    and c.teacher_id = v_teacher_id
    and c.active is true
  for update;

  if not found then
    raise exception 'The selected class is no longer active or owned by this teacher.';
  end if;

  select p.is_active
    into v_period_active
  from public.class_academic_periods as p
  where p.id = p_period_id
    and p.class_id = v_class_id
  for update;

  if not found then
    raise exception 'The academic period is no longer available.';
  end if;

  if v_period_active is not true then
    raise exception 'Leadership appointments can only be changed in an active academic period.';
  end if;

  perform 1
  from public.students as s
  where s.id = p_student_id
    and s.class_id = v_class_id
    and s.active is true
  for update;

  if not found then
    raise exception 'The selected student is not active in this class.';
  end if;

  select r.title
    into v_role_title
  from public.class_period_leadership_roles as r
  where r.academic_period_id = p_period_id
    and r.role_key = p_role_key
  for update;

  if not found then
    raise exception 'The selected leadership role is invalid for this period.';
  end if;

  select a.id
    into v_student_active_appointment
  from public.student_leadership_appointments as a
  where a.academic_period_id = p_period_id
    and a.student_id = p_student_id
    and a.ended_at is null
  for update;

  if found then
    raise exception 'This student already holds a leadership position in this academic period.';
  end if;

  select a.*
    into v_existing
  from public.student_leadership_appointments as a
  where a.academic_period_id = p_period_id
    and a.role_key = p_role_key
    and a.ended_at is null
  for update;

  if found then
    update public.student_leadership_appointments
    set ended_by = v_teacher_id,
        ended_at = v_now,
        end_reason = btrim(p_reason)
    where id = v_existing.id;

    insert into public.class_period_audit_events (
      academic_period_id, class_id, actor_teacher_id, student_id,
      related_record_id, event_type, reason, before_data, after_data
    )
    values (
      p_period_id, v_class_id, v_teacher_id, v_existing.student_id,
      v_existing.id, 'leadership_appointment_replaced', btrim(p_reason),
      jsonb_build_object(
        'student_id', v_existing.student_id,
        'role_key', v_existing.role_key,
        'role_title', v_existing.role_title_snapshot,
        'appointed_at', v_existing.appointed_at
      ),
      jsonb_build_object(
        'ended_at', v_now,
        'ended_by', v_teacher_id,
        'end_reason', btrim(p_reason)
      )
    );
  end if;

  insert into public.student_leadership_appointments (
    academic_period_id, class_id, student_id, role_key,
    role_title_snapshot, appointed_by, appointed_at, appointment_reason
  )
  values (
    p_period_id, v_class_id, p_student_id, p_role_key,
    v_role_title, v_teacher_id, v_now, btrim(p_reason)
  )
  returning id into v_new_appointment_id;

  insert into public.class_period_audit_events (
    academic_period_id, class_id, actor_teacher_id, student_id,
    related_record_id, event_type, reason, after_data
  )
  values (
    p_period_id, v_class_id, v_teacher_id, p_student_id,
    v_new_appointment_id, 'leadership_appointment_created', btrim(p_reason),
    jsonb_build_object(
      'student_id', p_student_id,
      'role_key', p_role_key,
      'role_title', v_role_title,
      'appointed_at', v_now
    )
  );

  return v_new_appointment_id;
end;
$function$;

revoke all on function public.teacher_appoint_period_leader(
  uuid, uuid, text, text
) from public, anon;
grant execute on function public.teacher_appoint_period_leader(
  uuid, uuid, text, text
) to authenticated;

create or replace function public.teacher_end_period_leadership_appointment(
  p_appointment_id uuid,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
  v_period_id uuid;
  v_appointment public.student_leadership_appointments%rowtype;
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  if p_appointment_id is null
     or nullif(btrim(p_reason), '') is null then
    raise exception 'Appointment and ending reason are required.';
  end if;

  select a.academic_period_id, p.class_id
    into v_period_id, v_class_id
  from public.student_leadership_appointments as a
  join public.class_academic_periods as p
    on p.id = a.academic_period_id
  join public.classes as c
    on c.id = p.class_id
  where a.id = p_appointment_id
    and a.ended_at is null
    and c.teacher_id = v_teacher_id
    and c.active is true;

  if not found then
    raise exception 'The active appointment was not found in this teacher''s active classes.';
  end if;

  -- Match the class -> period -> appointment lock order used by appointment changes.
  perform 1
  from public.classes as c
  where c.id = v_class_id
    and c.teacher_id = v_teacher_id
    and c.active is true
  for update;

  if not found then
    raise exception 'The selected class is no longer active or owned by this teacher.';
  end if;

  perform 1
  from public.class_academic_periods as p
  where p.id = v_period_id
    and p.class_id = v_class_id
  for update;

  if not found then
    raise exception 'The academic period is no longer available.';
  end if;

  select a.*
    into v_appointment
  from public.student_leadership_appointments as a
  where a.id = p_appointment_id
    and a.academic_period_id = v_period_id
    and a.ended_at is null
  for update;

  if not found then
    raise exception 'The leadership appointment has already ended or changed.';
  end if;

  update public.student_leadership_appointments
  set ended_by = v_teacher_id,
      ended_at = clock_timestamp(),
      end_reason = btrim(p_reason)
  where id = p_appointment_id;

  insert into public.class_period_audit_events (
    academic_period_id, class_id, actor_teacher_id, student_id,
    related_record_id, event_type, reason, before_data, after_data
  )
  values (
    v_appointment.academic_period_id,
    v_appointment.class_id,
    v_teacher_id,
    v_appointment.student_id,
    v_appointment.id,
    'leadership_appointment_ended',
    btrim(p_reason),
    jsonb_build_object(
      'student_id', v_appointment.student_id,
      'role_key', v_appointment.role_key,
      'role_title', v_appointment.role_title_snapshot,
      'appointed_at', v_appointment.appointed_at
    ),
    jsonb_build_object(
      'ended_at', now(),
      'ended_by', v_teacher_id,
      'end_reason', btrim(p_reason)
    )
  );
end;
$function$;

revoke all on function public.teacher_end_period_leadership_appointment(
  uuid, text
) from public, anon;
grant execute on function public.teacher_end_period_leadership_appointment(
  uuid, text
) to authenticated;

create or replace function public.teacher_get_period_leadership_summary(
  p_period_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_teacher_id uuid := auth.uid();
  v_class_id uuid;
  v_period jsonb;
  v_roles jsonb;
  v_students jsonb;
  v_appointments jsonb;
  v_audit jsonb;
begin
  if v_teacher_id is null then
    raise exception 'Teacher authentication is required.';
  end if;

  select p.class_id,
         jsonb_build_object(
           'id', p.id,
           'class_id', p.class_id,
           'name', p.name,
           'start_date', p.start_date,
           'end_date', p.end_date,
           'is_active', p.is_active
         )
    into v_class_id, v_period
  from public.class_academic_periods as p
  join public.classes as c on c.id = p.class_id
  where p.id = p_period_id
    and c.teacher_id = v_teacher_id
    and c.active is true;

  if not found then
    raise exception 'The academic period was not found in this teacher''s active classes.';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'role_key', r.role_key,
        'title', r.title,
        'current_holder',
          case when holder.appointment_id is null then null
          else jsonb_build_object(
            'appointment_id', holder.appointment_id,
            'student_id', holder.student_id,
            'first_name', holder.first_name,
            'last_name', holder.last_name,
            'aggregate_points', holder.aggregate_points,
            'appointed_at', holder.appointed_at
          ) end
      )
      order by r.role_key
    ),
    '[]'::jsonb
  )
    into v_roles
  from public.class_period_leadership_roles as r
  left join lateral (
    select
      a.id as appointment_id,
      a.student_id,
      s.first_name,
      s.last_name,
      coalesce(points.aggregate_points, 0)::bigint as aggregate_points,
      a.appointed_at
    from public.student_leadership_appointments as a
    join public.students as s on s.id = a.student_id
    left join public.class_period_student_aggregate_points as points
      on points.academic_period_id = a.academic_period_id
     and points.student_id = a.student_id
    where a.academic_period_id = p_period_id
      and a.role_key = r.role_key
      and a.ended_at is null
    limit 1
  ) as holder on true
  where r.academic_period_id = p_period_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'period_rank', ranked.period_rank,
        'student_id', ranked.student_id,
        'first_name', ranked.first_name,
        'last_name', ranked.last_name,
        'is_active', ranked.is_active,
        'is_current_class_member', ranked.is_current_class_member,
        'aggregate_points', ranked.aggregate_points,
        'first_period_award_at', ranked.first_period_award_at,
        'current_role_key', active_leadership_role.role_key,
        'current_role_title', active_leadership_role.role_title
      )
      order by ranked.period_rank
    ),
    '[]'::jsonb
  )
    into v_students
  from public.teacher_get_class_period_student_scores(p_period_id) as ranked
  left join lateral (
    select a.role_key, a.role_title_snapshot as role_title
    from public.student_leadership_appointments as a
    where a.academic_period_id = p_period_id
      and a.student_id = ranked.student_id
      and a.ended_at is null
    limit 1
  ) as active_leadership_role on true;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'appointment_id', a.id,
        'student_id', a.student_id,
        'first_name', s.first_name,
        'last_name', s.last_name,
        'role_key', a.role_key,
        'role_title', a.role_title_snapshot,
        'appointed_by', a.appointed_by,
        'appointed_at', a.appointed_at,
        'appointment_reason', a.appointment_reason,
        'ended_by', a.ended_by,
        'ended_at', a.ended_at,
        'end_reason', a.end_reason
      )
      order by a.appointed_at desc, a.id desc
    ),
    '[]'::jsonb
  )
    into v_appointments
  from public.student_leadership_appointments as a
  join public.students as s on s.id = a.student_id
  where a.academic_period_id = p_period_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', a.id,
        'event_type', a.event_type,
        'student_id', a.student_id,
        'related_record_id', a.related_record_id,
        'reason', a.reason,
        'before_data', a.before_data,
        'after_data', a.after_data,
        'actor_teacher_id', a.actor_teacher_id,
        'created_at', a.created_at
      )
      order by a.created_at desc, a.id desc
    ),
    '[]'::jsonb
  )
    into v_audit
  from (
    select *
    from public.class_period_audit_events
    where academic_period_id = p_period_id
    order by created_at desc, id desc
    limit 100
  ) as a;

  return jsonb_build_object(
    'period', v_period,
    'roles', coalesce(v_roles, '[]'::jsonb),
    'students', coalesce(v_students, '[]'::jsonb),
    'appointments', coalesce(v_appointments, '[]'::jsonb),
    'audit_events', coalesce(v_audit, '[]'::jsonb)
  );
end;
$function$;

revoke all on function public.teacher_get_period_leadership_summary(uuid)
  from public, anon;
grant execute on function public.teacher_get_period_leadership_summary(uuid)
  to authenticated;

comment on table public.student_leadership_appointments is
  'Append-preserving leadership appointment history. Current holders have ended_at IS NULL.';
comment on table public.class_period_leadership_roles is
  'Teacher-editable display titles for the four stable leadership role keys in each class academic period.';

commit;
