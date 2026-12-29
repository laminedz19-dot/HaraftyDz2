-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Every new profile starts as a customer. The designated admin trigger remains
-- separate and grants the additional admin role only to the approved email.
create or replace function public.assign_default_customer_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.user_roles (user_id, role)
  values (new.id, 'customer'::public.app_role)
  on conflict (user_id, role) do nothing;
  return new;
end;
$function$;

revoke all on function public.assign_default_customer_role() from public, anon, authenticated;
drop trigger if exists assign_default_customer_role on public.profiles;
create trigger assign_default_customer_role
after insert on public.profiles
for each row execute function public.assign_default_customer_role();

-- Creating an artisan profile is the only client-side path to the artisan role.
create or replace function public.assign_artisan_role_on_profile_create()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.user_roles (user_id, role)
  values (new.user_id, 'artisan'::public.app_role)
  on conflict (user_id, role) do nothing;
  return new;
end;
$function$;

revoke all on function public.assign_artisan_role_on_profile_create() from public, anon, authenticated;
drop trigger if exists assign_artisan_role_on_profile_create on public.artisan_profiles;
create trigger assign_artisan_role_on_profile_create
after insert on public.artisan_profiles
for each row execute function public.assign_artisan_role_on_profile_create();

drop policy if exists "artisan profile own insert" on public.artisan_profiles;
create policy "artisan profile own insert"
on public.artisan_profiles
for insert
to authenticated
with check (user_id = (select auth.uid()));

-- Do not let a user mark their profile inactive or self-verify as an artisan.
revoke insert, update on table public.profiles from anon, authenticated;
grant insert (id, display_name, phone, locale) on table public.profiles to authenticated;
grant update (display_name, phone, locale) on table public.profiles to authenticated;

revoke insert, update on table public.artisan_profiles from anon, authenticated;
grant insert (user_id, category_id, bio) on table public.artisan_profiles to authenticated;
grant update (category_id, bio, is_available) on table public.artisan_profiles to authenticated;

-- Clients may create a pending request, but cannot set its status or forge a
-- proposal timestamp. Artisans/admins may update only status/proposed_at.
revoke insert, update on table public.service_requests from anon, authenticated;
grant insert (customer_id, artisan_id, commune_id, description)
  on table public.service_requests to authenticated;
grant update (status, proposed_at)
  on table public.service_requests to authenticated;

drop policy if exists "artisan requests update own" on public.service_requests;
create policy "artisan requests update own"
on public.service_requests
for update
to authenticated
using (artisan_id = (select auth.uid()))
with check (artisan_id = (select auth.uid()));
;\n