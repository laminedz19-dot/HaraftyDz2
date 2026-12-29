-- Keep request visibility unchanged while avoiding overlapping permissive SELECT policies.
-- Participants can read their own requests; admins can read all requests.
drop policy if exists "admin requests read" on public.service_requests;
drop policy if exists "request participants" on public.service_requests;

create policy "admin or participants read requests"
on public.service_requests
for select
to public
using (
  customer_id = (select auth.uid())
  or artisan_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
