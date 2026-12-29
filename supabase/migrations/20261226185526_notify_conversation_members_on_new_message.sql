-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

create or replace function public.notify_conversation_members_on_new_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.notifications (user_id, title, body, kind, data)
  select
    cm.user_id,
    'رسالة جديدة',
    left(new.body, 140),
    'new_message',
    jsonb_build_object(
      'conversation_id', new.conversation_id,
      'message_id', new.id,
      'sender_id', new.sender_id
    )
  from public.conversation_members cm
  where cm.conversation_id = new.conversation_id
    and cm.user_id <> new.sender_id;

  return new;
end;
$function$;

revoke all on function public.notify_conversation_members_on_new_message() from public, anon, authenticated;
drop trigger if exists notify_conversation_members_on_new_message on public.messages;
create trigger notify_conversation_members_on_new_message
after insert on public.messages
for each row execute function public.notify_conversation_members_on_new_message();
;\n