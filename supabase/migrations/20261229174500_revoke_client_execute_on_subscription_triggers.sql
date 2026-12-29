-- Trigger functions are invoked by PostgreSQL through their attached triggers.
-- They are not application RPC endpoints and should not be directly executable
-- by client roles. Revoking EXECUTE does not disable trigger invocation.
REVOKE EXECUTE ON FUNCTION private.set_artisan_trial_window() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION private.validate_artisan_subscription_request() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.prepare_artisan_subscription() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_artisan_subscription_review() FROM PUBLIC, anon, authenticated;
