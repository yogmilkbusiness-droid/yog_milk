"use client";

import { useEffect, useState } from "react";
import { X, Edit3, AlertCircle, Info } from "lucide-react";
import { retailerInfoUpdateSchema } from "@/lib/services/retailers-service";

export interface RetailerEditModalTarget {
  id: string;
  businessName: string;
  ownerName: string;
  phone: string;
  email?: string | null;
  fssaiNumber?: string | null;
  deliveryAddress: string;
  area: string;
  city: string;
  pincode: string;
  deliverySlot: string;
}

export interface RetailerEditFormPayload {
  businessName: string;
  ownerName: string;
  phone: string;
  email: string | null;
  fssaiNumber: string | null;
  deliveryAddress: string;
  area: string;
  city: string;
  pincode: string;
  deliverySlot: string;
}

interface RetailerEditModalProps {
  retailer: RetailerEditModalTarget;
  isOpen: boolean;
  onClose: () => void;
  onSave: (updates: RetailerEditFormPayload) => void | Promise<void>;
}

const DELIVERY_SLOT_OPTIONS = [
  "Dawn Slot (05:00 – 06:30 AM)",
  "Dawn Slot (05:30 – 07:00 AM)",
  "Early Morning (06:30 – 08:00 AM)",
];

type FieldErrors = Partial<Record<keyof RetailerEditFormPayload, string>>;

export function RetailerEditModal({
  retailer,
  isOpen,
  onClose,
  onSave,
}: RetailerEditModalProps) {
  const [businessName, setBusinessName] = useState(retailer.businessName);
  const [ownerName, setOwnerName] = useState(retailer.ownerName);
  const [phone, setPhone] = useState(retailer.phone);
  const [email, setEmail] = useState(retailer.email || "");
  const [fssaiNumber, setFssaiNumber] = useState(retailer.fssaiNumber || "");
  const [deliveryAddress, setDeliveryAddress] = useState(
    retailer.deliveryAddress
  );
  const [area, setArea] = useState(retailer.area);
  const [city, setCity] = useState(retailer.city);
  const [pincode, setPincode] = useState(retailer.pincode);
  const [deliverySlot, setDeliverySlot] = useState(retailer.deliverySlot);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const [localError, setLocalError] = useState<string | null>(null);

  useEffect(() => {
    if (isOpen) {
      setBusinessName(retailer.businessName);
      setOwnerName(retailer.ownerName);
      setPhone(retailer.phone);
      setEmail(retailer.email || "");
      setFssaiNumber(retailer.fssaiNumber || "");
      setDeliveryAddress(retailer.deliveryAddress);
      setArea(retailer.area);
      setCity(retailer.city);
      setPincode(retailer.pincode);
      setDeliverySlot(retailer.deliverySlot);
      setFieldErrors({});
      setLocalError(null);
    }
  }, [isOpen, retailer]);

  if (!isOpen) return null;

  const slotOptions = DELIVERY_SLOT_OPTIONS.includes(deliverySlot)
    ? DELIVERY_SLOT_OPTIONS
    : [deliverySlot, ...DELIVERY_SLOT_OPTIONS];

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSubmitting) return;

    setLocalError(null);
    setFieldErrors({});

    const candidate: RetailerEditFormPayload = {
      businessName: businessName.trim(),
      ownerName: ownerName.trim(),
      phone: phone.trim(),
      email: email.trim() === "" ? null : email.trim(),
      fssaiNumber: fssaiNumber.trim() === "" ? null : fssaiNumber.trim(),
      deliveryAddress: deliveryAddress.trim(),
      area: area.trim(),
      city: city.trim(),
      pincode: pincode.trim(),
      deliverySlot: deliverySlot.trim(),
    };

    const parsed = retailerInfoUpdateSchema.safeParse(candidate);
    if (!parsed.success) {
      const nextErrors: FieldErrors = {};
      for (const issue of parsed.error.issues) {
        const key = issue.path[0] as keyof RetailerEditFormPayload | undefined;
        if (key && !nextErrors[key]) {
          nextErrors[key] = issue.message;
        }
      }
      setFieldErrors(nextErrors);
      setLocalError(
        parsed.error.issues[0]?.message ?? "Please fix the highlighted fields."
      );
      return;
    }

    setIsSubmitting(true);
    try {
      await onSave(candidate);
      onClose();
    } catch (err) {
      setLocalError(
        err instanceof Error ? err.message : "Failed to save retailer updates."
      );
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/40 backdrop-blur-xs">
      <div className="w-full max-w-lg bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden flex flex-col max-h-[90vh] animate-in fade-in zoom-in-95">
        {/* Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-start justify-between">
          <div className="flex items-center gap-2">
            <Edit3 className="h-5 w-5 text-primary" />
            <div>
              <h3 className="font-serif text-base font-bold text-primary">
                Edit Permitted Information
              </h3>
              <p className="text-xs text-muted-foreground mt-0.5">
                Update verified retailer business coordinates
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

        {/* Form Body */}
        <form
          onSubmit={handleSubmit}
          noValidate
          className="p-6 overflow-y-auto space-y-4 flex-1"
        >
          {localError && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{localError}</span>
            </div>
          )}

          <div>
            <label className="block text-xs font-bold text-dairy-dark mb-1">
              Business / Outlet Name <span className="text-rose-500">*</span>
            </label>
            <input
              type="text"
              value={businessName}
              onChange={(e) => setBusinessName(e.target.value)}
              disabled={isSubmitting}
              className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
            />
            {fieldErrors.businessName && (
              <p className="text-[11px] text-rose-600 mt-1">
                {fieldErrors.businessName}
              </p>
            )}
          </div>

          <div>
            <label className="block text-xs font-bold text-dairy-dark mb-1">
              Owner / Attendant Name <span className="text-rose-500">*</span>
            </label>
            <input
              type="text"
              value={ownerName}
              onChange={(e) => setOwnerName(e.target.value)}
              disabled={isSubmitting}
              className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
            />
            {fieldErrors.ownerName && (
              <p className="text-[11px] text-rose-600 mt-1">
                {fieldErrors.ownerName}
              </p>
            )}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Phone Number <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                disabled={isSubmitting}
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none font-mono"
              />
              {fieldErrors.phone && (
                <p className="text-[11px] text-rose-600 mt-1">
                  {fieldErrors.phone}
                </p>
              )}
            </div>
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Email Address
              </label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                disabled={isSubmitting}
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
              />
              {fieldErrors.email && (
                <p className="text-[11px] text-rose-600 mt-1">
                  {fieldErrors.email}
                </p>
              )}
            </div>
          </div>

          <div>
            <label className="block text-xs font-bold text-dairy-dark mb-1">
              FSSAI Number (Optional)
            </label>
            <input
              type="text"
              value={fssaiNumber}
              onChange={(e) => setFssaiNumber(e.target.value)}
              placeholder="14-digit FSSAI number (leave blank if not provided)"
              disabled={isSubmitting}
              className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none font-mono"
            />
            {fieldErrors.fssaiNumber && (
              <p className="text-[11px] text-rose-600 mt-1">
                {fieldErrors.fssaiNumber}
              </p>
            )}
          </div>

          <div>
            <label className="block text-xs font-bold text-dairy-dark mb-1">
              Delivery Address &amp; Drop Landmark{" "}
              <span className="text-rose-500">*</span>
            </label>
            <textarea
              value={deliveryAddress}
              onChange={(e) => setDeliveryAddress(e.target.value)}
              disabled={isSubmitting}
              rows={2}
              className="w-full text-xs rounded-xl p-3 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
            />
            {fieldErrors.deliveryAddress && (
              <p className="text-[11px] text-rose-600 mt-1">
                {fieldErrors.deliveryAddress}
              </p>
            )}
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Area <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                value={area}
                onChange={(e) => setArea(e.target.value)}
                disabled={isSubmitting}
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
              />
              {fieldErrors.area && (
                <p className="text-[11px] text-rose-600 mt-1">
                  {fieldErrors.area}
                </p>
              )}
            </div>
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                City <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                value={city}
                onChange={(e) => setCity(e.target.value)}
                disabled={isSubmitting}
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
              />
              {fieldErrors.city && (
                <p className="text-[11px] text-rose-600 mt-1">
                  {fieldErrors.city}
                </p>
              )}
            </div>
            <div>
              <label className="block text-xs font-bold text-dairy-dark mb-1">
                Pincode <span className="text-rose-500">*</span>
              </label>
              <input
                type="text"
                value={pincode}
                onChange={(e) => setPincode(e.target.value)}
                disabled={isSubmitting}
                maxLength={6}
                className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none font-mono"
              />
              {fieldErrors.pincode && (
                <p className="text-[11px] text-rose-600 mt-1">
                  {fieldErrors.pincode}
                </p>
              )}
            </div>
          </div>

          <div>
            <label className="block text-xs font-bold text-dairy-dark mb-1">
              Dawn Delivery Slot
            </label>
            <select
              value={deliverySlot}
              onChange={(e) => setDeliverySlot(e.target.value)}
              disabled={isSubmitting}
              className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary outline-none"
            >
              {slotOptions.map((slot) => (
                <option key={slot} value={slot}>
                  {slot}
                </option>
              ))}
            </select>
            {fieldErrors.deliverySlot && (
              <p className="text-[11px] text-rose-600 mt-1">
                {fieldErrors.deliverySlot}
              </p>
            )}
          </div>

          <div className="p-3 rounded-xl bg-primary/5 border border-primary/20 text-[11px] text-primary flex items-start gap-2">
            <Info className="h-4 w-4 text-primary shrink-0 mt-0.5" />
            <span>
              Profile changes are validated server-side and recorded in the
              Audit Log and Activity Timeline.
            </span>
          </div>

          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-end gap-3">
            <button
              type="button"
              onClick={onClose}
              disabled={isSubmitting}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-xs font-semibold text-dairy-dark hover:bg-dairy-surface-low disabled:opacity-50"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={isSubmitting}
              className="px-5 py-2 rounded-xl bg-primary hover:bg-primary-container text-white text-xs font-bold shadow-sm transition-all disabled:opacity-50"
            >
              {isSubmitting ? "Saving..." : "Save Changes"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
