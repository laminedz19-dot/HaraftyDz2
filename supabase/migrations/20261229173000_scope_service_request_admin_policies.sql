-- Admin-only service request policies do not need PUBLIC role membership.
-- Preserve their admin predicates and narrow execution to authenticated sessions.
ALTER POLICY "admin requests read" ON public.service_requests TO authenticated;
ALTER POLICY "admin requests update" ON public.service_requests TO authenticated;
