-- Prevent overlapping active weekly availability periods for the same artisan.
-- The transaction-scoped advisory lock closes the concurrent-insert race.
-- Existing availability rows are not modified or deleted.

create or replace function public.prevent_overlapping_artisan_availability()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.is_active then
    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended(
        new.artisan_id::text || ':' || new.weekday::text,
        0
      )
    );

    if exists (
      select 1
      from public.artisan_availability_slots existing
      where existing.artisan_id = new.artisan_id
        and existing.weekday = new.weekday
        and existing.is_active
        and existing.id is distinct from new.id
        and existing.starts_at < new.ends_at
        and existing.ends_at > new.starts_at
    ) then
      raise exception 'Availability periods cannot overlap for the same day'
        using errcode = '23P01';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_overlapping_artisan_availability
  on public.artisan_availability_slots;

create trigger prevent_overlapping_artisan_availability
before insert or update of artisan_id, weekday, starts_at, ends_at, is_active
on public.artisan_availability_slots
for each row
execute function public.prevent_overlapping_artisan_availability();
