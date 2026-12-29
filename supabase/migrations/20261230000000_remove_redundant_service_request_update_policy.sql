-- The participant UPDATE policy already covers customers, artisans and admins.
-- Remove the narrower overlapping policy to keep authorization unambiguous.
-- The existing BEFORE UPDATE trigger continues to validate immutable fields
-- and allowed service-request status transitions.
DROP POLICY IF EXISTS "artisan or admin updates service requests"
ON public.service_requests;
