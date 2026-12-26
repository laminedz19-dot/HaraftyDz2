-- Run with: supabase test db
-- These assertions guard the critical client-facing authorization boundaries.

do $$
declare
  unsecured_tables integer;
begin
  if has_function_privilege('anon', 'public.has_role(uuid, public.app_role)', 'EXECUTE') then
    raise exception 'anon must not execute public.has_role';
  end if;

  if not has_function_privilege('authenticated', 'public.has_role(uuid, public.app_role)', 'EXECUTE') then
    raise exception 'authenticated must be able to evaluate its own role';
  end if;

  if has_function_privilege('anon', 'private.has_role(uuid, public.app_role)', 'EXECUTE') then
    raise exception 'anon must not execute private.has_role';
  end if;

  if has_table_privilege('anon', 'public.user_roles', 'SELECT') then
    raise exception 'anon must not read user_roles';
  end if;

  if has_table_privilege('authenticated', 'public.user_roles', 'INSERT,UPDATE,DELETE,TRUNCATE') then
    raise exception 'mobile clients must not write user_roles';
  end if;

  if has_column_privilege('authenticated', 'public.profiles', 'is_active', 'UPDATE') then
    raise exception 'users must not change their own active status';
  end if;

  if has_column_privilege('authenticated', 'public.artisan_profiles', 'verified_at', 'UPDATE') then
    raise exception 'artisans must not self-verify';
  end if;

  if has_column_privilege('authenticated', 'public.service_requests', 'status', 'INSERT') then
    raise exception 'customers must not forge the initial request status';
  end if;

  if not has_column_privilege('authenticated', 'public.service_requests', 'status', 'UPDATE') then
    raise exception 'authenticated participants/admins need status update column access';
  end if;

  if has_table_privilege('anon', 'public.service_areas', 'INSERT,UPDATE,DELETE') then
    raise exception 'anon must not write artisan service areas';
  end if;

  if has_table_privilege('anon', 'public.notifications', 'SELECT') then
    raise exception 'anon must not read notifications';
  end if;

  if has_table_privilege('authenticated', 'public.notifications', 'INSERT,DELETE,TRUNCATE') then
    raise exception 'mobile clients must not create or delete notifications';
  end if;

  if has_column_privilege('authenticated', 'public.notifications', 'body', 'UPDATE') then
    raise exception 'mobile clients must not edit notification content';
  end if;

  if not has_column_privilege('authenticated', 'public.notifications', 'read_at', 'UPDATE') then
    raise exception 'users must be able to mark their own notifications read';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'notify_artisan_on_new_service_request'
      and not tgisinternal
  ) then
    raise exception 'new service request notification trigger is missing';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'notify_customer_on_request_status_change'
      and not tgisinternal
  ) then
    raise exception 'request status notification trigger is missing';
  end if;

  select count(*) into unsecured_tables
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public'
    and c.relkind = 'r'
    and not c.relrowsecurity;

  if unsecured_tables <> 0 then
    raise exception 'all public tables must have RLS enabled; found % unsecured tables', unsecured_tables;
  end if;

  if exists (
    select 1
    from public.user_roles ur
    join auth.users u on u.id = ur.user_id
    where ur.role = 'admin'::public.app_role
      and lower(u.email) is distinct from 'laminedz.19@gmail.com'
  ) then
    raise exception 'only laminedz.19@gmail.com may hold the admin role';
  end if;

  if exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename in ('user_roles', 'artisan_services', 'service_requests', 'profiles', 'financial_transactions', 'admin_audit_logs')
      and (coalesce(qual, '') ilike '%moderator%' or coalesce(with_check, '') ilike '%moderator%')
  ) then
    raise exception 'moderator role must not grant administrative read access';
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'user_roles_single_admin_idx'
  ) then
    raise exception 'single-admin uniqueness constraint is missing';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'enforce_designated_admin_identity'
      and not tgisinternal
  ) then
    raise exception 'designated admin identity trigger is missing';
  end if;

  if exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and (
        coalesce(qual, '') ilike '%moderator%'
        or coalesce(with_check, '') ilike '%moderator%'
      )
  ) then
    raise exception 'moderator role must not grant administrative policy access';
  end if;

  if has_table_privilege('authenticated', 'public.conversations', 'INSERT,UPDATE,DELETE') then
    raise exception 'mobile clients must not create or mutate conversations directly';
  end if;

  if has_table_privilege('authenticated', 'public.conversation_members', 'INSERT,UPDATE,DELETE') then
    raise exception 'mobile clients must not add or remove conversation members directly';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'conversation_members'
      and cmd = 'INSERT'
  ) then
    raise exception 'conversation membership must be created by trusted database triggers only';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'messages'
      and cmd = 'INSERT'
      and coalesce(with_check, '') ilike '%auth.uid%'
      and coalesce(with_check, '') ilike '%conversation_members%'
  ) then
    raise exception 'message insert must verify sender identity and conversation membership';
  end if;

  if has_table_privilege('anon', 'public.messages', 'SELECT,INSERT') then
    raise exception 'anon must not read or send messages';
  end if;

  if not has_column_privilege('authenticated', 'public.messages', 'conversation_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.messages', 'sender_id', 'INSERT')
     or not has_column_privilege('authenticated', 'public.messages', 'body', 'INSERT') then
    raise exception 'authenticated conversation members must be able to send messages';
  end if;

  if has_column_privilege('authenticated', 'public.messages', 'body', 'UPDATE') then
    raise exception 'messages must not be editable by clients';
  end if;

  if not has_column_privilege('authenticated', 'public.messages', 'read_at', 'UPDATE') then
    raise exception 'conversation members must be able to mark messages read';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'create_conversation_for_service_request'
      and not tgisinternal
  ) then
    raise exception 'service request conversation trigger is missing';
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'conversations_request_id_unique_idx'
  ) then
    raise exception 'a service request must have at most one conversation';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'notify_conversation_members_on_new_message'
      and not tgisinternal
  ) then
    raise exception 'new message notification trigger is missing';
  end if;
end
$$;


-- Verify the role helper cannot be used to probe another account's roles.
begin;
set local role authenticated;
set local request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
begin
  if public.has_role('22222222-2222-2222-2222-222222222222'::uuid, 'admin'::public.app_role) then
    raise exception 'public.has_role must not reveal another user role';
  end if;
  if private.has_role('22222222-2222-2222-2222-222222222222'::uuid, 'admin'::public.app_role) then
    raise exception 'private.has_role must not reveal another user role';
  end if;
end
$$;
rollback;
