-- Replace overlapping artisan_services policies with command-scoped policies.
-- Preserve owner access to all own rows (including inactive services), admin access,
-- and public access only to active services with a current entitlement.

drop policy if exists "service artisan write" on public.artisan_services;
drop policy if exists "admin services read" on public.artisan_services;
drop policy if exists "service public read" on public.artisan_services;
drop policy if exists "admin services update" on public.artisan_services;

create policy "owner admin or entitled public reads services"
on public.artisan_services
for select
to public
using (
  artisan_id = (select auth.uid())
  or public.has_role((select auth.uid()), 'admin'::public.app_role)
  or (
    is_active = true
    and exists (
      select 1
      from private.active_artisan_entitlements e
      where e.artisan_id = artisan_services.artisan_id
    )
  )
);

create policy "artisan inserts own services"
on public.artisan_services
for insert
to authenticated
with check (artisan_id = (select auth.uid()));

create policy "artisan or admin updates services"
on public.artisan_services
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

create policy "artisan deletes own services"
on public.artisan_services
for delete
to authenticated
using (artisan_id = (select auth.uid()));
