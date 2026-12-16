"use client";

import { useState, useEffect } from "react";
import {
  X,
  Truck,
  CheckCircle2,
  AlertTriangle,
  Clock,
  Store,
  ThermometerSnowflake,
  Save,
  PackageCheck,
  RotateCcw,
  Phone,
  MapPin,
} from "lucide-react";
import { DeliveryStatus } from "@/lib/contracts/order";
import {
  DeliveryHistoryItem,
  LiveDeliveryConsignment,
} from "@/lib/repositories/deliveries-repository";
import { cn } from "@/lib/utils";

interface DeliveryUpdateDrawerProps {
  consignment: LiveDeliveryConsignment | null;
  isOpen: boolean;
  onClose: () => void;
  permittedStatuses: DeliveryStatus[];
  history: DeliveryHistoryItem[];
  adminName?: string;
  isMutating?: boolean;
  onConfirmUpdate: (
    deliveryId: string,
    newStatus: DeliveryStatus,
    payload: {
      failureReason?: string;
      followUpAction?: string;
      notes?: string;
    }
  ) => Promise<void>;
}

const STATUS_META: Record<
  DeliveryStatus,
  { label: string; icon: typeof Truck; accent: string }
> = {
  NOT_ASSIGNED: {
    label: "Not Assigned",
    icon: Clock,
    accent: "border-zinc-300 bg-zinc-50",
  },
  ASSIGNED: {
    label: "Re-assign / Reschedule Dispatch",
    icon: Clock,
    accent: "border-primary bg-primary/5 shadow-2xs",
  },
  PICKED_UP: {
    label: "Picked Up (Warehouse Handover)",
    icon: PackageCheck,
    accent: "border-indigo-600 bg-indigo-50/60 shadow-2xs",
  },
  OUT_FOR_DELIVERY: {
    label: "Out for Delivery (Van En Route)",
    icon: Truck,
    accent: "border-purple-600 bg-purple-50/60 shadow-2xs",
  },
  DELIVERED: {
    label: "Delivered (Completed Drop)",
    icon: CheckCircle2,
    accent: "border-emerald-600 bg-emerald-50/50 shadow-2xs",
  },
  DELIVERY_FAILED: {
    label: "Failed / Delivery Exception",
    icon: AlertTriangle,
    accent: "border-red-500 bg-red-50/70 shadow-2xs",
  },
  RETURNED: {
    label: "Returned to Plant Chiller",
    icon: RotateCcw,
    accent: "border-zinc-500 bg-zinc-100 shadow-2xs",
  },
};

export function DeliveryUpdateDrawer({
  consignment,
  isOpen,
  onClose,
  permittedStatuses,
  history,
  adminName = "Admin Staff",
  isMutating = false,
  onConfirmUpdate,
}: DeliveryUpdateDrawerProps) {
  const [selectedStatus, setSelectedStatus] = useState<DeliveryStatus | null>(null);
  const [failureReason, setFailureReason] = useState("");
  const [followUpAction, setFollowUpAction] = useState("");
  const [dispatchNotes, setDispatchNotes] = useState("");
  const [validationError, setValidationError] = useState<string | null>(null);

  useEffect(() => {
    if (consignment) {
      setSelectedStatus(permittedStatuses[0] ?? null);
      setFailureReason(consignment.failureReason || "");
      setFollowUpAction(consignment.followUpAction || "");
      setDispatchNotes(consignment.dispatchNotes || "");
      setValidationError(null);
    }
  }, [consignment, permittedStatuses]);

  if (!isOpen || !consignment) return null;

  const isFailed = selectedStatus === "DELIVERY_FAILED";

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedStatus) return;
    if (selectedStatus === "DELIVERY_FAILED") {
      if (!failureReason.trim() || !followUpAction.trim()) {
        setValidationError("Select both a failure reason and a follow-up action.");
        return;
      }
    }
    setValidationError(null);
    await onConfirmUpdate(consignment.deliveryId, selectedStatus, {
      failureReason:
        selectedStatus === "DELIVERY_FAILED" ? failureReason : undefined,
      followUpAction:
        selectedStatus === "DELIVERY_FAILED" ? followUpAction : undefined,
      notes: dispatchNotes,
    });
  };

  return (
    <div className="fixed inset-0 z-50 overflow-hidden bg-primary/40 backdrop-blur-xs transition-opacity animate-in fade-in">
      <div className="fixed inset-y-0 right-0 max-w-full flex pl-10">
        <aside className="w-screen max-w-md bg-white border-l border-dairy-subtle shadow-2xl flex flex-col justify-between shrink-0">
          {/* Drawer Header */}
          <div className="p-6 border-b border-dairy-subtle bg-dairy-surface-low/50 shrink-0">
            <div className="flex items-center justify-between">
              <span
                className={cn(
                  "px-2.5 py-1 rounded-full text-[11px] font-bold flex items-center gap-1.5",
                  consignment.deliveryStatus === "DELIVERY_FAILED"
                    ? "bg-red-100 text-red-800 border border-red-200"
                    : "bg-emerald-100 text-emerald-800 border border-emerald-200"
                )}
              >
                <Truck className="h-3.5 w-3.5" />
                <span>{consignment.deliveryStatus}</span>
              </span>
              <button
                onClick={onClose}
                className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors"
                title="Close Drawer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <h3 className="font-serif text-xl font-bold text-primary mt-3">
              Delivery Consignment Details
            </h3>
            <p className="text-xs text-muted-foreground mt-0.5">
              Delivery: <strong className="text-dairy-dark font-mono">{consignment.id}</strong> ·
              Order: <strong className="text-secondary font-mono">{consignment.orderCode}</strong>
            </p>

            {/* Customer & Address Brief Card */}
            <div className="mt-3.5 p-3 rounded-xl bg-white border border-dairy-subtle/80 space-y-1.5">
              <div className="flex items-center gap-2.5">
                <div className="w-8 h-8 rounded-lg bg-primary text-white flex items-center justify-center shrink-0">
                  <Store className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <h4 className="font-serif font-bold text-sm text-primary truncate">
                    {consignment.retailerName}
                  </h4>
                  <p className="text-[11px] text-muted-foreground truncate">
                    {consignment.area} · ₹{consignment.orderTotal.toFixed(2)} ({consignment.orderStatus})
                  </p>
                </div>
              </div>
              <div className="text-[11px] text-muted-foreground flex items-center gap-1.5">
                <Phone className="h-3 w-3 shrink-0" />
                <span>{consignment.retailerPhone || "N/A"}</span>
              </div>
              <div className="text-[11px] text-muted-foreground flex items-start gap-1.5">
                <MapPin className="h-3 w-3 shrink-0 mt-0.5" />
                <span>{consignment.deliveryAddress}</span>
              </div>
              <div className="text-[11px] text-dairy-dark pt-1 border-t border-dairy-subtle/60">
                <strong>Items:</strong> {consignment.itemsSummary}
              </div>
            </div>
          </div>

          {/* Scrollable Body */}
          <form
            id="delivery-update-form"
            onSubmit={handleSubmit}
            className="flex-1 overflow-y-auto p-6 space-y-5 text-xs"
          >
            {/* Status Transitions */}
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-2">
                Permitted Delivery Transitions
              </label>
              {permittedStatuses.length === 0 ? (
                <div className="p-3 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-muted-foreground">
                  {consignment.driverName
                    ? `No further delivery transitions available for your role from ${consignment.deliveryStatus}.`
                    : "Assign a delivery driver / van first before progressing delivery status."}
                </div>
              ) : (
                <div className="space-y-2">
                  {permittedStatuses.map((statusOption) => {
                    const meta = STATUS_META[statusOption];
                    const IconComp = meta.icon;
                    const isSelected = selectedStatus === statusOption;
                    return (
                      <label
                        key={statusOption}
                        className={cn(
                          "flex items-center justify-between p-3 rounded-xl border cursor-pointer transition-all",
                          isSelected
                            ? meta.accent
                            : "border-dairy-subtle hover:bg-dairy-surface-low"
                        )}
                      >
                        <div className="flex items-center gap-2.5">
                          <input
                            type="radio"
                            name="delivery_status"
                            checked={isSelected}
                            onChange={() => setSelectedStatus(statusOption)}
                            className="text-primary focus:ring-primary"
                          />
                          <span className="font-bold text-dairy-dark">
                            {meta.label}
                          </span>
                        </div>
                        <IconComp className="h-4 w-4 text-primary" />
                      </label>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Mandatory Failure Reason */}
            {isFailed && (
              <div className="space-y-3 animate-in fade-in">
                <div>
                  <label className="block text-xs font-bold text-dairy-dark mb-1.5">
                    Required Failure Reason *
                  </label>
                  <select
                    value={failureReason}
                    onChange={(e) => {
                      setFailureReason(e.target.value);
                      setValidationError(null);
                    }}
                    className="w-full bg-white border border-dairy-subtle rounded-xl p-2.5 text-xs text-dairy-dark"
                  >
                    <option value="">Select failure reason...</option>
                    <option>Customer outlet closed / shutter down at dawn</option>
                    <option>Cold-chain temp excursion &gt;6°C in van</option>
                    <option>Customer rejected consignment (crate count / seal dispute)</option>
                    <option>Wrong address / gate inaccessible</option>
                    <option>Vehicle breakdown / route emergency</option>
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-bold text-dairy-dark mb-1.5">
                    Cold-Chain Follow-Up Action *
                  </label>
                  <select
                    value={followUpAction}
                    onChange={(e) => {
                      setFollowUpAction(e.target.value);
                      setValidationError(null);
                    }}
                    className="w-full bg-white border border-dairy-subtle rounded-xl p-2.5 text-xs text-dairy-dark"
                  >
                    <option value="">Select follow-up action...</option>
                    <option>Return crates to Central Chiller B (Zero spoilage)</option>
                    <option>Retry on Afternoon Dusk Route (15:30 PM)</option>
                    <option>Cancel order &amp; restock Vedic inventory</option>
                    <option>Hold at Hub Cold Vault for direct merchant pickup</option>
                  </select>
                </div>
                {validationError && (
                  <p className="text-[11px] font-semibold text-red-700">
                    {validationError}
                  </p>
                )}
              </div>
            )}

            {/* Notes */}
            {permittedStatuses.length > 0 && (
              <div>
                <label className="block text-xs font-bold text-dairy-dark mb-1.5">
                  Dispatch Operations Notes
                </label>
                <textarea
                  value={dispatchNotes}
                  onChange={(e) => setDispatchNotes(e.target.value)}
                  placeholder="Log cold-box temp, driver handoff comments, or return reason..."
                  rows={3}
                  className="w-full p-2.5 rounded-xl border border-dairy-subtle bg-white text-xs text-dairy-dark focus:ring-1 focus:ring-primary focus:outline-none"
                />
                <div className="mt-1 flex items-center justify-between text-[10px] text-muted-foreground">
                  <span className="flex items-center gap-1 text-emerald-700">
                    <ThermometerSnowflake className="h-3 w-3" />
                    Van: {consignment.commonVanInfo}
                  </span>
                  <span>Acting: {adminName}</span>
                </div>
              </div>
            )}

            {/* Delivery Status History Timeline */}
            <div className="pt-3 border-t border-dairy-subtle">
              <h4 className="font-serif text-sm font-bold text-primary mb-2.5">
                Delivery Status History ({history.length})
              </h4>
              {history.length === 0 ? (
                <p className="text-[11px] text-muted-foreground">
                  No delivery transitions logged yet.
                </p>
              ) : (
                <div className="space-y-2.5">
                  {history.map((item) => (
                    <div
                      key={item.id}
                      className="p-2.5 rounded-xl bg-dairy-surface-low/60 border border-dairy-subtle/70"
                    >
                      <div className="flex items-center justify-between text-[11px]">
                        <span className="font-bold text-primary">{item.title}</span>
                        <span className="text-muted-foreground font-mono text-[10px]">
                          {item.timestamp}
                        </span>
                      </div>
                      <p className="text-[11px] text-dairy-dark mt-0.5">
                        {item.description}
                      </p>
                      {item.note && (
                        <p className="text-[10px] text-muted-foreground mt-0.5">
                          Note: {item.note}
                        </p>
                      )}
                      <p className="text-[10px] text-muted-foreground mt-0.5">
                        By {item.actorName}
                      </p>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </form>

          {/* Footer */}
          <div className="p-4 border-t border-dairy-subtle bg-dairy-surface-low/50 flex items-center gap-3 shrink-0">
            <button
              type="button"
              onClick={onClose}
              className="flex-1 py-2.5 px-4 rounded-xl border border-dairy-subtle text-xs font-semibold text-dairy-dark hover:bg-dairy-surface transition-colors"
            >
              Close
            </button>
            {permittedStatuses.length > 0 && (
              <button
                type="submit"
                form="delivery-update-form"
                disabled={isMutating || !selectedStatus}
                className="flex-1 py-2.5 px-4 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-md transition-all flex items-center justify-center gap-1.5 disabled:opacity-50"
              >
                <Save className="h-4 w-4" />
                <span>{isMutating ? "Saving..." : "Confirm Update"}</span>
              </button>
            )}
          </div>
        </aside>
      </div>
    </div>
  );
}
