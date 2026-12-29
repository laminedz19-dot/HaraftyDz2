-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.
-- Ensure the designated email is the only account with administrative access.
-- Remove any legacy admin grants that predate the designated-account guard.
delete from public.user_roles ur
where ur.role = 'admin'::public.app_role
  and not exists (
    select 1
    from auth.users u
    where u.id = ur.user_id
      and lower(u.email) = 'laminedz.19@gmail.com'
  );

-- Backfill the designated account if it already has a profile.
insert into public.user_roles (user_id, role)
select p.id, 'admin'::public.app_role
from public.profiles p
join auth.users u on u.id = p.id
where lower(u.email) = 'laminedz.19@gmail.com'
on conflict (user_id, role) do nothing;

-- A moderator role must not grant access to administrative data or actions.
drop policy if exists "user roles admin read" on public.user_roles;
create policy "user roles admin read"
on public.user_roles
for select
to authenticated
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin services read" on public.artisan_services;
create policy "admin services read" on public.artisan_services
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin services update" on public.artisan_services;
create policy "admin services update" on public.artisan_services
for update
using (public.has_role((select auth.uid()), 'admin'::public.app_role))
with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin requests read" on public.service_requests;
create policy "admin requests read" on public.service_requests
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin requests update" on public.service_requests;
create policy "admin requests update" on public.service_requests
for update
using (public.has_role((select auth.uid()), 'admin'::public.app_role))
with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin profiles read" on public.profiles;
create policy "admin profiles read" on public.profiles
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin financial reports read" on public.financial_transactions;
create policy "admin financial reports read" on public.financial_transactions
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin audit only" on public.admin_audit_logs;
create policy "admin audit only" on public.admin_audit_logs
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin verification update" on public.artisan_verification_requests;
create policy "admin verification update" on public.artisan_verification_requests
for update
using (public.has_role((select auth.uid()), 'admin'::public.app_role))
with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "admin report update" on public.reports;
create policy "admin report update" on public.reports
for update
using (public.has_role((select auth.uid()), 'admin'::public.app_role))
with check (public.has_role((select auth.uid()), 'admin'::public.app_role));


-- Remove moderator access from every remaining administrative/read policy.
drop policy if exists "platform settings admin read" on public.platform_settings;
create policy "platform settings admin read" on public.platform_settings
for select
using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "artisan verification own read" on public.artisan_verification_requests;
create policy "artisan verification own read" on public.artisan_verification_requests
for select
using (
  artisan_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);

drop policy if exists "reports own or admin read" on public.reports;
create policy "reports own or admin read" on public.reports
for select
using (
  reporter_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);

drop policy if exists "request history participants read" on public.request_status_history;
create policy "request history participants read" on public.request_status_history
for select
using (
  exists (
    select 1
    from public.service_requests r
    where r.id = request_status_history.request_id
      and (r.customer_id = (select auth.uid()) or r.artisan_id = (select auth.uid()))
  )
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
);
;\n