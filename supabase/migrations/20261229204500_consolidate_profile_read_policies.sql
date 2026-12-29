-- Preserve public visibility for entitled artisans, self-read, and admin read access.
-- The has_role helper explicitly returns false when auth.uid() is NULL.
drop policy if exists "active subscribed artisan public profile read" on public.profiles;
drop policy if exists "admin profiles read" on public.profiles;
drop policy if exists "own profile" on public.profiles;

create policy "entitled owner or admin reads profiles"
on public.profiles
for select
to public
using (
  id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
  or exists (
    select 1
    from private.active_artisan_entitlements e
    where e.artisan_id = profiles.id
  )
);
