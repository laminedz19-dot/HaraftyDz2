-- Restrict client execution of internal marketplace trigger functions.
-- PostgreSQL invokes these functions through their table triggers.
revoke all on function public.enforce_service_quote_transition()
  from public, anon, authenticated;

revoke all on function public.prevent_overlapping_artisan_availability()
  from public, anon, authenticated;
