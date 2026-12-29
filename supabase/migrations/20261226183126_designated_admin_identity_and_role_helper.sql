-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Restore safe execution of the role helper for signed-in users only.
-- A caller can only inspect their own roles, preventing arbitrary-user role probing.
create or replace function public.has_role(uid uuid, wanted public.app_role)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null
     and auth.uid() = uid
     and exists (
       select 1
       from public.user_roles ur
       where ur.user_id = uid
         and ur.role = wanted
     );
$function$;

revoke all on function public.has_role(uuid, public.app_role) from public, anon, authenticated;
grant execute on function public.has_role(uuid, public.app_role) to authenticated;

-- The admin identity is fixed to the one authorized email. The unique index
-- additionally prevents accidental creation of multiple admin accounts.
create unique index if not exists user_roles_single_admin_idx
  on public.user_roles (role)
  where role = 'admin'::public.app_role;

create or replace function public.enforce_designated_admin_identity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  account_email text;
begin
  if new.role = 'admin'::public.app_role then
    select lower(u.email)
      into account_email
      from auth.users u
     where u.id = new.user_id;

    if account_email is distinct from 'laminedz.19@gmail.com' then
      raise exception 'Only the designated supervisor account may hold the admin role'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$function$;

revoke all on function public.enforce_designated_admin_identity() from public, anon, authenticated;

drop trigger if exists enforce_designated_admin_identity on public.user_roles;
create trigger enforce_designated_admin_identity
before insert or update of user_id, role
on public.user_roles
for each row
execute function public.enforce_designated_admin_identity();

-- Automatically grant the admin role only when the designated account creates
-- its own profile after signup. The trigger function is not callable as an RPC.
create or replace function public.assign_designated_admin_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if exists (
    select 1
      from auth.users u
     where u.id = new.id
       and lower(u.email) = 'laminedz.19@gmail.com'
  ) then
    insert into public.user_roles (user_id, role)
    values (new.id, 'admin'::public.app_role)
    on conflict (user_id, role) do nothing;
  end if;

  return new;
end;
$function$;

revoke all on function public.assign_designated_admin_role() from public, anon, authenticated;

drop trigger if exists assign_designated_admin_role on public.profiles;
create trigger assign_designated_admin_role
after insert on public.profiles
for each row
execute function public.assign_designated_admin_role();

-- Prevent the designated admin account from silently changing into another
-- email identity while retaining the privileged database role.
create or replace function public.prevent_designated_admin_email_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if lower(new.email) is distinct from 'laminedz.19@gmail.com'
     and exists (
       select 1
         from public.user_roles ur
        where ur.user_id = old.id
          and ur.role = 'admin'::public.app_role
     ) then
    raise exception 'The designated supervisor email cannot be changed while it holds admin privileges'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

revoke all on function public.prevent_designated_admin_email_change() from public, anon, authenticated;

drop trigger if exists prevent_designated_admin_email_change on auth.users;
create trigger prevent_designated_admin_email_change
before update of email on auth.users
for each row
when (lower(old.email) is distinct from lower(new.email))
execute function public.prevent_designated_admin_email_change();

-- Role assignments are never writable from mobile clients. Authenticated
-- users can read only rows allowed by the existing own/admin RLS policies.
revoke all on table public.user_roles from anon, authenticated;
grant select on table public.user_roles to authenticated;

drop policy if exists "user roles own read" on public.user_roles;
create policy "user roles own read"
on public.user_roles
for select
to authenticated
using (user_id = (select auth.uid()));

drop policy if exists "user roles admin read" on public.user_roles;
create policy "user roles admin read"
on public.user_roles
for select
to authenticated
using (
  public.has_role((select auth.uid()), 'admin'::public.app_role)
  or public.has_role((select auth.uid()), 'moderator'::public.app_role)
);
;\n