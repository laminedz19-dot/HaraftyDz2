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

  if not exists (
    select 1
      from public.payment_methods pm
     where pm.code = new.payment_method
       and pm.is_enabled = true
  ) then
    raise exception 'The selected payment method is unavailable.';
  end if;

  select *
    into selected_plan
    from public.subscription_plans
   where id = new.plan_id
     and is_active = true;

  if not found or selected_plan.price_dzd is null or selected_plan.price_dzd <= 0 then
    raise exception 'The selected subscription plan is unavailable.';
  end if;

  new.duration_months := selected_plan.duration_months;
  new.price_dzd := selected_plan.price_dzd;

  return new;
end;
$function$;