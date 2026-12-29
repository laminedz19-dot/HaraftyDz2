-- Preserve artisan-owner and administrator update access in a single UPDATE policy.
drop policy if exists "admin requests update" on public.service_requests;
drop policy if exists "artisan requests update own" on public.service_requests;

create policy "artisan or admin updates service requests"
on public.service_requests
for update
to authenticated
using (
  artisan_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
)
with check (
  artisan_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
