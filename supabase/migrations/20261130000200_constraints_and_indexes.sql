-- ============================================================================
-- YOG MILK — Migration 02: Performance Indexes & Uniqueness Constraints
-- ============================================================================

-- Retailers
CREATE INDEX idx_retailers_user_id ON public.retailers(user_id);
CREATE INDEX idx_retailers_status ON public.retailers(approval_status);
CREATE INDEX idx_retailers_pending_block ON public.retailers(has_pending_payment_block) WHERE has_pending_payment_block = TRUE;
CREATE INDEX idx_retailers_area_city ON public.retailers(city, area);

-- Retailer Addresses (enforce at most 1 default address per retailer)
CREATE INDEX idx_retailer_addresses_retailer_id ON public.retailer_addresses(retailer_id);
CREATE UNIQUE INDEX uq_retailer_default_address ON public.retailer_addresses(retailer_id) WHERE is_default = TRUE;

CREATE INDEX idx_retailer_documents_retailer_id ON public.retailer_documents(retailer_id);
CREATE INDEX idx_retailer_timeline_retailer_id ON public.retailer_timeline_events(retailer_id, created_at DESC);

-- Catalog
CREATE INDEX idx_categories_display_order ON public.categories(display_order) WHERE is_visible = TRUE;
CREATE INDEX idx_products_category_id ON public.products(category_id);
CREATE INDEX idx_products_active_available ON public.products(is_active, is_available, sort_order);

-- Orders & Line Items
CREATE INDEX idx_orders_retailer_id_placed_at ON public.orders(retailer_id, placed_at DESC);
CREATE INDEX idx_orders_status ON public.orders(order_status);
CREATE INDEX idx_orders_payment_status ON public.orders(payment_status);
CREATE INDEX idx_orders_delivery_status ON public.orders(delivery_status);
-- Fast lookup for Rule 4.4 Pending/Partial Payment Block check
CREATE INDEX idx_orders_pending_payment_block ON public.orders(retailer_id)
  WHERE payment_status IN ('PENDING', 'PARTIALLY_PAID') AND order_status <> 'CANCELLED';

CREATE INDEX idx_order_items_order_id ON public.order_items(order_id);
CREATE INDEX idx_order_items_product_id ON public.order_items(product_id);
CREATE INDEX idx_order_status_history_order_id ON public.order_status_history(order_id, created_at ASC);

-- Payments & Immutable Payment Transactions
CREATE INDEX idx_payments_order_id ON public.payments(order_id);
CREATE INDEX idx_payments_retailer_id ON public.payments(retailer_id, created_at DESC);
CREATE INDEX idx_payments_status ON public.payments(payment_status);
CREATE UNIQUE INDEX uq_payments_provider_payment_id ON public.payments(provider_payment_id) WHERE provider_payment_id IS NOT NULL;

CREATE INDEX idx_payment_tx_payment_id ON public.payment_transactions(payment_id, created_at ASC);
CREATE INDEX idx_payment_tx_order_id ON public.payment_transactions(order_id, created_at ASC);
CREATE INDEX idx_payment_tx_retailer_id ON public.payment_transactions(retailer_id, created_at DESC);
CREATE UNIQUE INDEX uq_payment_tx_receipt_number ON public.payment_transactions(receipt_number)
  WHERE receipt_number IS NOT NULL AND tx_status = 'PAID';
CREATE UNIQUE INDEX uq_payment_tx_provider_id ON public.payment_transactions(provider_payment_id)
  WHERE provider_payment_id IS NOT NULL AND tx_status = 'PAID';

-- Deliveries
CREATE INDEX idx_deliveries_retailer_id ON public.deliveries(retailer_id);
CREATE INDEX idx_deliveries_status ON public.deliveries(delivery_status);
CREATE INDEX idx_delivery_status_history_delivery_id ON public.delivery_status_history(delivery_id, created_at ASC);

-- Invoices
CREATE INDEX idx_invoices_retailer_id_date ON public.invoices(retailer_id, invoice_date DESC);
CREATE INDEX idx_invoices_status ON public.invoices(status);
CREATE INDEX idx_invoice_items_invoice_id ON public.invoice_items(invoice_id);

-- Notifications & Audit Logs
CREATE INDEX idx_notifications_recipient_unread ON public.notifications(recipient_user_id, created_at DESC)
  WHERE is_read = FALSE;
CREATE INDEX idx_notifications_role_created ON public.notifications(recipient_role, created_at DESC);
CREATE INDEX idx_audit_logs_created_at ON public.audit_logs(created_at DESC);
CREATE INDEX idx_audit_logs_seq_num ON public.audit_logs(seq_num DESC);
CREATE INDEX idx_audit_logs_target ON public.audit_logs(target_entity_type, target_entity_id);
