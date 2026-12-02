"use client";

import { useCallback, useEffect, useState } from "react";
import {
  X,
  FileText,
  CheckCircle2,
  AlertCircle,
  RefreshCw,
  ExternalLink,
  Download,
  ShieldCheck,
  XCircle,
  Eye,
} from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { RetailerDocument } from "@/lib/contracts/retailer";

export type DocumentModalMode = "preview" | "verify" | "reject";

interface RetailerDocumentModalProps {
  document: RetailerDocument;
  retailerBusinessName: string;
  isOpen: boolean;
  initialMode?: DocumentModalMode;
  canManage: boolean;
  onClose: () => void;
  onGetSignedUrl: (storagePath: string) => Promise<string>;
  onVerifyDocument: (
    documentId: string,
    status: "VERIFIED" | "REJECTED",
    notes?: string
  ) => Promise<void>;
}

function getFileKind(storagePath?: string | null): "image" | "pdf" | "other" {
  if (!storagePath) return "other";
  const clean = storagePath.split("?")[0].toLowerCase();
  if (/\.(png|jpe?g|webp)$/.test(clean)) return "image";
  if (/\.pdf$/.test(clean)) return "pdf";
  return "other";
}

function formatDate(iso?: string): string {
  if (!iso) return "—";
  const parsed = new Date(iso);
  if (Number.isNaN(parsed.getTime())) return iso;
  return parsed.toLocaleString("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: true,
  });
}

export function RetailerDocumentModal({
  document: doc,
  retailerBusinessName,
  isOpen,
  initialMode = "preview",
  canManage,
  onClose,
  onGetSignedUrl,
  onVerifyDocument,
}: RetailerDocumentModalProps) {
  const [mode, setMode] = useState<DocumentModalMode>(initialMode);
  const [signedUrl, setSignedUrl] = useState<string | null>(null);
  const [isLoadingUrl, setIsLoadingUrl] = useState(false);
  const [urlError, setUrlError] = useState<string | null>(null);
  const [previewRenderError, setPreviewRenderError] = useState(false);

  const [notes, setNotes] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);

  const fetchSignedUrl = useCallback(async () => {
    if (!canManage) return;
    if (!doc.storagePath || !doc.storagePath.trim()) {
      setSignedUrl(null);
      setUrlError(
        "No private storage path is attached to this document record."
      );
      return;
    }

    setIsLoadingUrl(true);
    setUrlError(null);
    setPreviewRenderError(false);

    try {
      const freshUrl = await onGetSignedUrl(doc.storagePath);
      setSignedUrl(freshUrl);
    } catch (err) {
      setSignedUrl(null);
      setUrlError(
        err instanceof Error
          ? err.message
          : "Unable to generate a secure preview link for this document."
      );
    } finally {
      setIsLoadingUrl(false);
    }
  }, [canManage, doc.storagePath, onGetSignedUrl]);

  useEffect(() => {
    if (isOpen) {
      setMode(initialMode);
      setNotes("");
      setActionError(null);
      setSignedUrl(null);
      setUrlError(null);
      setPreviewRenderError(false);
      void fetchSignedUrl();
    } else {
      // Never retain signed URLs after modal closes
      setSignedUrl(null);
    }
  }, [isOpen, initialMode, fetchSignedUrl]);

  if (!isOpen) return null;

  const fileKind = getFileKind(doc.storagePath);
  const isPending = doc.status === "PENDING_REVIEW";

  const handleConfirmVerify = async () => {
    if (!canManage || isSubmitting) return;
    setActionError(null);
    setIsSubmitting(true);
    try {
      await onVerifyDocument(doc.id, "VERIFIED", notes.trim() || undefined);
      onClose();
    } catch (err) {
      setActionError(
        err instanceof Error ? err.message : "Failed to verify document."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleConfirmReject = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canManage || isSubmitting) return;

    const trimmed = notes.trim();
    if (trimmed.length < 5) {
      setActionError(
        "Please enter a meaningful rejection reason (at least 5 characters)."
      );
      return;
    }

    setActionError(null);
    setIsSubmitting(true);
    try {
      await onVerifyDocument(doc.id, "REJECTED", trimmed);
      onClose();
    } catch (err) {
      setActionError(
        err instanceof Error ? err.message : "Failed to reject document."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/40 backdrop-blur-xs">
      <div className="w-full max-w-3xl bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden flex flex-col max-h-[92vh] animate-in fade-in zoom-in-95">
        {/* Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-start justify-between gap-4">
          <div className="flex items-start gap-2.5">
            <FileText className="h-5 w-5 text-primary shrink-0 mt-0.5" />
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h3 className="font-serif text-base font-bold text-primary">
                  {doc.title}
                </h3>
                <Badge
                  variant={
                    doc.status === "VERIFIED"
                      ? "delivered"
                      : doc.status === "PENDING_REVIEW"
                      ? "pending"
                      : "outline"
                  }
                  showDot
                >
                  {doc.status}
                </Badge>
              </div>
              <p className="text-xs text-muted-foreground mt-0.5">
                {retailerBusinessName} • {doc.documentType}
                {doc.fileNumber ? ` • Ref: ${doc.fileNumber}` : ""}
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            disabled={isSubmitting}
            className="p-1 rounded-lg text-muted-foreground hover:text-dairy-dark disabled:opacity-50"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Body */}
        <div className="p-6 overflow-y-auto space-y-4 flex-1">
          {/* Metadata strip */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 text-xs p-3.5 rounded-xl bg-dairy-surface-low/60 border border-dairy-subtle">
            <div>
              <span className="text-[10px] font-bold uppercase text-muted-foreground block">
                Submitted On
              </span>
              <span className="font-medium text-dairy-dark">
                {formatDate(doc.createdAt)}
              </span>
            </div>
            <div>
              <span className="text-[10px] font-bold uppercase text-muted-foreground block">
                Verified / Reviewed On
              </span>
              <span className="font-medium text-dairy-dark">
                {formatDate(doc.verifiedAt)}
              </span>
            </div>
            <div>
              <span className="text-[10px] font-bold uppercase text-muted-foreground block">
                Storage Access
              </span>
              <span className="font-mono text-[11px] text-primary">
                Private Signed URL (300s)
              </span>
            </div>
          </div>

          {actionError && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{actionError}</span>
            </div>
          )}

          {/* Private Preview Panel */}
          <div className="rounded-xl border border-dairy-subtle bg-dairy-surface-low/40 overflow-hidden">
            <div className="px-4 py-2.5 bg-dairy-surface-low border-b border-dairy-subtle flex items-center justify-between text-xs">
              <span className="font-bold text-dairy-dark flex items-center gap-1.5">
                <Eye className="h-3.5 w-3.5 text-primary" />
                <span>Private Document Preview</span>
              </span>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => void fetchSignedUrl()}
                  disabled={isLoadingUrl}
                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-white border border-dairy-subtle text-[11px] font-semibold text-primary hover:bg-dairy-surface-low disabled:opacity-50"
                >
                  <RefreshCw
                    className={`h-3 w-3 ${isLoadingUrl ? "animate-spin" : ""}`}
                  />
                  <span>Refresh Link</span>
                </button>
                {signedUrl && (
                  <a
                    href={signedUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1 px-2.5 py-1 rounded-lg bg-white border border-dairy-subtle text-[11px] font-semibold text-dairy-dark hover:bg-dairy-surface-low"
                  >
                    <ExternalLink className="h-3 w-3" />
                    <span>Open</span>
                  </a>
                )}
              </div>
            </div>

            <div className="p-4 min-h-[240px] flex items-center justify-center bg-white">
              {isLoadingUrl ? (
                <div className="text-center space-y-2 text-xs text-muted-foreground">
                  <RefreshCw className="h-6 w-6 animate-spin mx-auto text-primary" />
                  <p>Generating short-lived signed URL...</p>
                </div>
              ) : urlError || previewRenderError ? (
                <div className="text-center space-y-3 max-w-md text-xs">
                  <AlertCircle className="h-7 w-7 text-rose-600 mx-auto" />
                  <p className="font-semibold text-rose-800">
                    {urlError ||
                      "This signed preview link may have expired or the file could not be rendered."}
                  </p>
                  <button
                    type="button"
                    onClick={() => void fetchSignedUrl()}
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-primary text-white font-bold hover:bg-primary-container"
                  >
                    <RefreshCw className="h-3.5 w-3.5" />
                    <span>Regenerate Signed URL</span>
                  </button>
                </div>
              ) : !signedUrl ? (
                <p className="text-xs text-muted-foreground">
                  Document preview is unavailable.
                </p>
              ) : fileKind === "image" ? (
                // eslint-disable-next-line @next/next/no-img-element
                <img
                  src={signedUrl}
                  alt={doc.title}
                  onError={() => setPreviewRenderError(true)}
                  className="max-h-[380px] w-auto rounded-lg border border-dairy-subtle object-contain"
                />
              ) : fileKind === "pdf" ? (
                <iframe
                  src={signedUrl}
                  title={doc.title}
                  onError={() => setPreviewRenderError(true)}
                  className="w-full h-[380px] rounded-lg border border-dairy-subtle"
                />
              ) : (
                <div className="text-center space-y-3 text-xs">
                  <FileText className="h-8 w-8 text-primary mx-auto" />
                  <p className="text-muted-foreground">
                    Inline preview is not available for this file format.
                  </p>
                  <a
                    href={signedUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-primary text-white font-bold hover:bg-primary-container"
                  >
                    <Download className="h-4 w-4" />
                    <span>Download Document</span>
                  </a>
                </div>
              )}
            </div>
          </div>

          {/* Verification / Rejection Action Panels (Authorized Roles Only) */}
          {canManage && isPending && mode === "verify" && (
            <div className="p-4 rounded-xl border border-emerald-200 bg-emerald-50/60 space-y-3 text-xs">
              <div className="flex items-start gap-2">
                <ShieldCheck className="h-4 w-4 text-emerald-700 shrink-0 mt-0.5" />
                <div>
                  <p className="font-bold text-emerald-950">
                    Confirm Document Verification
                  </p>
                  <p className="text-emerald-800 mt-0.5">
                    This will mark <strong>{doc.title}</strong> as{" "}
                    <strong>VERIFIED</strong> and record the review in the
                    Retailer Timeline and Audit Log.
                  </p>
                </div>
              </div>
              <div>
                <label className="block text-[11px] font-bold text-emerald-950 mb-1">
                  Verification Notes (Optional)
                </label>
                <input
                  type="text"
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  placeholder="e.g. FSSAI registration number matched with portal"
                  className="w-full text-xs rounded-xl px-3 py-2 bg-white border border-emerald-200 outline-none focus:border-emerald-500"
                />
              </div>
              <div className="flex items-center justify-end gap-2">
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => {
                    setActionError(null);
                    setMode("preview");
                  }}
                  className="px-3 py-1.5 rounded-lg border border-dairy-subtle bg-white text-dairy-dark font-semibold disabled:opacity-50"
                >
                  Back
                </button>
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => void handleConfirmVerify()}
                  className="inline-flex items-center gap-1.5 px-4 py-1.5 rounded-lg bg-emerald-600 hover:bg-emerald-700 text-white font-bold disabled:opacity-50"
                >
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  <span>
                    {isSubmitting ? "Verifying..." : "Confirm Verify"}
                  </span>
                </button>
              </div>
            </div>
          )}

          {canManage && isPending && mode === "reject" && (
            <form
              onSubmit={handleConfirmReject}
              className="p-4 rounded-xl border border-rose-200 bg-rose-50/60 space-y-3 text-xs"
            >
              <div className="flex items-start gap-2">
                <XCircle className="h-4 w-4 text-rose-700 shrink-0 mt-0.5" />
                <div>
                  <p className="font-bold text-rose-950">
                    Reject Submitted Document
                  </p>
                  <p className="text-rose-800 mt-0.5">
                    Provide a clear rejection reason. This note is recorded in
                    the Retailer Timeline and Audit Log.
                  </p>
                </div>
              </div>
              <div>
                <label className="block text-[11px] font-bold text-rose-950 mb-1">
                  Rejection Reason <span className="text-rose-600">*</span>
                </label>
                <textarea
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  required
                  rows={2}
                  placeholder="e.g. Uploaded image is blurry and FSSAI expiry date is unreadable."
                  className="w-full text-xs rounded-xl p-2.5 bg-white border border-rose-200 outline-none focus:border-rose-500"
                />
              </div>
              <div className="flex items-center justify-end gap-2">
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => {
                    setActionError(null);
                    setMode("preview");
                  }}
                  className="px-3 py-1.5 rounded-lg border border-dairy-subtle bg-white text-dairy-dark font-semibold disabled:opacity-50"
                >
                  Back
                </button>
                <button
                  type="submit"
                  disabled={isSubmitting}
                  className="inline-flex items-center gap-1.5 px-4 py-1.5 rounded-lg bg-rose-600 hover:bg-rose-700 text-white font-bold disabled:opacity-50"
                >
                  <XCircle className="h-3.5 w-3.5" />
                  <span>
                    {isSubmitting ? "Rejecting..." : "Confirm Rejection"}
                  </span>
                </button>
              </div>
            </form>
          )}
        </div>

        {/* Footer */}
        <div className="px-6 py-3.5 bg-dairy-surface-low border-t border-dairy-subtle flex flex-wrap items-center justify-between gap-3">
          <div className="text-[11px] text-muted-foreground">
            {!isPending
              ? `Document status is ${doc.status}.`
              : canManage
              ? "Review the document above before verifying or rejecting."
              : "Read-only access."}
          </div>

          <div className="flex items-center gap-2">
            {canManage && isPending && mode === "preview" && (
              <>
                <button
                  type="button"
                  onClick={() => {
                    setActionError(null);
                    setMode("reject");
                  }}
                  className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl border border-rose-200 text-rose-700 hover:bg-rose-50 text-xs font-bold"
                >
                  <XCircle className="h-4 w-4" />
                  <span>Reject</span>
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setActionError(null);
                    setMode("verify");
                  }}
                  className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold shadow-xs"
                >
                  <CheckCircle2 className="h-4 w-4" />
                  <span>Verify Document</span>
                </button>
              </>
            )}

            <button
              type="button"
              onClick={onClose}
              disabled={isSubmitting}
              className="px-4 py-2 rounded-xl border border-dairy-subtle bg-white text-xs font-semibold text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-50"
            >
              Close
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
