create or replace function private.set_artisan_trial_window()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if tg_op = 'INSERT' then
    new.trial_started_at := statement_timestamp();
    new.trial_ends_at := statement_timestamp() + interval '7 days';
  else
    -- Preserve the original dates during ordinary updates and INSERT ... ON CONFLICT.
    new.trial_started_at := old.trial_started_at;
    new.trial_ends_at := old.trial_ends_at;
  end if;
  return new;
end;
$function$;