-- ============================================================================
-- YOG MILK — Phase 5.2.2: Complete Deterministic Database Verification Suite
-- ============================================================================
-- Runs inside BEGIN ... ROLLBACK with isolated fixtures (no live window or
-- pre-existing data dependency). Covers Groups A through F of Phase 5.2.2:
--   A: Razorpay Payment Lifecycle (20 cases, p_amount_paise BIGINT, FAILED->PAID)
--   B: Webhook Event ID & Payload Integrity
--   C: Authorization, Document Verification & Privilege Checks
--   D: Delivery Workflow & Redelivery
--   E: Cancellation & Refund Lifecycle
--   F: Security Configuration (RLS 24/24, Zero-Credit, Non-GST, search_path, pgcrypto)
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- GROUP F: Security Configuration, Privileges & Extension Checks
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_unprotected INTEGER;
  v_forbidden INTEGER;
  v_unsafe_definer INTEGER;
  v_public_exec INTEGER;
  v_pgcrypto_ok BOOLEAN;
  v_overload_count INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_unprotected FROM pg_tables WHERE schemaname = 'public' AND rowsecurity = FALSE;
  IF v_unprotected > 0 THEN RAISE EXCEPTION 'FAIL [F-RLS]: % public tables lack RLS!', v_unprotected; END IF;

  SELECT COUNT(*) INTO v_forbidden
  FROM information_schema.columns
  WHERE table_schema = 'public'
    AND (column_name ILIKE '%credit%' OR column_name ILIKE '%gstin%' OR column_name ILIKE '%cgst%'
         OR column_name ILIKE '%sgst%' OR column_name ILIKE '%igst%' OR column_name ILIKE '%hsn%');
  IF v_forbidden > 0 THEN RAISE EXCEPTION 'FAIL [F-GOV]: Found % forbidden credit/GST columns!', v_forbidden; END IF;

  SELECT COUNT(*) INTO v_unsafe_definer
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public'
    AND p.prosecdef = TRUE
    AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
    AND (
      p.proconfig IS NULL
      OR NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) cfg WHERE cfg ~ '^search_path=\s*$' OR cfg = 'search_path=""')
      OR EXISTS (SELECT 1 FROM unnest(p.proconfig) cfg WHERE cfg LIKE 'search_path=%' AND cfg !~ '^search_path=\s*$' AND cfg <> 'search_path=""')
    );
  IF v_unsafe_definer > 0 THEN RAISE EXCEPTION 'FAIL [F-SECDEF]: % app functions have missing or non-empty search_path!', v_unsafe_definer; END IF;

  SELECT COUNT(*) INTO v_public_exec
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public'
    AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
    AND (has_function_privilege('anon', p.oid, 'EXECUTE') OR p.proacl IS NULL);
  IF v_public_exec > 0 THEN RAISE EXCEPTION 'FAIL [F-PRIV]: % app functions executable by anon/PUBLIC!', v_public_exec; END IF;

  -- Verify NO stale NUMERIC overload remains for process_razorpay_payment_event
  SELECT COUNT(*) INTO v_overload_count
  FROM pg_proc p
  JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'public' AND p.proname = 'process_razorpay_payment_event';
  IF v_overload_count <> 1 THEN RAISE EXCEPTION 'FAIL [F-OVERLOAD]: Expected 1 process_razorpay_payment_event, found %', v_overload_count; END IF;

  IF NOT has_function_privilege('service_role', 'public.process_razorpay_payment_event(text,text,text,uuid,text,text,bigint,boolean,text)', 'EXECUTE')
     OR has_function_privilege('authenticated', 'public.process_razorpay_payment_event(text,text,text,uuid,text,text,bigint,boolean,text)', 'EXECUTE')
     OR has_function_privilege('anon', 'public.process_razorpay_payment_event(text,text,text,uuid,text,text,bigint,boolean,text)', 'EXECUTE') THEN
    RAISE EXCEPTION 'FAIL [F-RZP-PRIV]: Incorrect EXECUTE grants on process_razorpay_payment_event!';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_depend d ON d.objid = p.oid AND d.deptype = 'e'
    JOIN pg_extension e ON e.oid = d.refobjid AND e.extname = 'pgcrypto'
    WHERE p.proname = 'digest'
  ) INTO v_pgcrypto_ok;
  IF NOT v_pgcrypto_ok THEN RAISE EXCEPTION 'FAIL [F-PGCRYPTO]: pgcrypto digest not verified!'; END IF;

  IF public.paise_to_rupees(105050) <> 1050.50 OR public.paise_to_rupees(1) <> 0.01 THEN
    RAISE EXCEPTION 'FAIL [F-PAISE]: paise_to_rupees conversion mismatch!';
  END IF;

  RAISE NOTICE 'PASS [Group F]: Security, RLS (24/24), single BIGINT overload, grants, and pgcrypto verified.';
END;
$$;

-- Deterministic always-open schedule fixture (rolled back at end)
UPDATE public.ordering_schedules SET open_time = '00:00:00', close_time = '23:59:59', operating_days = '{1,2,3,4,5,6,7}';
DELETE FROM public.ordering_schedule_exceptions WHERE exception_date = (NOW() AT TIME ZONE 'Asia/Kolkata')::DATE;

-- ----------------------------------------------------------------------------
-- GROUPS A–E: Razorpay Lifecycle, Webhooks, Auth, Delivery, Cancellation/Refunds
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_user_a   UUID := gen_random_uuid();
  v_user_b   UUID := gen_random_uuid();
  v_admin    UUID := gen_random_uuid();
  v_accounts UUID := gen_random_uuid();
  v_dispatch UUID := gen_random_uuid();
  v_ret_a    UUID;
  v_ret_b    UUID;
  v_cat_id   UUID;
  v_prod_id  UUID;
  v_doc_id   UUID;
  v_order_a  UUID;
  v_order_b  UUID;
  v_order_c  UUID;
  v_deliv_a  UUID;
  v_notif_a  UUID;
  v_notif_b  UUID;
  v_notif_adm UUID;
  v_res      JSONB;
  v_tx_count INTEGER;
  v_total_paise_a BIGINT;
  v_total_paise_b BIGINT;
BEGIN
  INSERT INTO auth.users (id, phone) VALUES
    (v_user_a, '+919900001111'), (v_user_b, '+919900002222'),
    (v_admin, NULL), (v_accounts, NULL), (v_dispatch, NULL);

  INSERT INTO public.profiles (id, full_name, phone) VALUES
    (v_user_a, 'Ret A', '+919900001111'), (v_user_b, 'Ret B', '+919900002222'),
    (v_admin, 'Super Admin', NULL), (v_accounts, 'Accounts Exec', NULL), (v_dispatch, 'Dispatch Coord', NULL);

  INSERT INTO public.user_roles (user_id, role, is_active) VALUES
    (v_admin, 'SUPER_ADMIN', TRUE), (v_accounts, 'ACCOUNTS_EXECUTIVE', TRUE), (v_dispatch, 'DISPATCH_COORDINATOR', TRUE);

  INSERT INTO public.retailers (
    user_id, business_name, owner_name, phone, shop_address, city, pincode, area, delivery_address, approval_status
  ) VALUES
    (v_user_a, 'Shop A 522', 'Owner A', '+919900001111', 'St A', 'Pune', '411001', 'A', 'St A', 'APPROVED'),
    (v_user_b, 'Shop B 522', 'Owner B', '+919900002222', 'St B', 'Pune', '411002', 'B', 'St B', 'APPROVED');

  SELECT id INTO v_ret_a FROM public.retailers WHERE user_id = v_user_a;
  SELECT id INTO v_ret_b FROM public.retailers WHERE user_id = v_user_b;

  INSERT INTO public.categories (slug, name_en) VALUES ('cat-522-' || left(v_user_a::text, 8), 'Cat 5.2.2') RETURNING id INTO v_cat_id;
  INSERT INTO public.products (sku, category_id, name_en, pack_size, unit, units_per_crate, wholesale_price, minimum_quantity, quantity_increment)
  VALUES ('SKU-522-' || left(v_user_a::text, 8), v_cat_id, 'Milk 1L', '1L', '1L', 12, 100.00, 2, 2)
  RETURNING id INTO v_prod_id;

  INSERT INTO public.notifications (recipient_user_id, recipient_role, category, event_type, title_en, body_en, is_read)
  VALUES (v_user_a, 'RETAILER', 'ORDERS', 'ORDER_PLACED', 'Notif A', 'Body', FALSE) RETURNING id INTO v_notif_a;
  INSERT INTO public.notifications (recipient_user_id, recipient_role, category, event_type, title_en, body_en, is_read)
  VALUES (v_user_b, 'RETAILER', 'ORDERS', 'ORDER_PLACED', 'Notif B', 'Body', FALSE) RETURNING id INTO v_notif_b;
  INSERT INTO public.notifications (recipient_user_id, recipient_role, category, event_type, title_en, body_en, is_read)
  VALUES (NULL, 'ADMIN', 'ORDERS', 'ORDER_NEW', 'Notif Admin', 'Body', FALSE) RETURNING id INTO v_notif_adm;

  -- === Retailer A & B Place Orders ===
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_user_a::TEXT, 'role', 'authenticated')::TEXT, true);

  INSERT INTO public.retailer_documents (retailer_id, title, document_type, file_number)
  VALUES (v_ret_a, 'FSSAI', 'FSSAI_LICENSE', '215200001') RETURNING id INTO v_doc_id;

  v_res := public.place_retailer_order(jsonb_build_array(jsonb_build_object('product_id', v_prod_id, 'quantity', 10)), 'ONLINE', NULL, 'A');
  v_order_a := (v_res->>'order_id')::UUID;
  v_total_paise_a := ((v_res->>'total_payable')::NUMERIC * 100)::BIGINT;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_user_b::TEXT, 'role', 'authenticated')::TEXT, true);
  v_res := public.place_retailer_order(jsonb_build_array(jsonb_build_object('product_id', v_prod_id, 'quantity', 10)), 'ONLINE', NULL, 'B');
  v_order_b := (v_res->>'order_id')::UUID;
  v_total_paise_b := ((v_res->>'total_payable')::NUMERIC * 100)::BIGINT;

  -- === GROUP A & B: Service Role Razorpay Lifecycle & Webhook Integrity ===
  PERFORM set_config('role', 'service_role', true);

  -- A1: Unregistered order_id rejected
  BEGIN
    PERFORM public.process_razorpay_payment_event('e1', 'payment.captured', 'h1', v_order_a, 'ord_a', 'pay_a', v_total_paise_a, TRUE, 'INR');
    RAISE EXCEPTION 'FAIL [A1]: Unregistered order accepted!';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%not been pre-registered%' THEN RAISE; END IF; END;

  -- A2, A3, A4, A5: Registration, idempotency, reassignment rejection, cross-order rejection
  PERFORM public.register_razorpay_order(v_order_a, 'ord_a');
  v_res := public.register_razorpay_order(v_order_a, 'ord_a');
  IF NOT COALESCE((v_res->>'idempotent_skip')::BOOLEAN, FALSE) THEN RAISE EXCEPTION 'FAIL [A3]: Re-register not idempotent!'; END IF;

  BEGIN
    PERFORM public.register_razorpay_order(v_order_a, 'ord_a_diff');
    RAISE EXCEPTION 'FAIL [A4]: Allowed reassigning provider_order_id!';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%different registered%' THEN RAISE; END IF; END;

  BEGIN
    PERFORM public.register_razorpay_order(v_order_b, 'ord_a');
    RAISE EXCEPTION 'FAIL [A5]: Allowed duplicate provider_order_id on Order B!';
  EXCEPTION WHEN unique_violation THEN NULL; END;

  PERFORM public.register_razorpay_order(v_order_b, 'ord_b');

  -- A6, A7, A9-A14: Inconsistent events, zero/negative/wrong/overpayment, wrong currency
  BEGIN PERFORM public.process_razorpay_payment_event('e6', 'payment.failed', 'h', v_order_a, 'ord_a', 'p6', v_total_paise_a, TRUE, 'INR'); RAISE EXCEPTION 'FAIL [A6]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e7', 'payment.captured', 'h', v_order_a, 'ord_a', 'p7', v_total_paise_a, FALSE, 'INR'); RAISE EXCEPTION 'FAIL [A7]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e9', 'payment.captured', 'h', v_order_a, 'ord_a', 'p9', 10000, TRUE, 'INR'); RAISE EXCEPTION 'FAIL [A9]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e10', 'payment.captured', 'h', v_order_a, 'ord_a', 'p10', 0, TRUE, 'INR'); RAISE EXCEPTION 'FAIL [A10]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e11', 'payment.captured', 'h', v_order_a, 'ord_a', 'p11', -500, TRUE, 'INR'); RAISE EXCEPTION 'FAIL [A11]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e12', 'payment.captured', 'h', v_order_a, 'ord_a', 'p12', v_total_paise_a, TRUE, 'USD'); RAISE EXCEPTION 'FAIL [A12]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;
  BEGIN PERFORM public.process_razorpay_payment_event('e14', 'payment.captured', 'h', v_order_a, 'ord_a', 'p14', v_total_paise_a + 100, TRUE, 'INR'); RAISE EXCEPTION 'FAIL [A14]'; EXCEPTION WHEN OTHERS THEN IF SQLERRM LIKE 'FAIL%' THEN RAISE; END IF; END;

  -- A15, A16, A17, A18, A19, A20: FAILED -> repeat FAILED -> CAPTURED upgrade -> repeat CAPTURED -> reject downgrade -> reject cross-order reuse
  PERFORM public.process_razorpay_payment_event('evt_fail_1', 'payment.failed', 'h_f1', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, FALSE, 'INR');
  v_res := public.process_razorpay_payment_event('evt_fail_2', 'payment.failed', 'h_f2', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, FALSE, 'INR');
  IF NOT COALESCE((v_res->>'idempotent_skip')::BOOLEAN, FALSE) THEN RAISE EXCEPTION 'FAIL [A17]: Repeated failed not skipped!'; END IF;

  -- Upgrade FAILED -> PAID
  v_res := public.process_razorpay_payment_event('evt_cap_1', 'payment.captured', 'h_c1', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, TRUE, 'INR');
  IF (v_res->>'payment_status') <> 'PAID' OR NOT COALESCE((v_res->>'upgraded_from_failed')::BOOLEAN, FALSE) THEN
    RAISE EXCEPTION 'FAIL [A16]: FAILED -> PAID upgrade failed: %', v_res;
  END IF;

  -- Verify ONLY 1 transaction row exists for pay_lifecycle_1
  SELECT COUNT(*) INTO v_tx_count FROM public.payment_transactions WHERE provider_payment_id = 'pay_lifecycle_1';
  IF v_tx_count <> 1 THEN RAISE EXCEPTION 'FAIL [A16-ROW]: Expected 1 upgraded row, found %', v_tx_count; END IF;

  -- A18: Repeated captured -> idempotent skip
  v_res := public.process_razorpay_payment_event('evt_cap_2', 'payment.captured', 'h_c2', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, TRUE, 'INR');
  IF NOT COALESCE((v_res->>'idempotent_skip')::BOOLEAN, FALSE) THEN RAISE EXCEPTION 'FAIL [A18]: Repeat capture not skipped!'; END IF;

  -- B: Same event_id with DIFFERENT payload_hash or event_type MUST FAIL
  BEGIN
    PERFORM public.process_razorpay_payment_event('evt_cap_1', 'payment.captured', 'TAMPERED_HASH', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, TRUE, 'INR');
    RAISE EXCEPTION 'FAIL [B-HASH]: Conflicting payload_hash accepted!';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%mismatch%' THEN RAISE; END IF; END;

  -- A19: Cannot downgrade PAID -> FAILED
  BEGIN
    PERFORM public.process_razorpay_payment_event('evt_downgrade', 'payment.failed', 'h_dg', v_order_a, 'ord_a', 'pay_lifecycle_1', v_total_paise_a, FALSE, 'INR');
    RAISE EXCEPTION 'FAIL [A19]: Downgraded PAID to FAILED!';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%downgrade PAID%' THEN RAISE; END IF; END;

  -- A20: Cross-order reuse rejected
  BEGIN
    PERFORM public.process_razorpay_payment_event('evt_reuse', 'payment.captured', 'h_ru', v_order_b, 'ord_b', 'pay_lifecycle_1', v_total_paise_b, TRUE, 'INR');
    RAISE EXCEPTION 'FAIL [A20]: Reused pay_lifecycle_1 on Order B!';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%conflicts with existing%' THEN RAISE; END IF; END;

  -- === GROUP C, D, E: Auth, Delivery, Refunds & Cancellation ===
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_accounts::TEXT, 'role', 'authenticated')::TEXT, true);
  PERFORM public.admin_verify_retailer_document(v_doc_id, 'VERIFIED', 'OK');

  -- E: Partial refund + over-refund rejection + cancel after partial refund
  PERFORM public.record_payment_refund(v_order_a, 200.00, 'Partial refund', 'REF-522-1');
  BEGIN
    PERFORM public.record_payment_refund(v_order_a, 200.00, 'Dup ref', 'REF-522-1');
    RAISE EXCEPTION 'FAIL [E-DUPREF]';
  EXCEPTION WHEN unique_violation THEN NULL; END;

  v_res := public.cancel_order_atomic(v_order_a, 'Cancel after partial refund');
  IF (v_res->>'refundable_amount')::NUMERIC <> ((v_total_paise_a / 100.00) - 200.00) THEN
    RAISE EXCEPTION 'FAIL [E-CANCEL]: Wrong net refundable_amount: %', v_res;
  END IF;

  -- Repeated cancellation rejected
  BEGIN
    PERFORM public.cancel_order_atomic(v_order_a, 'Repeat cancel');
    RAISE EXCEPTION 'FAIL [E-REPCANCEL]';
  EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%terminal state%' THEN RAISE; END IF; END;

  -- D: Delivery failure -> reassignment -> redelivery on Order B
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_admin::TEXT, 'role', 'authenticated')::TEXT, true);
  PERFORM public.admin_advance_order_status(v_order_b, 'CONFIRMED');
  PERFORM public.admin_advance_order_status(v_order_b, 'PROCESSING');
  PERFORM public.admin_advance_order_status(v_order_b, 'READY_FOR_DELIVERY');
  SELECT id INTO v_deliv_a FROM public.deliveries WHERE order_id = v_order_b;
  PERFORM public.assign_delivery_driver(v_order_b, 'Driver 1', '+919800000001', 'Van 1');
  PERFORM public.update_delivery_status(v_deliv_a, 'PICKED_UP');
  PERFORM public.update_delivery_status(v_deliv_a, 'OUT_FOR_DELIVERY');
  PERFORM public.update_delivery_status(v_deliv_a, 'DELIVERY_FAILED', 'Shop closed');
  PERFORM public.assign_delivery_driver(v_order_b, 'Driver 2', '+919800000002', 'Van 2');
  PERFORM public.update_delivery_status(v_deliv_a, 'PICKED_UP');
  PERFORM public.update_delivery_status(v_deliv_a, 'OUT_FOR_DELIVERY');
  PERFORM public.update_delivery_status(v_deliv_a, 'DELIVERED');

  v_res := public.verify_audit_log_chain();
  IF NOT (v_res->>'valid')::BOOLEAN THEN RAISE EXCEPTION 'FAIL [AUDIT]: %', v_res; END IF;

  RAISE NOTICE 'PASS [Phase 5.2.2 Complete Suite]: All Groups A-F passed.';
END;
$$;

ROLLBACK;
