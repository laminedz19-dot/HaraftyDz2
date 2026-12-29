-- Harden service-request state changes and bind reviews to completed requests.
-- This migration is intentionally committed to the development branch only.
-- Apply to Supabase only after reviewing the generated migration and testing it.

create or replace function public.enforce_service_request_insert()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- Trusted backend operations may create requests on behalf of the application.
  if auth.role() = 'service_role' then
    return new;
  end if;

  if auth.uid() is null or new.customer_id is distinct from (select auth.uid()) then
    raise exception 'A service request must belong to the signed-in customer'
      using errcode = '42501';
  end if;

  if new.status is distinct from 'pending' then
    raise exception 'New service requests must start as pending'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

create or replace function public.enforce_service_request_update()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  actor_id uuid := (select auth.uid());
  is_admin boolean := false;
begin
  if auth.role() = 'service_role' then
    return new;
  end if;

  if actor_id is null then
    raise exception 'Authentication is required'
      using errcode = '42501';
  end if;

  -- Participants cannot rewrite the request identity or its original details.
  if new.id is distinct from old.id
     or new.customer_id is distinct from old.customer_id
     or new.artisan_id is distinct from old.artisan_id
     or new.commune_id is distinct from old.commune_id
     or new.description is distinct from old.description
     or new.proposed_at is distinct from old.proposed_at
     or new.created_at is distinct from old.created_at then
    raise exception 'Service request details cannot be changed after creation'
      using errcode = '42501';
  end if;

  if new.status not in ('pending', 'accepted', 'rejected', 'completed', 'cancelled', 'in_progress') then
    raise exception 'Invalid service request status'
      using errcode = '23514';
  end if;

  is_admin := public.has_role(actor_id, 'admin'::public.app_role);

  if is_admin then
    return new;
  elsif actor_id = old.artisan_id then
    if (old.status = 'pending' and new.status in ('accepted', 'rejected'))
       or (old.status = 'accepted' and new.status = 'completed') then
      return new;
    end if;
  elsif actor_id = old.customer_id then
    if old.status = 'pending' and new.status = 'cancelled' then
      return new;
    end if;
  end if;

  raise exception 'This status transition is not allowed for this participant'
    using errcode = '42501';
end;
$$;

create or replace function public.validate_review_for_completed_request()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  request_row record;
begin
  if auth.role() = 'service_role' then
    return new;
  end if;

  if auth.uid() is null
     or new.customer_id is distinct from (select auth.uid())
     or new.request_id is null
     or new.artisan_id is null then
    raise exception 'A review must identify the signed-in customer and a service request'
      using errcode = '42501';
  end if;

  select sr.customer_id, sr.artisan_id, sr.status
    into request_row
  from public.service_requests sr
  where sr.id = new.request_id;

  if not found
     or request_row.customer_id is distinct from new.customer_id
     or request_row.artisan_id is distinct from new.artisan_id
     or request_row.status is distinct from 'completed' then
    raise exception 'Only the customer of a completed request may review its artisan'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists enforce_service_request_insert on public.service_requests;
create trigger enforce_service_request_insert
before insert on public.service_requests
for each row execute function public.enforce_service_request_insert();

drop trigger if exists enforce_service_request_update on public.service_requests;
create trigger enforce_service_request_update
before update on public.service_requests
for each row execute function public.enforce_service_request_update();

drop trigger if exists validate_review_for_completed_request on public.reviews;
create trigger validate_review_for_completed_request
before insert on public.reviews
for each row execute function public.validate_review_for_completed_request();

-- Consolidate participant UPDATE policies. The trigger above enforces each role's
-- permitted state transitions and prevents edits to immutable request details.
drop policy if exists "admin requests update" on public.service_requests;
drop policy if exists "artisan requests update own" on public.service_requests;
drop policy if exists "customer cancel own pending request" on public.service_requests;

create policy "service request participants update"
on public.service_requests
for update
to authenticated
using (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  or customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
)
with check (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  or customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
);

-- proposed_at is immutable after request creation; keep only status updates granted.
revoke update (proposed_at) on table public.service_requests from authenticated;

-- Public reviews intentionally expose ratings and comments, not customer identifiers.
-- The app's relationship queries need request_id and artisan_id for embedding.
revoke all privileges on table public.reviews from anon, authenticated;
revoke
  select (id, request_id, customer_id, artisan_id, rating, body, created_at),
  insert (id, request_id, customer_id, artisan_id, rating, body, created_at),
  update (id, request_id, customer_id, artisan_id, rating, body, created_at),
  references (id, request_id, customer_id, artisan_id, rating, body, created_at)
on table public.reviews from anon, authenticated;

grant select (id, request_id, artisan_id, rating, body, created_at)
on table public.reviews to anon, authenticated;
grant insert (request_id, customer_id, artisan_id, rating, body)
on table public.reviews to authenticated;

-- Favorites are private per customer. Anonymous access is unnecessary.
drop policy if exists "customer favorites own" on public.favorites;
create policy "customer favorites own"
on public.favorites
for all
to authenticated
using (customer_id = (select auth.uid()))
with check (customer_id = (select auth.uid()));

revoke all privileges on table public.favorites from anon, authenticated;
grant select, insert, delete on table public.favorites to authenticated;

-- Keep the database status vocabulary aligned with the app and notification code.
do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conrelid = 'public.service_requests'::regclass
      and conname = 'service_requests_status_check'
  ) then
    alter table public.service_requests
      add constraint service_requests_status_check
      check (status in ('pending', 'accepted', 'rejected', 'completed', 'cancelled', 'in_progress'))
      not valid;
  end if;
end;
$$;

alter table public.service_requests
  validate constraint service_requests_status_check;
