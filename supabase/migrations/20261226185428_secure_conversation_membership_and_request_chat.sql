-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Conversation membership is created only by a trusted trigger when a service
-- request is created. Clients cannot add themselves to arbitrary conversations.
create unique index if not exists conversations_request_id_unique_idx
  on public.conversations (request_id)
  where request_id is not null;

revoke all on table public.conversations, public.conversation_members, public.messages
  from anon, authenticated;

grant select on table public.conversations, public.conversation_members, public.messages
  to authenticated;
grant insert (conversation_id, sender_id, body, attachment_path)
  on table public.messages to authenticated;
grant update (read_at) on table public.messages to authenticated;

drop policy if exists "conversation members insert own" on public.conversation_members;

drop policy if exists "conversation member messages mark read" on public.messages;
create policy "conversation member messages mark read"
on public.messages
for update
to authenticated
using (
  sender_id <> (select auth.uid())
  and exists (
    select 1 from public.conversation_members m
    where m.conversation_id = messages.conversation_id
      and m.user_id = (select auth.uid())
  )
)
with check (
  sender_id <> (select auth.uid())
  and exists (
    select 1 from public.conversation_members m
    where m.conversation_id = messages.conversation_id
      and m.user_id = (select auth.uid())
  )
);

create or replace function public.create_conversation_for_service_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  conversation_uuid uuid;
begin
  if new.artisan_id is null then
    return new;
  end if;

  insert into public.conversations (request_id)
  values (new.id)
  on conflict (request_id) where request_id is not null do nothing
  returning id into conversation_uuid;

  if conversation_uuid is null then
    select c.id into conversation_uuid
    from public.conversations c
    where c.request_id = new.id;
  end if;

  insert into public.conversation_members (conversation_id, user_id)
  values
    (conversation_uuid, new.customer_id),
    (conversation_uuid, new.artisan_id)
  on conflict (conversation_id, user_id) do nothing;

  return new;
end;
$function$;

revoke all on function public.create_conversation_for_service_request() from public, anon, authenticated;
drop trigger if exists create_conversation_for_service_request on public.service_requests;
create trigger create_conversation_for_service_request
after insert on public.service_requests
for each row execute function public.create_conversation_for_service_request();
;\n