-- ============================================================================
-- YOG MILK — Migration 04: Hardened Row Level Security (RLS) Policies
-- ============================================================================
-- Zero-trust tenant isolation for Retailers & RBAC for Admin Staff.
-- ============================================================================

-- Revoke all default table/sequence privileges from anon
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;

-- Enable RLS on all 23 tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.retailers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.retailer_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.retailer_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.retailer_timeline_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ordering_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ordering_schedule_exceptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_webhook_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invoice_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.business_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 1. profiles & user_roles
-- ----------------------------------------------------------------------------
CREATE POLICY "profiles_select_own_or_admin"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (id = auth.uid() OR public.is_admin_staff());

CREATE POLICY "profiles_insert_own"
  ON public.profiles FOR INSERT
  TO authenticated
  WITH CHECK (id = auth.uid());

CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

CREATE POLICY "user_roles_select_own_or_super_admin"
  ON public.user_roles FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() OR public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]));

CREATE POLICY "user_roles_manage_super_admin"
  ON public.user_roles FOR ALL
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]));

-- ----------------------------------------------------------------------------
-- 2. retailers, addresses, documents, timeline
-- ----------------------------------------------------------------------------
CREATE POLICY "retailers_select_own_or_admin"
  ON public.retailers FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() OR public.is_admin_staff());

CREATE POLICY "retailers_insert_own_signup"
  ON public.retailers FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND approval_status = 'WAITING_APPROVAL'
    AND has_pending_payment_block = FALSE
  );

CREATE POLICY "retailers_update_own_or_admin"
  ON public.retailers FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid() OR public.is_admin_staff())
  WITH CHECK (user_id = auth.uid() OR public.is_admin_staff());

CREATE POLICY "retailer_addresses_own_all"
  ON public.retailer_addresses FOR ALL
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff())
  WITH CHECK (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "retailer_documents_select_own_or_admin"
  ON public.retailer_documents FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "retailer_documents_insert_own"
  ON public.retailer_documents FOR INSERT
  TO authenticated
  WITH CHECK (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "retailer_documents_update_admin"
  ON public.retailer_documents FOR UPDATE
  TO authenticated
  USING (public.is_admin_staff())
  WITH CHECK (public.is_admin_staff());

CREATE POLICY "retailer_timeline_select_own_or_admin"
  ON public.retailer_timeline_events FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "retailer_timeline_insert_admin"
  ON public.retailer_timeline_events FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin_staff());

-- ----------------------------------------------------------------------------
-- 3. Catalog & Ordering Schedule
-- ----------------------------------------------------------------------------
CREATE POLICY "categories_select_visible_or_admin"
  ON public.categories FOR SELECT
  TO authenticated
  USING (is_visible = TRUE OR public.is_admin_staff());

CREATE POLICY "categories_manage_admin"
  ON public.categories FOR ALL
  TO authenticated
  USING (public.is_admin_staff())
  WITH CHECK (public.is_admin_staff());

CREATE POLICY "products_select_active_or_admin"
  ON public.products FOR SELECT
  TO authenticated
  USING (is_active = TRUE OR public.is_admin_staff());

CREATE POLICY "products_manage_admin"
  ON public.products FOR ALL
  TO authenticated
  USING (public.is_admin_staff())
  WITH CHECK (public.is_admin_staff());

CREATE POLICY "ordering_schedules_select_authenticated"
  ON public.ordering_schedules FOR SELECT
  TO authenticated
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "ordering_schedules_manage_admin"
  ON public.ordering_schedules FOR ALL
  TO authenticated
  USING (public.is_admin_staff())
  WITH CHECK (public.is_admin_staff());

CREATE POLICY "ordering_schedule_exceptions_select_authenticated"
  ON public.ordering_schedule_exceptions FOR SELECT
  TO authenticated
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "ordering_schedule_exceptions_manage_admin"
  ON public.ordering_schedule_exceptions FOR ALL
  TO authenticated
  USING (public.is_admin_staff())
  WITH CHECK (public.is_admin_staff());

-- ----------------------------------------------------------------------------
-- 4. Orders, Items & History (Mutations via SECURITY DEFINER RPCs only)
-- ----------------------------------------------------------------------------
CREATE POLICY "orders_select_own_or_admin"
  ON public.orders FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "order_items_select_own_or_admin"
  ON public.order_items FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_id AND (o.retailer_id = public.current_retailer_id() OR public.is_admin_staff())
    )
  );

CREATE POLICY "order_status_history_select_own_or_admin"
  ON public.order_status_history FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_id AND (o.retailer_id = public.current_retailer_id() OR public.is_admin_staff())
    )
  );

-- ----------------------------------------------------------------------------
-- 5. Payments, Immutable Transactions & Webhook Events (Mutations via RPCs only)
-- ----------------------------------------------------------------------------
CREATE POLICY "payments_select_own_or_admin"
  ON public.payments FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "payment_transactions_select_own_or_admin"
  ON public.payment_transactions FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "payment_webhook_events_admin_only"
  ON public.payment_webhook_events FOR SELECT
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[]));

-- ----------------------------------------------------------------------------
-- 6. Deliveries & Dispatch History (ADR-013; Mutations via RPCs only)
-- ----------------------------------------------------------------------------
CREATE POLICY "deliveries_select_own_or_admin"
  ON public.deliveries FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "delivery_status_history_select_own_or_admin"
  ON public.delivery_status_history FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.deliveries d
      WHERE d.id = delivery_id AND (d.retailer_id = public.current_retailer_id() OR public.is_admin_staff())
    )
  );

-- ----------------------------------------------------------------------------
-- 7. Non-GST Commercial Invoices
-- ----------------------------------------------------------------------------
CREATE POLICY "invoices_select_own_or_admin"
  ON public.invoices FOR SELECT
  TO authenticated
  USING (retailer_id = public.current_retailer_id() OR public.is_admin_staff());

CREATE POLICY "invoice_items_select_own_or_admin"
  ON public.invoice_items FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.invoices i
      WHERE i.id = invoice_id AND (i.retailer_id = public.current_retailer_id() OR public.is_admin_staff())
    )
  );

-- ----------------------------------------------------------------------------
-- 8. Notifications, Business Settings & Audit Logs
-- ----------------------------------------------------------------------------
CREATE POLICY "notifications_select_scoped"
  ON public.notifications FOR SELECT
  TO authenticated
  USING (
    recipient_user_id = auth.uid()
    OR (recipient_role = 'RETAILER' AND recipient_user_id IS NULL AND public.is_approved_retailer())
    OR (recipient_role = 'ADMIN' AND public.is_admin_staff())
  );

CREATE POLICY "notifications_update_read_own"
  ON public.notifications FOR UPDATE
  TO authenticated
  USING (recipient_user_id = auth.uid() OR (recipient_role = 'ADMIN' AND public.is_admin_staff()))
  WITH CHECK (recipient_user_id = auth.uid() OR (recipient_role = 'ADMIN' AND public.is_admin_staff()));

CREATE POLICY "notifications_insert_admin"
  ON public.notifications FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin_staff());

CREATE POLICY "business_settings_select_authenticated"
  ON public.business_settings FOR SELECT
  TO authenticated
  USING (auth.uid() IS NOT NULL);

CREATE POLICY "business_settings_update_super_admin"
  ON public.business_settings FOR UPDATE
  TO authenticated
  USING (public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]))
  WITH CHECK (public.has_admin_role(ARRAY['SUPER_ADMIN']::public.admin_role[]));

CREATE POLICY "audit_logs_select_admin_only"
  ON public.audit_logs FOR SELECT
  TO authenticated
  USING (public.is_admin_staff());
