# YOG MILK — Stage 6.1 Security Closure Report (`STAGE_6_1_SECURITY_CLOSURE_REPORT.md`)
*Date: 1 December 2026 | Target Cloud Project: `yog-milk-development` (`vnojbpbldezaxiszzgpc`)*

---

## 1. Documentation & Migration Closure
- **Comment Update Only:** Updated line 15 of `supabase/migrations/20261201001500_business_settings_audit_trigger.sql` to record that it was applied and verified on `yog-milk-development` (`vnojbpbldezaxiszzgpc`) on `2026-12-01` (zero SQL logic modified).
- **New Migration Applied:** `supabase/migrations/20261201001600_business_settings_select_hardening.sql`
  - Executed via `npx --yes supabase@latest db push --remote --yes` → **Exit Code `0`** (`16/16` migrations applied).
  - Replaces `business_settings_select_authenticated` with `business_settings_select_admin_only` (`USING (public.is_admin_staff())`).
  - Preserves `business_settings_update_super_admin` (`SUPER_ADMIN` only).

---

## 2. Public Information RPC (`public.get_public_business_info()`)
Based on direct inspection of `yog_milk_retailer/lib` (`cart_controller.dart`, `cart_screen.dart`, `checkout_screen.dart`, `invoice_repository.dart`, `business_info_screen.dart`):
- **Exposed Fields (9 approved):** `firm_name`, `legal_entity_name`, `fssai_license_number`, `invoice_subtitle`, `invoice_return_memo`, `default_delivery_slot`, `delivery_fee`, `free_delivery_threshold`, `strict_non_gst_compliance`.
- **Omitted Internal Fields:** `central_hub_address`, `operational_phone`, `escalation_email`, `dawn_cutoff_buffer_minutes`, `cod_max_order_amount`, `updated_by`, `updated_at`, `id`.
- **Live Metadata & Privileges (Verified on `vnojbpbldezaxiszzgpc`):**
  - Owner: `postgres`, `SECURITY DEFINER`, `search_path=""`.
  - `EXECUTE`: revoked from `public` (`false`) and `anon` (`false`); granted to `authenticated` (`true`).

---

## 3. Seven-Role & Inactive-Admin Verification (`BEGIN; ... ROLLBACK;`)
Executed via `stage_6_1_closure_test.sql` (`Exit Code: 0`):

| Role / Context | Direct `business_settings` SELECT | Direct `business_settings` UPDATE | `get_public_business_info()` |
|---|---|---|---|
| `anon` | **Rejected** (permission denied) | **Rejected** | **Rejected** (permission denied) |
| Authenticated Retailer | **Blocked** (`0` rows) | **Blocked** (`0` rows) | **Allowed** (9 public fields) |
| Inactive `SUPER_ADMIN` (`is_active = FALSE`) | **Blocked** (`0` rows) | **Blocked** (`0` rows) | Allowed (`auth.uid() IS NOT NULL`) |
| `ACCOUNTS_EXECUTIVE` (active) | **Allowed** (`1` row) | **Blocked** (`0` rows) | Allowed |
| `DISPATCH_COORDINATOR` (active) | **Allowed** (`1` row) | **Blocked** (`0` rows) | Allowed |
| `WAREHOUSE_SUPERVISOR` (active) | **Allowed** (`1` row) | **Blocked** (`0` rows) | Allowed |
| `SUPER_ADMIN` (active) | **Allowed** (`1` row) | **Allowed** + audit trigger fired | Allowed |
| `service_role` | **Allowed** (`1` row) | **Allowed** | Allowed |

---

## 4. Final Assessment
**PASS** — Stage 6.1 security closure is complete and verified on `yog-milk-development` (`vnojbpbldezaxiszzgpc`).
