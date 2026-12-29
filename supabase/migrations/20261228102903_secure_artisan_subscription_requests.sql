-- Enforce one pending subscription request per artisan and validate submitted payment data.
create unique index if not exists artisan_subscriptions_one_pending_per_artisan
  on public.artisan_subscriptions (artisan_id)
  where status = 'pending_review';

create or replace function private.validate_artisan_subscription_request()
returns trigger
language plpgsql
set search_path = ''
as $function$
declare
  selected_plan public.subscription_plans%rowtype;
begin
  if new.artisan_id is distinct from (select auth.uid()) then
    raise exception 'Subscription requests can only be submitted for the signed-in artisan.';
  end if;

  new.transaction_number := btrim(coalesce(new.transaction_number, ''));
  new.receipt_path := btrim(coalesce(new.receipt_path, ''));

  if new.transaction_number = '' then
    raise exception 'A payment transaction number is required.';
  end if;

  if split_part(new.receipt_path, '/', 1) <> (select auth.uid())::text then
    raise exception 'The receipt must belong to the signed-in artisan.';
  end if;

  select *
    into selected_plan
    from public.subscription_plans
   where id = new.plan_id
     and is_active = true;

  if not found or selected_plan.price_dzd is null or selected_plan.price_dzd <= 0 then
    raise exception 'The selected subscription plan is unavailable.';
  end if;

  -- Always use the canonical price and duration stored by the administrator.
  new.duration_months := selected_plan.duration_months;
  new.price_dzd := selected_plan.price_dzd;

  return new;
end;
$function$;

drop trigger if exists validate_artisan_subscription_request on public.artisan_subscriptions;
create trigger validate_artisan_subscription_request
before insert on public.artisan_subscriptions
for each row execute function private.validate_artisan_subscription_request();