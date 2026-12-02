-- ============================================================================
-- YOG MILK — Development Seed Data (supabase/seed.sql)
-- ============================================================================
-- FOR DEVELOPMENT / STAGING ONLY. NEVER run in production!
-- Repeatable & idempotent (ON CONFLICT DO NOTHING).
-- Zero credit data; Non-GST compliant.
-- ============================================================================

-- 1. Categories (5 categories)
INSERT INTO public.categories (id, slug, name_en, name_hi, name_mr, display_order, is_visible) VALUES
  ('10000000-0000-0000-0000-000000000001', 'cow-milk', 'Cow Milk', 'गाय का दूध', 'गाईचे दूध', 1, TRUE),
  ('10000000-0000-0000-0000-000000000002', 'buffalo-milk', 'Buffalo Milk', 'भैंस का दूध', 'म्हशीचे दूध', 2, TRUE),
  ('10000000-0000-0000-0000-000000000003', 'paneer-butter', 'Paneer & Butter', 'पनीर और मक्खन', 'पनीर आणि लोणी', 3, TRUE),
  ('10000000-0000-0000-0000-000000000004', 'curd-taak', 'Curd & Taak', 'दही और छाछ', 'दही आणि ताक', 4, TRUE),
  ('10000000-0000-0000-0000-000000000005', 'artisanal-ghee', 'Artisanal Ghee', 'देसी घी', 'साजूक तूप', 5, TRUE)
ON CONFLICT (slug) DO NOTHING;

-- 2. Products (6 canonical SKUs; stock_in_crates is advisory-only)
INSERT INTO public.products (
  id, sku, category_id, name_en, name_hi, name_mr, description_en,
  pack_size, unit, units_per_crate, wholesale_price, minimum_quantity, quantity_increment,
  fat_percentage, snf_percentage, stock_in_crates, is_available, is_active, sort_order
) VALUES
  ('20000000-0000-0000-0000-000000000001', 'YM-PRD-001', '10000000-0000-0000-0000-000000000001',
   'Gir Cow Full Cream Milk', 'गिर गाय फुल क्रीम दूध', 'गीर गाईचे फुल क्रीम दूध',
   'Fresh A2 Gir Cow whole milk from Satara farms. Pasteurized and homogenized.',
   '1L Pouch', '1L pouch', 12, 68.00, 1, 1, 4.50, 8.50, 120, TRUE, TRUE, 1),
  ('20000000-0000-0000-0000-000000000002', 'YM-PRD-002', '10000000-0000-0000-0000-000000000002',
   'Buffalo Full Cream Gold Milk', 'भैंस फुल क्रीम गोल्ड दूध', 'म्हशीचे फुल क्रीम गोल्ड दूध',
   'Rich Kolhapuri buffalo milk, high fat content ideal for tea stalls and sweetmakers.',
   '1L Pouch', '1L pouch', 12, 80.00, 1, 1, 6.50, 9.00, 95, TRUE, TRUE, 2),
  ('20000000-0000-0000-0000-000000000003', 'YM-PRD-003', '10000000-0000-0000-0000-000000000003',
   'Fresh Malai Paneer', 'ताजा मलाई पनीर', 'ताजे मलाई पनीर',
   'Soft vacuum-packed traditional malai paneer, zero preservatives.',
   '1kg Vacuum Pack', '1kg pack', 5, 380.00, 1, 1, 22.00, 18.00, 40, TRUE, TRUE, 3),
  ('20000000-0000-0000-0000-000000000004', 'YM-PRD-004', '10000000-0000-0000-0000-000000000004',
   'Spiced Masala Taak (Buttermilk)', 'मसाला छाछ', 'मसाला ताक',
   'Traditional spiced buttermilk with roasted cumin, ginger, and green chilli.',
   '200ml Pouch', '200ml pouch', 24, 15.00, 1, 1, 1.50, 8.00, 80, TRUE, TRUE, 4),
  ('20000000-0000-0000-0000-000000000005', 'YM-PRD-005', '10000000-0000-0000-0000-000000000005',
   'Traditional Vedic Cow Ghee', 'वैदिक गाय का घी', 'पारंपरिक गाईचे तूप',
   'Bilona method golden cow ghee prepared from curd cultured cream.',
   '500ml Glass Jar', '500ml jar', 6, 650.00, 1, 1, 99.80, 0.00, 30, TRUE, TRUE, 5),
  ('20000000-0000-0000-0000-000000000006', 'YM-PRD-006', '10000000-0000-0000-0000-000000000004',
   'Cow Milk Dahi (Thick Curd)', 'गाय के दूध का दही', 'गाईच्या दुधाचे घट्ट दही',
   'Set curd with thick natural cream layer and mild lactic sweetness.',
   '500g Tub', '500g tub', 12, 42.00, 1, 1, 4.00, 8.50, 55, TRUE, TRUE, 6)
ON CONFLICT (sku) DO NOTHING;

-- 3. Canonical Seed Retailers (6 retailers across all lifecycle states)
INSERT INTO public.retailers (
  id, account_code, business_name, owner_name, phone, email, business_type, fssai_number,
  shop_address, city, district, state, pincode, area, delivery_address,
  approval_status, hold_reason, has_pending_payment_block
) VALUES
  ('30000000-0000-0000-0000-000000000001', 'YM-ACC-0841', 'Om Sai Dairy & Sweets', 'Ramesh Patil',
   '+919822012345', 'ramesh.patil@omsaidairy.in', 'Dairy Parlor & Sweet Mart', '21522026000412',
   'Shop No. 4, Anand Nagar, Paud Road', 'Pune', 'Pune', 'Maharashtra', '411038', 'Kothrud',
   'Shop No. 4, Anand Nagar, Paud Road, Kothrud, Pune 411038', 'APPROVED', NULL, TRUE),
  ('30000000-0000-0000-0000-000000000002', 'YM-ACC-0842', 'Shree Krishna Milk Centre', 'Sunil Shinde',
   '+919822054321', 'sunil@krishnamilk.in', 'Dairy Parlor', '21522026000518',
   'Booth 12, Gadital Chowk', 'Pune', 'Pune', 'Maharashtra', '411028', 'Hadapsar',
   'Booth 12, Gadital Chowk, Hadapsar, Pune 411028', 'APPROVED', NULL, FALSE),
  ('30000000-0000-0000-0000-000000000003', 'YM-APP-0901', 'Gajanan Daily Needs', 'Vinod More',
   '+919822099887', NULL, 'Kirana & Daily Needs', '21524022000741',
   'Dutta Mandir Road, Wakad', 'Pune', 'Pune', 'Maharashtra', '411057', 'Wakad',
   'Dutta Mandir Road, Wakad, Pune 411057', 'WAITING_APPROVAL', NULL, FALSE),
  ('30000000-0000-0000-0000-000000000004', 'YM-ACC-0942', 'Sharma General Store', 'Rajesh Sharma',
   '+919822033445', NULL, 'General Store & Dairy', NULL,
   'Shop 8, Manik Baug, Sinhagad Road', 'Pune', 'Pune', 'Maharashtra', '411051', 'Sinhagad Road',
   'Shop 8, Manik Baug, Sinhagad Road, Pune 411051', 'SUSPENDED',
   'Morning route restructuring in your sector / pending cold-chain verification.', FALSE),
  ('30000000-0000-0000-0000-000000000005', 'YM-APP-0719', 'Balaji Milk Corner', 'Mahesh Kulkarni',
   '+919822011111', NULL, 'Milk Parlor', NULL,
   'Near Bus Stand, Karad Road', 'Satara', 'Satara', 'Maharashtra', '415001', 'Satara Central',
   'Near Bus Stand, Karad Road, Satara 415001', 'REJECTED',
   'FSSAI license document could not be verified. Please contact YOG MILK onboarding desk.', FALSE),
  ('30000000-0000-0000-0000-000000000006', 'YM-ACC-0610', 'Kaveri Dairy Mart', 'Prakash Jadhav',
   '+919822022222', NULL, 'Dairy Parlor', NULL,
   'Rajarampuri 4th Lane', 'Kolhapur', 'Kolhapur', 'Maharashtra', '416008', 'Rajarampuri',
   'Rajarampuri 4th Lane, Kolhapur 416008', 'DEACTIVATED',
   'Account deactivated due to prolonged inactivity (> 90 days without dawn orders).', FALSE)
ON CONFLICT (phone) DO NOTHING;

-- 4. Canonical Order YM-2026-8841 (Rule 4.4 Benchmark: ₹2,450.00 COD Pending)
INSERT INTO public.orders (
  id, order_code, retailer_id, order_status, payment_status, delivery_status, payment_method,
  subtotal, delivery_charge, total_payable, amount_paid, delivery_address, delivery_address_snapshot,
  special_instructions, placed_at
) VALUES (
  '40000000-0000-0000-0000-000000008841', 'YM-2026-8841', '30000000-0000-0000-0000-000000000001',
  'PROCESSING', 'PENDING', 'ASSIGNED', 'COD',
  2392.00, 58.00, 2450.00, 0.00,
  'Shop No. 4, Anand Nagar, Paud Road, Kothrud, Pune 411038',
  '{"business_name":"Om Sai Dairy & Sweets","owner_name":"Ramesh Patil","phone":"+919822012345","area":"Kothrud","city":"Pune","pincode":"411038"}'::jsonb,
  'Insulated drop crate outside store shutter.',
  NOW() - INTERVAL '3 hours'
) ON CONFLICT (order_code) DO NOTHING;

INSERT INTO public.order_items (
  id, order_id, product_id, product_name_snapshot, pack_size_snapshot, quantity, crate_count, unit_price_snapshot, line_total
) VALUES
  ('50000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000008841', '20000000-0000-0000-0000-000000000001', 'Gir Cow Full Cream Milk 1L', '1L Pouch', 24, 2, 68.00, 1632.00),
  ('50000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000008841', '20000000-0000-0000-0000-000000000003', 'Fresh Malai Paneer 1kg', '1kg Vacuum Pack', 2, 1, 380.00, 760.00)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.deliveries (
  delivery_code, order_id, retailer_id, driver_name, driver_phone, common_van_info, delivery_status
) VALUES (
  'YMD-2026-8841', '40000000-0000-0000-0000-000000008841', '30000000-0000-0000-0000-000000000001',
  'Santosh Jadhav', '+91 98230 11223', 'Yog Milk Delivery Van', 'ASSIGNED'
) ON CONFLICT (delivery_code) DO NOTHING;

INSERT INTO public.payments (
  payment_code, order_id, retailer_id, amount, amount_received, payment_method, payment_status
) VALUES (
  'PAY-2026-8841', '40000000-0000-0000-0000-000000008841', '30000000-0000-0000-0000-000000000001',
  2450.00, 0.00, 'COD', 'PENDING'
) ON CONFLICT (payment_code) DO NOTHING;

INSERT INTO public.invoices (
  invoice_number, order_id, retailer_id, supplier_snapshot, retailer_snapshot,
  subtotal, delivery_fee, total_payable, amount_received, status, is_gst_exempt
) VALUES (
  'INV-2026-1049', '40000000-0000-0000-0000-000000008841', '30000000-0000-0000-0000-000000000001',
  '{"firm_name":"YOG MILK","fssai":"11524022000189"}'::jsonb,
  '{"business_name":"Om Sai Dairy & Sweets","owner_name":"Ramesh Patil"}'::jsonb,
  2392.00, 58.00, 2450.00, 0.00, 'ISSUED', TRUE
) ON CONFLICT (invoice_number) DO NOTHING;
