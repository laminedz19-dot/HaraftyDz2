-- Trigger-only functions are invoked by PostgreSQL through their attached triggers.
-- They are not application RPC endpoints. Revoke direct client execution while
-- preserving the trigger definitions and their automatic behavior.
REVOKE EXECUTE ON FUNCTION public.audit_artisan_verification_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.audit_legal_document_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.audit_payment_method_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.audit_subscription_plan_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_account_deletion_request() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.protect_artisan_verification() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.stamp_admin_configuration_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.stamp_legal_document_change() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.validate_artisan_portfolio_item() FROM PUBLIC, anon, authenticated;
