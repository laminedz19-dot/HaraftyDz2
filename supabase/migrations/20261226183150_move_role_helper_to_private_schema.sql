-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Keep the SECURITY DEFINER lookup outside the exposed public API schema.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create or replace function private.has_role(uid uuid, wanted public.app_role)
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

revoke all on function private.has_role(uuid, public.app_role) from public, anon, authenticated;
grant execute on function private.has_role(uuid, public.app_role) to authenticated;

-- Preserve existing policy references and client compatibility through a
-- SECURITY INVOKER wrapper in public. The wrapper can only inspect auth.uid().
create or replace function public.has_role(uid uuid, wanted public.app_role)
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select private.has_role(uid, wanted);
$function$;

revoke all on function public.has_role(uuid, public.app_role) from public, anon, authenticated;
grant execute on function public.has_role(uuid, public.app_role) to authenticated;
;\n