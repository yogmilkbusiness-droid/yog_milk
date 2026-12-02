-- ============================================================================
-- YOG MILK — Migration 05: Hardened Supabase Storage Buckets & Policies
-- ============================================================================
-- Enforces private buckets for KYC documents, invoices, and payment receipts,
-- 5 MB file size limit, and strict MIME type allowlists.
-- ============================================================================

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  ('product-images', 'product-images', TRUE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('retailer-documents', 'retailer-documents', FALSE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('invoices', 'invoices', FALSE, 5242880, ARRAY['application/pdf']),
  ('payment-receipts', 'payment-receipts', FALSE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Product Images: Public Read, Admin Write/Update/Delete
CREATE POLICY "product_images_public_read"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'product-images');

CREATE POLICY "product_images_admin_write"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'product-images' AND public.is_admin_staff());

CREATE POLICY "product_images_admin_delete"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (bucket_id = 'product-images' AND public.is_admin_staff());

-- Retailer Documents: Private — strictly <retailer_id>/<filename> or Admin
CREATE POLICY "retailer_docs_read_own_or_admin"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'retailer-documents'
    AND (
      (storage.foldername(name))[1] = public.current_retailer_id()::TEXT
      OR public.is_admin_staff()
    )
  );

CREATE POLICY "retailer_docs_upload_own_or_admin"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'retailer-documents'
    AND name !~ '\.\.'
    AND (
      (storage.foldername(name))[1] = public.current_retailer_id()::TEXT
      OR public.is_admin_staff()
    )
  );

-- Invoices: Private — strictly <retailer_id>/<filename> or Admin Read (Service Role writes PDFs)
CREATE POLICY "invoices_read_own_or_admin"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'invoices'
    AND (
      (storage.foldername(name))[1] = public.current_retailer_id()::TEXT
      OR public.is_admin_staff()
    )
  );

-- Payment Receipts: Private — Accounts/Super Admin Only
CREATE POLICY "payment_receipts_admin_all"
  ON storage.objects FOR ALL
  TO authenticated
  USING (
    bucket_id = 'payment-receipts'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[])
  )
  WITH CHECK (
    bucket_id = 'payment-receipts'
    AND public.has_admin_role(ARRAY['SUPER_ADMIN', 'ACCOUNTS_EXECUTIVE']::public.admin_role[])
  );
