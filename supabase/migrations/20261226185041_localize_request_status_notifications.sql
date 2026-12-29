-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

create or replace function public.notify_customer_on_request_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  localized_status text;
begin
  if new.status is distinct from old.status then
    localized_status := case new.status
      when 'pending' then 'قيد الانتظار'
      when 'accepted' then 'مقبول'
      when 'in_progress' then 'قيد التنفيذ'
      when 'completed' then 'مكتمل'
      when 'rejected' then 'مرفوض'
      when 'cancelled' then 'ملغي'
      else new.status
    end;

    insert into public.notifications (user_id, title, body, kind, data)
    values (
      new.customer_id,
      'تحديث طلب الخدمة',
      'تم تحديث حالة طلبك إلى: ' || localized_status,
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
;\n