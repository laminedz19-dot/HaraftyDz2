-- Marketplace upgrade foundation: structured service quotes and weekly availability.
-- Additive only: no existing rows are deleted or rewritten.
-- Review and test this migration before applying it to the production Supabase project.

create table if not exists public.service_quotes (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id) on delete cascade,
  artisan_id uuid not null references public.artisan_profiles(user_id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0),
  currency text not null default 'DZD' check (currency = 'DZD'),
  note text,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected', 'withdrawn')),
  expires_at timestamptz,
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  check (note is null or length(note) <= 1000),
  check (expires_at is null or expires_at > created_at)
);

create index if not exists service_quotes_request_created_idx
  on public.service_quotes(request_id, created_at desc);
create index if not exists service_quotes_artisan_status_idx
  on public.service_quotes(artisan_id, status, created_at desc);
create unique index if not exists service_quotes_one_accepted_per_request_idx
  on public.service_quotes(request_id) where status = 'accepted';

alter table public.service_quotes enable row level security;

drop policy if exists "service quote participants read" on public.service_quotes;
create policy "service quote participants read"
on public.service_quotes for select to authenticated
using (
  exists (
    select 1 from public.service_requests r
    where r.id = service_quotes.request_id
      and (r.customer_id = (select auth.uid()) or r.artisan_id = (select auth.uid()))
  )
);

drop policy if exists "artisan creates quote for own request" on public.service_quotes;
create policy "artisan creates quote for own request"
on public.service_quotes for insert to authenticated
with check (
  artisan_id = (select auth.uid())
  and status = 'pending'
  and exists (
    select 1 from public.service_requests r
    where r.id = service_quotes.request_id
      and r.artisan_id = (select auth.uid())
      and r.status = 'pending'
  )
);

drop policy if exists "quote participants update" on public.service_quotes;
create policy "quote participants update"
on public.service_quotes for update to authenticated
using (
  artisan_id = (select auth.uid())
  or exists (
    select 1 from public.service_requests r
    where r.id = service_quotes.request_id
      and r.customer_id = (select auth.uid())
  )
)
with check (
  artisan_id = (select auth.uid())
  or exists (
    select 1 from public.service_requests r
    where r.id = service_quotes.request_id
      and r.customer_id = (select auth.uid())
  )
);

create or replace function public.enforce_service_quote_transition()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  actor_id uuid := (select auth.uid());
  request_customer_id uuid;
  request_artisan_id uuid;
begin
  if actor_id is null then
    raise exception 'Authentication is required' using errcode = '42501';
  end if;

  select r.customer_id, r.artisan_id
    into request_customer_id, request_artisan_id
  from public.service_requests r
  where r.id = new.request_id;

  if not found then
    raise exception 'Service request not found' using errcode = '23503';
  end if;

  if tg_op = 'INSERT' then
    if new.artisan_id is distinct from actor_id
       or request_artisan_id is distinct from actor_id
       or new.status is distinct from 'pending' then
      raise exception 'Only the assigned artisan can create a pending quote'
        using errcode = '42501';
    end if;
    new.accepted_at := null;
    return new;
  end if;

  if new.id is distinct from old.id
     or new.request_id is distinct from old.request_id
     or new.artisan_id is distinct from old.artisan_id
     or new.amount is distinct from old.amount
     or new.currency is distinct from old.currency
     or new.note is distinct from old.note
     or new.expires_at is distinct from old.expires_at
     or new.created_at is distinct from old.created_at then
    raise exception 'Quote terms are immutable; create a new quote instead'
      using errcode = '42501';
  end if;

  if old.status <> 'pending' then
    raise exception 'Only pending quotes can change status'
      using errcode = '42501';
  end if;

  if actor_id = old.artisan_id
     and request_artisan_id = actor_id
     and new.status = 'withdrawn' then
    new.accepted_at := null;
    return new;
  end if;

  if actor_id = request_customer_id
     and request_customer_id is not null
     and new.status in ('accepted', 'rejected') then
    if old.expires_at is not null and old.expires_at <= now() then
      raise exception 'This quote has expired' using errcode = '23514';
    end if;
    new.accepted_at := case when new.status = 'accepted' then now() else null end;
    return new;
  end if;

  raise exception 'This quote status transition is not allowed'
    using errcode = '42501';
end;
$$;

drop trigger if exists enforce_service_quote_transition on public.service_quotes;
create trigger enforce_service_quote_transition
before insert or update on public.service_quotes
for each row execute function public.enforce_service_quote_transition();

grant select on public.service_quotes to authenticated;
grant insert, update on public.service_quotes to authenticated;

create table if not exists public.artisan_availability_slots (
  id uuid primary key default gen_random_uuid(),
  artisan_id uuid not null references public.artisan_profiles(user_id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 7),
  starts_at time not null,
  ends_at time not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check (ends_at > starts_at),
  unique (artisan_id, weekday, starts_at)
);

create index if not exists artisan_availability_lookup_idx
  on public.artisan_availability_slots(artisan_id, weekday, starts_at)
  where is_active;

alter table public.artisan_availability_slots enable row level security;

drop policy if exists "active artisan availability is public" on public.artisan_availability_slots;
create policy "active artisan availability is public"
on public.artisan_availability_slots for select to anon, authenticated
using (
  is_active
  and exists (
    select 1 from public.artisan_profiles ap
    where ap.user_id = artisan_availability_slots.artisan_id
      and ap.is_available = true
  )
);

drop policy if exists "artisan manages own availability" on public.artisan_availability_slots;
create policy "artisan manages own availability"
on public.artisan_availability_slots for all to authenticated
using (artisan_id = (select auth.uid()))
with check (artisan_id = (select auth.uid()));

grant select on public.artisan_availability_slots to anon, authenticated;
grant insert, update, delete on public.artisan_availability_slots to authenticated;
