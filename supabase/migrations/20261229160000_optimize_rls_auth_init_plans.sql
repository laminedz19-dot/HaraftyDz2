-- Optimize auth function evaluation in row-level security policies.
-- Preserve each policy's roles, command, and authorization predicate.
-- This migration only wraps stable auth lookups in scalar subqueries.

ALTER POLICY "artisan verification own insert" ON public.artisan_verification_requests
  WITH CHECK (artisan_id = (SELECT auth.uid()));

ALTER POLICY "conversation members read own" ON public.conversation_members
  USING (user_id = (SELECT auth.uid()));

ALTER POLICY "conversation participant read" ON public.conversations
  USING (EXISTS (
    SELECT 1
    FROM public.conversation_members AS m
    WHERE m.conversation_id = conversations.id
      AND m.user_id = (SELECT auth.uid())
  ));

ALTER POLICY "device tokens own" ON public.device_tokens
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

ALTER POLICY "customer favorites own" ON public.favorites
  USING (customer_id = (SELECT auth.uid()))
  WITH CHECK (customer_id = (SELECT auth.uid()));

ALTER POLICY "conversation member messages insert" ON public.messages
  WITH CHECK (
    sender_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1
      FROM public.conversation_members AS m
      WHERE m.conversation_id = messages.conversation_id
        AND m.user_id = (SELECT auth.uid())
    )
  );

ALTER POLICY "conversation member messages read" ON public.messages
  USING (EXISTS (
    SELECT 1
    FROM public.conversation_members AS m
    WHERE m.conversation_id = messages.conversation_id
      AND m.user_id = (SELECT auth.uid())
  ));

ALTER POLICY "notifications own" ON public.notifications
  USING (user_id = (SELECT auth.uid()));

ALTER POLICY "notifications own update" ON public.notifications
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

ALTER POLICY "platform settings admin write" ON public.platform_settings
  USING ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)))
  WITH CHECK ((SELECT public.has_role((SELECT auth.uid()), 'admin'::public.app_role)));

ALTER POLICY "own profile" ON public.profiles
  USING (id = (SELECT auth.uid()));

ALTER POLICY "own profile insert" ON public.profiles
  WITH CHECK (id = (SELECT auth.uid()));

ALTER POLICY "own profile update" ON public.profiles
  USING (id = (SELECT auth.uid()))
  WITH CHECK (id = (SELECT auth.uid()));

ALTER POLICY "authenticated report insert" ON public.reports
  WITH CHECK (reporter_id = (SELECT auth.uid()));

ALTER POLICY "request history participants insert" ON public.request_status_history
  WITH CHECK (changed_by = (SELECT auth.uid()));

ALTER POLICY "service areas artisan write" ON public.service_areas
  USING (artisan_id = (SELECT auth.uid()))
  WITH CHECK (artisan_id = (SELECT auth.uid()));

ALTER POLICY "customer request" ON public.service_requests
  WITH CHECK (customer_id = (SELECT auth.uid()));

ALTER POLICY "request participants" ON public.service_requests
  USING (
    customer_id = (SELECT auth.uid())
    OR artisan_id = (SELECT auth.uid())
  );
