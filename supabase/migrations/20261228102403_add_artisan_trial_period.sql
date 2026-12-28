-- Grant each artisan a one-time seven-day trial when their professional profile is first created.
-- Trial dates are platform-managed and immutable through normal client updates.
alter table public.artisan_profiles
  add column if not exists trial_started_at timestamptz,
  add column if not exists trial_ends_at timestamptz;

create or replace function private.set_artisan_trial_window()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if tg_op = 'INSERT' then
    new.trial_started_at := statement_timestamp();
    new.trial_ends_at := statement_timestamp() + interval '7 days';
  elsif new.trial_started_at is distinct from old.trial_started_at
     or new.trial_ends_at is distinct from old.trial_ends_at then
    raise exception 'Trial dates are managed by the platform and cannot be changed.';
  end if;
  return new;
end;
$function$;

drop trigger if exists set_artisan_trial_window on public.artisan_profiles;
create trigger set_artisan_trial_window
before insert or update on public.artisan_profiles
for each row execute function private.set_artisan_trial_window();

create or replace view private.active_artisan_entitlements as
select distinct ap.user_id as artisan_id
from public.artisan_profiles ap
where ap.is_available = true
  and (
    exists (
      select 1
      from public.artisan_subscriptions s
      where s.artisan_id = ap.user_id
        and s.status = 'approved'
        and s.starts_at <= now()
        and s.ends_at > now()
    )
    or (
      ap.trial_started_at is not null
      and ap.trial_ends_at is not null
      and ap.trial_started_at <= now()
      and ap.trial_ends_at > now()
    )
  );