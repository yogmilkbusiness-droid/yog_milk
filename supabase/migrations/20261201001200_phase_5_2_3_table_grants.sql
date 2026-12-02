-- ============================================================================
-- YOG MILK — Migration 12: Phase 5.2.3 Least-Privilege Table & View Grants
-- ============================================================================
-- Corrective forward-only migration resolving missing SQL GRANT privileges for
-- authenticated and service_role discovered during cloud runtime testing on
-- yog-milk-development (Postgres 17 via supabase db push).
--
-- Strictly preserves least-privilege access matching RLS_SECURITY_MATRIX.md:
--   - anon: ZERO table/sequence privileges
--   - authenticated: minimum required SELECT / INSERT / UPDATE / DELETE per table
--     (orders, payments, deliveries, invoices, audit_logs are SELECT-ONLY;
--      mutations must flow through hardened SECURITY DEFINER RPCs)
--   - service_role: full table & sequence privileges for trusted Edge Functions
-- ============================================================================

GRANT USAGE ON SCHEMA public TO authenticated, service_role;

-- Ensure anon has zero access
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;

-- Trusted backend service_role
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- Authenticated role: strict per-table least-privilege grants
GRANT SELECT, INSERT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_roles TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.retailers TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.retailer_addresses TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.retailer_documents TO authenticated;
GRANT SELECT, INSERT ON public.retailer_timeline_events TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.categories TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.products TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ordering_schedules TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.ordering_schedule_exceptions TO authenticated;

-- Financial, order, delivery, invoice & audit tables: SELECT-ONLY for authenticated
GRANT SELECT ON public.orders TO authenticated;
GRANT SELECT ON public.order_items TO authenticated;
GRANT SELECT ON public.order_status_history TO authenticated;
GRANT SELECT ON public.payments TO authenticated;
GRANT SELECT ON public.payment_transactions TO authenticated;
GRANT SELECT ON public.payment_webhook_events TO authenticated;
GRANT SELECT ON public.deliveries TO authenticated;
GRANT SELECT ON public.delivery_status_history TO authenticated;
GRANT SELECT ON public.invoices TO authenticated;
GRANT SELECT ON public.invoice_items TO authenticated;
GRANT SELECT ON public.audit_logs TO authenticated;

-- Notifications, settings & device tokens
GRANT SELECT, INSERT, UPDATE ON public.notifications TO authenticated;
GRANT SELECT, UPDATE ON public.business_settings TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.device_tokens TO authenticated;

-- Reporting views (security_invoker = TRUE)
GRANT SELECT ON public.v_admin_dashboard_kpis TO authenticated;
GRANT SELECT ON public.v_retailer_360_summary TO authenticated;
GRANT SELECT ON public.v_daily_revenue_summary TO authenticated;
GRANT SELECT ON public.v_top_products_summary TO authenticated;
