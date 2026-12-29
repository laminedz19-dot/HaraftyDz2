-- Keep client table privileges aligned with the operations used by the app.
-- RLS does not protect against TRUNCATE, so remove that table-level privilege.
REVOKE TRUNCATE, REFERENCES, TRIGGER
ON TABLE public.artisan_portfolio_items, public.artisan_subscriptions
FROM anon, authenticated;

-- Subscription requests are submitted by artisans and reviewed by admins;
-- neither workflow requires clients to delete subscription rows.
REVOKE DELETE
ON TABLE public.artisan_subscriptions
FROM anon, authenticated;
