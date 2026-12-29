-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.

-- Service-area records are public read-only and writable only by the owning artisan.
revoke all on table public.service_areas from anon, authenticated;
grant select on table public.service_areas to anon, authenticated;
grant insert, delete on table public.service_areas to authenticated;
;\n