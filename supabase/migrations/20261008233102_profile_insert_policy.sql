-- Restored verbatim from the matching applied Supabase migration record.
-- This file documents an already-applied migration; do not re-run against production.
create policy "own profile insert" on public.profiles for insert with check (id = auth.uid());;\n