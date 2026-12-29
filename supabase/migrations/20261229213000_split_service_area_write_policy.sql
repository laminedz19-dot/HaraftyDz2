-- Separate artisan write privileges from the broad ALL policy.
-- Public SELECT remains unchanged through "service areas public read".
drop policy if exists "service areas artisan write" on public.service_areas;

create policy "service areas artisan insert own"
on public.service_areas
for insert
to authenticated
with check (artisan_id = (select auth.uid()));

create policy "service areas artisan update own"
on public.service_areas
for update
to authenticated
using (artisan_id = (select auth.uid()))
with check (artisan_id = (select auth.uid()));

create policy "service areas artisan delete own"
on public.service_areas
for delete
to authenticated
using (artisan_id = (select auth.uid()));
