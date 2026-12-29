-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.
revoke execute on function public.has_role(uuid, public.app_role) from public, anon, authenticated;;\n