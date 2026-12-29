-- Remove the narrower artisan/admin UPDATE policy because the consolidated
-- participant policy already covers artisans, customers, and administrators.
-- The existing BEFORE UPDATE trigger continues to enforce immutable fields
-- and the allowed status transitions for each participant.
DROP POLICY IF EXISTS "artisan or admin updates service requests"
ON public.service_requests;
