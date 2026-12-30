-- Keep one SELECT policy for public active slots and the artisan's own slots.
-- Split write permissions by operation to avoid duplicate permissive SELECT policies.
drop policy if exists "active artisan availability is public"
  on public.artisan_availability_slots;
drop policy if exists "artisan manages own availability"
  on public.artisan_availability_slots;

create policy "availability slots readable"
on public.artisan_availability_slots
for select to anon, authenticated
using (
  (
    is_active
    and exists (
      select 1
      from public.artisan_profiles ap
      where ap.user_id = artisan_availability_slots.artisan_id
        and ap.is_available = true
    )
  )
  or artisan_id = (select auth.uid())
);

create policy "artisan inserts own availability"
on public.artisan_availability_slots
for insert to authenticated
with check (artisan_id = (select auth.uid()));

create policy "artisan updates own availability"
on public.artisan_availability_slots
for update to authenticated
using (artisan_id = (select auth.uid()))
with check (artisan_id = (select auth.uid()));

create policy "artisan deletes own availability"
on public.artisan_availability_slots
for delete to authenticated
using (artisan_id = (select auth.uid()));
