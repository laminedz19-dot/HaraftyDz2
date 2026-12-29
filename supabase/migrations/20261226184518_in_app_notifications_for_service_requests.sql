-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Notifications are written only by trusted database triggers. Mobile clients
-- can read their own notifications and change only the read timestamp.
revoke all on table public.notifications from anon, authenticated;
grant select on table public.notifications to authenticated;
grant update (read_at) on table public.notifications to authenticated;

create or replace function public.notify_artisan_on_new_service_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.artisan_id is not null then
    insert into public.notifications (user_id, title, body, kind, data)
    values (
      new.artisan_id,
      'طلب خدمة جديد',
      'لديك طلب خدمة جديد: ' || left(new.description, 140),
      'new_service_request',
      jsonb_build_object(
        'request_id', new.id,
        'customer_id', new.customer_id,
        'commune_id', new.commune_id
      )
    );
  end if;
  return new;
end;
$function$;

revoke all on function public.notify_artisan_on_new_service_request() from public, anon, authenticated;
drop trigger if exists notify_artisan_on_new_service_request on public.service_requests;
create trigger notify_artisan_on_new_service_request
after insert on public.service_requests
for each row execute function public.notify_artisan_on_new_service_request();

create or replace function public.notify_customer_on_request_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if new.status is distinct from old.status then
    insert into public.notifications (user_id, title, body, kind, data)
    values (
      new.customer_id,
      'تحديث طلب الخدمة',
      'تم تحديث حالة طلبك إلى: ' || new.status,
      'request_status_changed',
      jsonb_build_object(
        'request_id', new.id,
        'artisan_id', new.artisan_id,
        'status', new.status
      )
    );
  end if;
  return new;
end;
$function$;

revoke all on function public.notify_customer_on_request_status_change() from public, anon, authenticated;
drop trigger if exists notify_customer_on_request_status_change on public.service_requests;
create trigger notify_customer_on_request_status_change
after update of status on public.service_requests
for each row execute function public.notify_customer_on_request_status_change();
;\n