-- Add indexes for foreign-key columns that do not have a usable
-- leading-column index. Existing indexes and application data are preserved.
CREATE INDEX IF NOT EXISTS artisan_verification_requests_reviewed_by_fk_idx
  ON public.artisan_verification_requests (reviewed_by);

CREATE INDEX IF NOT EXISTS device_tokens_user_id_fk_idx
  ON public.device_tokens (user_id);

CREATE INDEX IF NOT EXISTS financial_transactions_artisan_id_fk_idx
  ON public.financial_transactions (artisan_id);
CREATE INDEX IF NOT EXISTS financial_transactions_payer_id_fk_idx
  ON public.financial_transactions (payer_id);
CREATE INDEX IF NOT EXISTS financial_transactions_request_id_fk_idx
  ON public.financial_transactions (request_id);

CREATE INDEX IF NOT EXISTS messages_sender_id_fk_idx
  ON public.messages (sender_id);

CREATE INDEX IF NOT EXISTS platform_settings_updated_by_fk_idx
  ON public.platform_settings (updated_by);

CREATE INDEX IF NOT EXISTS reports_reporter_id_fk_idx
  ON public.reports (reporter_id);
CREATE INDEX IF NOT EXISTS reports_resolved_by_fk_idx
  ON public.reports (resolved_by);
CREATE INDEX IF NOT EXISTS reports_target_message_id_fk_idx
  ON public.reports (target_message_id);
CREATE INDEX IF NOT EXISTS reports_target_request_id_fk_idx
  ON public.reports (target_request_id);
CREATE INDEX IF NOT EXISTS reports_target_user_id_fk_idx
  ON public.reports (target_user_id);

CREATE INDEX IF NOT EXISTS request_status_history_changed_by_fk_idx
  ON public.request_status_history (changed_by);
CREATE INDEX IF NOT EXISTS request_status_history_request_id_fk_idx
  ON public.request_status_history (request_id);

CREATE INDEX IF NOT EXISTS service_requests_artisan_id_fk_idx
  ON public.service_requests (artisan_id);
CREATE INDEX IF NOT EXISTS service_requests_customer_id_fk_idx
  ON public.service_requests (customer_id);
