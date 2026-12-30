-- Confirmed appointment workflow for existing service requests.
-- Additive only. Requires the service_quotes / artisan_availability_slots
-- foundation migration (20261230010000) and the overlap guard (20261230020000).
-- All timestamps are stored as timestamptz; recurring availability is evaluated
-- in the Algeria civil timezone.

create table if not exists public.service_bookings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  artisan_id uuid not null references public.artisan_profiles(user_id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'rejected', 'cancelled', 'completed')),
  expires_at timestamptz not null default (now() + interval '24 hours'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (starts_at > created_at),
  check (expires_at > created_at)
);

create index if not exists service_bookings_customer_created_idx
  on public.service_bookings(customer_id, created_at desc);
create index if not exists service_bookings_artisan_start_idx
  on public.service_bookings(artisan_id, starts_at)
  where status in ('pending', 'confirmed');
create index if not exists service_bookings_request_created_idx
  on public.service_bookings(request_id, created_at desc);

alter table public.service_bookings enable row level security;

drop policy if exists "booking participants read" on public.service_bookings;
create policy "booking participants read"
on public.service_bookings for select to authenticated
using (
  customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
);

drop policy if exists "customer creates booking for own accepted request" on public.service_bookings;
create policy "customer creates booking for own accepted request"
on public.service_bookings for insert to authenticated
with check (
  customer_id = (select auth.uid())
  and status = 'pending'
  and exists (
    select 1
    from public.service_requests r
    where r.id = service_bookings.request_id
      and r.customer_id = (select auth.uid())
      and r.artisan_id = service_bookings.artisan_id
      and r.status in ('accepted', 'in_progress')
  )
);

drop policy if exists "booking participants update" on public.service_bookings;
create policy "booking participants update"
on public.service_bookings for update to authenticated
using (
  customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
)
with check (
  customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
);

grant select, insert, update on public.service_bookings to authenticated;

create or replace function public.enforce_service_booking_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor_id uuid := (select auth.uid());
  request_customer_id uuid;
  request_artisan_id uuid;
  local_start timestamp without time zone;
  local_end timestamp without time zone;
begin
  if actor_id is null then
    raise exception 'Authentication is required' using errcode = '42501';
  end if;

  if tg_op = 'INSERT' then
    select r.customer_id, r.artisan_id
      into request_customer_id, request_artisan_id
    from public.service_requests r
    where r.id = new.request_id
      and r.status in ('accepted', 'in_progress');

    if not found
       or request_customer_id is distinct from actor_id
       or request_artisan_id is distinct from new.artisan_id
       or new.customer_id is distinct from actor_id
       or new.status is distinct from 'pending' then
      raise exception 'Only the customer can request a booking for their accepted service'
        using errcode = '42501';
    end if;

    if new.starts_at <= now() then
      raise exception 'Booking must start in the future' using errcode = '23514';
    end if;

    new.expires_at := least(new.expires_at, now() + interval '24 hours');
  else
    if new.id is distinct from old.id
       or new.request_id is distinct from old.request_id
       or new.customer_id is distinct from old.customer_id
       or new.artisan_id is distinct from old.artisan_id
       or new.starts_at is distinct from old.starts_at
       or new.ends_at is distinct from old.ends_at
       or new.expires_at is distinct from old.expires_at
       or new.created_at is distinct from old.created_at then
      raise exception 'Booking details are immutable after submission'
        using errcode = '42501';
    end if;

    if new.status is not distinct from old.status then
      raise exception 'Only booking status can be changed'
        using errcode = '42501';
    end if;

    if old.status not in ('pending', 'confirmed') then
      raise exception 'This booking can no longer be changed'
        using errcode = '42501';
    end if;

    if new.status = 'cancelled' then
      if actor_id not in (old.customer_id, old.artisan_id) then
        raise exception 'Only booking participants can cancel'
          using errcode = '42501';
      end if;
    elsif actor_id = old.artisan_id
       and old.status = 'pending'
       and new.status in ('confirmed', 'rejected') then
      if old.expires_at <= now() then
        raise exception 'This booking request has expired'
          using errcode = '23514';
      end if;
      if new.status = 'confirmed' then
        select r.customer_id, r.artisan_id
          into request_customer_id, request_artisan_id
        from public.service_requests r
        where r.id = old.request_id
          and r.status in ('accepted', 'in_progress');
        if not found
           or request_customer_id is distinct from old.customer_id
           or request_artisan_id is distinct from old.artisan_id then
          raise exception 'The service request is no longer eligible for booking'
            using errcode = '23514';
        end if;
      end if;
    elsif actor_id = old.artisan_id
       and old.status = 'confirmed'
       and new.status = 'completed' then
      null;
    else
      raise exception 'This booking status transition is not allowed'
        using errcode = '42501';
    end if;
  end if;

  -- Serialize all active booking changes for this artisan before checking
  -- overlaps, preventing two concurrent requests from taking the same time.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.artisan_id::text, 0)
  );

  local_start := pg_catalog.timezone('Africa/Algiers', new.starts_at);
  local_end := pg_catalog.timezone('Africa/Algiers', new.ends_at);

  if local_start::date <> local_end::date then
    raise exception 'A booking must start and end on the same Algeria local day'
      using errcode = '23514';
  end if;

  if new.status in ('pending', 'confirmed') then
    if not exists (
      select 1
      from public.artisan_availability_slots a
      where a.artisan_id = new.artisan_id
        and a.is_active
        and a.weekday = extract(isodow from local_start)::smallint
        and a.starts_at <= local_start::time
        and a.ends_at >= local_end::time
    ) then
      raise exception 'The selected time is outside the artisan working hours'
        using errcode = '23514';
    end if;

    if exists (
      select 1
      from public.service_bookings b
      where b.artisan_id = new.artisan_id
        and b.id is distinct from new.id
        and (
          b.status = 'confirmed'
          or (b.status = 'pending' and b.expires_at > now())
        )
        and b.starts_at < new.ends_at
        and b.ends_at > new.starts_at
    ) then
      raise exception 'This time overlaps another active booking request'
        using errcode = '23P01';
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists enforce_service_booking_rules on public.service_bookings;
create trigger enforce_service_booking_rules
before insert or update on public.service_bookings
for each row execute function public.enforce_service_booking_rules();

-- This trigger must inspect other customers' active bookings despite participant RLS.
-- It is callable only as a table trigger, not as a client RPC.
revoke all on function public.enforce_service_booking_rules() from public, anon, authenticated;
