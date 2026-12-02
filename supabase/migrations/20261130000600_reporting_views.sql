-- ============================================================================
-- YOG MILK — Migration 06: Reporting Views & Realtime Registration
-- ============================================================================

-- 1. Live Admin Dashboard KPIs
CREATE OR REPLACE VIEW public.v_admin_dashboard_kpis
WITH (security_invoker = TRUE) AS
SELECT
  (SELECT COUNT(*) FROM public.orders WHERE (placed_at AT TIME ZONE 'Asia/Kolkata')::DATE = (NOW() AT TIME ZONE 'Asia/Kolkata')::DATE) AS today_orders_count,
  (SELECT COALESCE(SUM(total_payable - amount_paid), 0.00) FROM public.orders WHERE payment_status IN ('PENDING', 'PARTIALLY_PAID') AND order_status <> 'CANCELLED') AS pending_cod_amount,
  (SELECT COUNT(*) FROM public.deliveries WHERE delivery_status = 'NOT_ASSIGNED') AS unassigned_deliveries_count,
  (SELECT COUNT(*) FROM public.retailers WHERE approval_status = 'WAITING_APPROVAL') AS pending_approvals_count,
  (SELECT COALESCE(SUM(total_payable), 0.00) FROM public.orders WHERE order_status <> 'CANCELLED' AND DATE_TRUNC('month', placed_at AT TIME ZONE 'Asia/Kolkata') = DATE_TRUNC('month', NOW() AT TIME ZONE 'Asia/Kolkata')) AS mtd_revenue;

-- 2. Retailer 360 Summary Metrics
CREATE OR REPLACE VIEW public.v_retailer_360_summary
WITH (security_invoker = TRUE) AS
SELECT
  r.id AS retailer_id,
  r.account_code,
  r.business_name,
  r.approval_status,
  r.has_pending_payment_block,
  COUNT(o.id) FILTER (WHERE o.order_status <> 'CANCELLED') AS total_orders_count,
  COUNT(o.id) FILTER (WHERE o.order_status = 'DELIVERED') AS delivered_orders_count,
  COALESCE(SUM(o.total_payable) FILTER (WHERE o.order_status <> 'CANCELLED'), 0.00) AS total_billed_value,
  COALESCE(SUM(o.amount_paid) FILTER (WHERE o.order_status <> 'CANCELLED'), 0.00) AS total_payments_received,
  COALESCE(SUM(o.total_payable - o.amount_paid) FILTER (WHERE o.payment_status IN ('PENDING', 'PARTIALLY_PAID') AND o.order_status <> 'CANCELLED'), 0.00) AS outstanding_balance
FROM public.retailers r
LEFT JOIN public.orders o ON o.retailer_id = r.id
GROUP BY r.id, r.account_code, r.business_name, r.approval_status, r.has_pending_payment_block;

-- 3. Daily Revenue Summary (for Admin Reports & Flutter Purchases Analytics)
CREATE OR REPLACE VIEW public.v_daily_revenue_summary
WITH (security_invoker = TRUE) AS
SELECT
  (placed_at AT TIME ZONE 'Asia/Kolkata')::DATE AS order_day,
  COUNT(*) FILTER (WHERE order_status <> 'CANCELLED') AS order_count,
  COALESCE(SUM(total_payable) FILTER (WHERE order_status <> 'CANCELLED'), 0.00) AS gross_billed,
  COALESCE(SUM(amount_paid) FILTER (WHERE order_status <> 'CANCELLED'), 0.00) AS collected_revenue,
  COALESCE(SUM(total_payable - amount_paid) FILTER (WHERE payment_status IN ('PENDING', 'PARTIALLY_PAID') AND order_status <> 'CANCELLED'), 0.00) AS pending_cod
FROM public.orders
GROUP BY (placed_at AT TIME ZONE 'Asia/Kolkata')::DATE
ORDER BY order_day DESC;

-- 4. Top Products Summary
CREATE OR REPLACE VIEW public.v_top_products_summary
WITH (security_invoker = TRUE) AS
SELECT
  oi.product_id,
  oi.product_name_snapshot AS product_name,
  oi.pack_size_snapshot AS pack_size,
  SUM(oi.quantity) AS total_units_sold,
  SUM(oi.crate_count) AS total_crates_sold,
  COALESCE(SUM(oi.line_total), 0.00) AS total_revenue
FROM public.order_items oi
JOIN public.orders o ON o.id = oi.order_id
WHERE o.order_status <> 'CANCELLED'
GROUP BY oi.product_id, oi.product_name_snapshot, oi.pack_size_snapshot
ORDER BY total_revenue DESC;

-- 5. Register Realtime Tables (safe if publication exists)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.ordering_schedules;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.ordering_schedule_exceptions;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.retailers;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.deliveries;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
EXCEPTION WHEN duplicate_object THEN
  NULL;
END;
$$;
