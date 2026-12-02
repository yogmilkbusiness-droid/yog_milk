# YOG MILK — Owner Information & Credentials Required (`OWNER_INFORMATION_REQUIRED.md`)
*Date: 1 December 2026 | Do NOT Invent Legal, Business, or Secret Values*

---

## 1. Business Settings (`public.business_settings` — Currently `PENDING_CONFIGURATION`)
Please provide verified values for:
1. **Legal Entity / Firm Name** (for Non-GST Commercial Invoices)
2. **FSSAI Registration / License Number**
3. **Dairy Plant / Central Hub Address**
4. **Operational Support Phone Number**
5. **Escalation / Support Email Address**
6. **Ordering Hours & Days Confirmation** (currently `07:00 – 17:00 IST`, Mon–Sat)
7. **Delivery Fee & Free Delivery Threshold** (currently `₹50.00`, free at `₹3,000.00`)
8. **COD Maximum Order Cap** (currently `₹10,000.00`)
9. **Cancelled Paid Order Refund Policy** (manual admin refund via `record_payment_refund()` vs automatic Razorpay API refund)

---

## 2. Third-Party Provider Accounts & Server-Only Secrets (Enter via Supabase Dashboard / CLI Secrets — NEVER in Chat)
1. **Supabase Cloud (`yog-milk-development`):** Project URL & Anon Key (for `.env.local` / `--dart-define`); Service Role Key (Edge Functions only).
2. **Razorpay (Test Mode first, then Live):** `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`.
3. **Firebase Cloud Messaging (FCM):** `google-services.json` (Android app) + `FIREBASE_SERVICE_ACCOUNT_JSON` (Edge Function secret).
4. **SMS / OTP Provider:** Confirm whether **MSG91** (`MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`) is used via Supabase Send SMS Hook, or if Supabase's built-in Twilio/MessageBird SMS provider will be configured.

---

## 3. Admin Authentication and Initial Administrator Provisioning

To provision the first `SUPER_ADMIN` securely without hardcoding credentials or enabling public admin signup, the owner must provide:

1. **Initial `SUPER_ADMIN` Email Address:** Official administrator email (used for Supabase Auth login and password recovery).
2. **Initial `SUPER_ADMIN` Full Name:** Recorded in `public.profiles.full_name` and audit logs.
3. **Initial Password Setup Method (Choose One — NEVER share plaintext passwords in chat):**
   - **Option A (Recommended):** Owner creates the user directly in Supabase Dashboard (**Authentication → Users → Add User**) and provides only the generated User UUID / email for SQL `profiles` + `user_roles` (`SUPER_ADMIN`) association.
   - **Option B:** Developer creates the user via Supabase Dashboard / Admin API using a temporary strong password delivered out-of-band, and the owner immediately changes it on first login.
4. **Admin Dashboard Production & Staging URLs:** Required for Supabase Auth `Site URL` and `Redirect URLs` allowlist (e.g., `http://localhost:3000/reset-password` for local dev, `https://admin.yogmilk.in/reset-password` for production) so password recovery links work securely.
5. **Custom SMTP Provider for Admin Emails (Recommended for Production):** Confirm SMTP credentials (e.g., Resend / Postmark / SES / Google Workspace SMTP) to configure in Supabase Dashboard → Authentication → SMTP Settings, avoiding Supabase's built-in development email rate limits for password resets and staff invites.
6. **Additional Initial Staff Accounts (Optional):** Names, emails, and roles (`DISPATCH_COORDINATOR`, `ACCOUNTS_EXECUTIVE`, `WAREHOUSE_SUPERVISOR`) if any non-`SUPER_ADMIN` staff should be invited at launch.
7. **Admin Role Permission Alignment Decisions (Gaps Identified Between UI & DB):**
   - **Retailer Approval & Document Verification:** Confirm whether `ACCOUNTS_EXECUTIVE` (current DB rule) or `DISPATCH_COORDINATOR` (current Admin UI mock) should hold `canManageRetailers`.
   - **Catalog & Schedule DB Tightening:** Confirm whether DB RLS on `products`, `categories`, and `ordering_schedules` should be tightened in a future migration to match the UI (`SUPER_ADMIN` + `WAREHOUSE_SUPERVISOR` for catalog; `SUPER_ADMIN` only for schedule).
   - **Warehouse Supervisor Delivery Access:** Confirm whether `WAREHOUSE_SUPERVISOR` should keep delivery RPC access (current DB rule) or be restricted to `DISPATCH_COORDINATOR` + `SUPER_ADMIN` (current Admin UI).
