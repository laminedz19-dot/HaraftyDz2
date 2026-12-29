-- Preserve self-read and administrator read access with one SELECT policy.
drop policy if exists "user roles admin read" on public.user_roles;
drop policy if exists "user roles own read" on public.user_roles;

create policy "owner or admin reads user roles"
on public.user_roles
for select
to authenticated
using (
  user_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
