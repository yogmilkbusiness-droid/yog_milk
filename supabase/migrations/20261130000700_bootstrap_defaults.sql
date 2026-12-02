-- ============================================================================
-- YOG MILK — Migration 07: Production-Safe Singleton Configuration Bootstrap
-- ============================================================================
-- Inserts ONLY required operational configuration defaults (business_settings
-- and ordering_schedules). Contains ZERO fake retailers, orders, or payments.
-- Development test data lives separately in supabase/seed.sql.
-- ============================================================================

INSERT INTO public.business_settings (
  id, firm_name, legal_entity_name, fssai_license_number, central_hub_address,
  operational_phone, escalation_email, delivery_fee, free_delivery_threshold, cod_max_order_amount
) VALUES (
  1, 'YOG MILK', 'YOG MILK DAIRY PRODUCTS PVT. LTD.', '11524022000189',
  'Yog Milk Gaushala & Dairy Farm, Survey No. 42, Devlali Agro Corridor, Pune, Maharashtra - 411038',
  '+91 98201 54321', 'care@yogmilk.in', 50.00, 3000.00, 10000.00
) ON CONFLICT (id) DO NOTHING;

INSERT INTO public.ordering_schedules (
  id, timezone, open_time, close_time, operating_days, cutoff_buffer_minutes, next_dawn_dispatch_slot
) VALUES (
  '00000000-0000-0000-0000-000000000001',
  'Asia/Kolkata', '07:00:00', '17:00:00', '{1,2,3,4,5,6}', 30, '05:00 AM - 08:00 AM'
) ON CONFLICT (id) DO NOTHING;
