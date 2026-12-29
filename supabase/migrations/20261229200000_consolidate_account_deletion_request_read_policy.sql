-- Consolidate the two SELECT policies without changing who can read a request.
-- A requester can read their own row; an administrator can read every row.
drop policy if exists "admin reads deletion requests" on public.account_deletion_requests;
drop policy if exists "user reads own deletion requests" on public.account_deletion_requests;

create policy "admin or owner reads deletion requests"
on public.account_deletion_requests
for select
to authenticated
using (
  (select auth.uid()) = user_id
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
