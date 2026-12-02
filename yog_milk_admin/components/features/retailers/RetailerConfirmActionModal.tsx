"use client";

import { useState } from "react";
import {
  AlertTriangle,
  X,
  PauseCircle,
  PlayCircle,
  ShieldAlert,
  CheckCircle2,
} from "lucide-react";
import { Retailer, RetailerApprovalStatus } from "@/lib/contracts/retailer";

import { AlertCircle } from "lucide-react";

export type SensitiveActionType =
  | "SUSPEND"
  | "ACTIVATE"
  | "OVERRIDE_BLOCK"
  | "REJECT"
  | "DEACTIVATE";

interface RetailerConfirmActionModalProps {
  retailer: { id: string; businessName: string; accountCode: string };
  actionType: SensitiveActionType;
  isOpen: boolean;
  onClose: () => void;
  onConfirm: (reason: string) => void | Promise<void>;
  externalError?: string | null;
}

export function RetailerConfirmActionModal({
  retailer,
  actionType,
  isOpen,
  onClose,
  onConfirm,
  externalError,
}: RetailerConfirmActionModalProps) {
  const [reason, setReason] = useState<string>("");
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);

  if (!isOpen) return null;

  const isSuspend = actionType === "SUSPEND";
  const isActivate = actionType === "ACTIVATE";
  const isOverride = actionType === "OVERRIDE_BLOCK";
  const isReject = actionType === "REJECT";
  const isDeactivate = actionType === "DEACTIVATE";

  let title = "Confirm Action";
  let description = "Are you sure you want to proceed?";
  let buttonLabel = "Confirm Action";
  let buttonColor = "bg-primary hover:bg-primary-container";

  if (isSuspend || isDeactivate) {
    title = `${isDeactivate ? "Deactivate" : "Put Shop on Hold"}: ${retailer.businessName}`;
    description = "Putting this shop on hold pauses new orders and morning deliveries until activated again.";
    buttonLabel = isDeactivate ? "Confirm Deactivation" : "Put Shop on Hold";
    buttonColor = "bg-rose-600 hover:bg-rose-700";
  } else if (isReject) {
    title = `Reject Shop Application: ${retailer.businessName}`;
    description = "Rejecting this application marks the account as rejected with a clear reason.";
    buttonLabel = "Reject Application";
    buttonColor = "bg-rose-600 hover:bg-rose-700";
  } else if (isActivate) {
    title = `Activate Shop: ${retailer.businessName}`;
    description = "Activating this shop lets them order during open hours for morning deliveries.";
    buttonLabel = "Confirm Activation";
    buttonColor = "bg-emerald-600 hover:bg-emerald-700";
  } else if (isOverride) {
    title = `Allow New Order Temporarily: ${retailer.businessName}`;
    description = "This shop has an unpaid cash bill. Overriding allows checkout for today only.";
    buttonLabel = "Allow for Today";
    buttonColor = "bg-amber-600 hover:bg-amber-700";
  }

  const handleConfirm = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSubmitting) return;
    setLocalError(null);
    setIsSubmitting(true);
    try {
      await onConfirm(reason || "Action confirmed by Administrator");
      setReason("");
      onClose();
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to update retailer status."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/40 backdrop-blur-xs">
      <div className="w-full max-w-lg bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden animate-in fade-in zoom-in-95">
        {/* Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-start justify-between">
          <div className="flex items-center gap-2.5">
            <div className={`p-2 rounded-xl text-white ${isSuspend ? "bg-rose-600" : isActivate ? "bg-emerald-600" : "bg-amber-600"}`}>
              {isSuspend ? (
                <PauseCircle className="h-5 w-5" />
              ) : isActivate ? (
                <PlayCircle className="h-5 w-5" />
              ) : (
                <ShieldAlert className="h-5 w-5" />
              )}
            </div>
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                {title}
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                Target Outlet: <span className="font-semibold text-dairy-dark">{retailer.businessName}</span> ({retailer.accountCode})
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="p-1 rounded-lg text-muted-foreground hover:text-dairy-dark"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Form Body */}
        <form onSubmit={handleConfirm} className="p-6 space-y-4">
          <div className="p-3.5 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-xs text-dairy-dark leading-relaxed">
            {description}
          </div>

          {(isSuspend || isDeactivate || isReject) && (
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                {isReject ? "Reason for Rejection" : "Reason for Holding Account"}{" "}
                <span className="text-rose-500">*</span>
              </label>
              <select
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                required
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
              >
                <option value="">Select a reason...</option>
                {isReject ? (
                  <>
                    <option value="Outside current Pune/Nashik delivery area">
                      Outside current delivery area
                    </option>
                    <option value="Incomplete shop or FSSAI details">
                      Incomplete shop or FSSAI details
                    </option>
                    <option value="Duplicate shop registration">
                      Duplicate shop registration
                    </option>
                  </>
                ) : (
                  <>
                    <option value="Seasonal pause requested by shop owner">
                      Seasonal pause requested by shop owner
                    </option>
                    <option value="Shop closed for renovation">
                      Shop closed for renovation
                    </option>
                    <option value="Cooling fridge issue at shop">
                      Cooling fridge issue at shop
                    </option>
                    <option value="Admin verification check needed">
                      Admin verification check needed
                    </option>
                  </>
                )}
              </select>
            </div>
          )}

          {isOverride && (
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Super Admin Authorization Note <span className="text-rose-500">*</span>
              </label>
              <textarea
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                required
                placeholder="Reason for temporary exception to Rule 4.4..."
                rows={3}
                className="w-full text-xs rounded-xl p-3 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
              />
            </div>
          )}

          {(localError || externalError) && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{localError || externalError}</span>
            </div>
          )}

          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-end gap-3">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-xs font-semibold text-dairy-dark hover:bg-dairy-surface-low"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={isSubmitting}
              className={`px-5 py-2 rounded-xl text-white text-xs font-bold shadow-sm transition-all flex items-center gap-1.5 ${buttonColor}`}
            >
              <span>{isSubmitting ? "Processing..." : buttonLabel}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

