-- Policies that require an authenticated user or an admin role should
-- not be granted to the PUBLIC pseudo-role. Their existing predicates remain
-- unchanged; only the applicable database role is narrowed.
ALTER POLICY "admin services read" ON public.artisan_services TO authenticated;
ALTER POLICY "admin services update" ON public.artisan_services TO authenticated;

ALTER POLICY "platform settings admin write" ON public.platform_settings TO authenticated;
ALTER POLICY "platform settings admin read" ON public.platform_settings TO authenticated;

ALTER POLICY "own profile insert" ON public.profiles TO authenticated;
ALTER POLICY "admin profiles read" ON public.profiles TO authenticated;
ALTER POLICY "own profile" ON public.profiles TO authenticated;
ALTER POLICY "own profile update" ON public.profiles TO authenticated;

ALTER POLICY "service areas artisan write" ON public.service_areas TO authenticated;
