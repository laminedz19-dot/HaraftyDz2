-- Device tokens and user reports are authenticated-user resources.
-- Scope their RLS policies to authenticated and remove unused anon table grants.
ALTER POLICY "device tokens own"
ON public.device_tokens
TO authenticated;

ALTER POLICY "reports own or admin read"
ON public.reports
TO authenticated;

ALTER POLICY "authenticated report insert"
ON public.reports
TO authenticated;

ALTER POLICY "admin report update"
ON public.reports
TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.device_tokens FROM anon;
REVOKE ALL PRIVILEGES ON TABLE public.reports FROM anon;
