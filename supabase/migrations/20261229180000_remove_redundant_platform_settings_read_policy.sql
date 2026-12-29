-- Remove a redundant SELECT policy without changing platform_settings access.
--
-- "platform settings admin write" is a PERMISSIVE FOR ALL policy for
-- authenticated admins. PostgreSQL applies its USING expression to SELECT,
-- and its expression is the same admin-role check as the standalone
-- "platform settings admin read" policy. Keeping both policies therefore
-- grants no additional access; it only causes an unnecessary permissive-policy
-- overlap. The FOR ALL policy and its WITH CHECK expression remain unchanged.

drop policy if exists "platform settings admin read"
  on public.platform_settings;
