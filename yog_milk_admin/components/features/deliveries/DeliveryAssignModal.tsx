"use client";

import { useState, useEffect } from "react";
import { X, Truck, Check, MapPin, User, Phone } from "lucide-react";
import { Order } from "@/lib/contracts/order";

interface KnownDriverOption {
  name: string;
  phone: string;
  vanInfo?: string;
}

interface DeliveryAssignModalProps {
  order: Order | null;
  knownDrivers?: KnownDriverOption[];
  isOpen: boolean;
  onClose: () => void;
  onAssign: (
    orderId: string,
    driverName: string,
    driverPhone: string,
    commonVanInfo: string
  ) => void;
}

export function DeliveryAssignModal({
  order,
  knownDrivers = [],
  isOpen,
  onClose,
  onAssign,
}: DeliveryAssignModalProps) {
  const [driverName, setDriverName] = useState("");
  const [driverPhone, setDriverPhone] = useState("");
  const [commonVanInfo, setCommonVanInfo] = useState("");
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (order) {
      setDriverName(order.deliveryDriverName || "");
      setDriverPhone(order.deliveryDriverPhone || "");
      setCommonVanInfo(order.deliveryVehicleNumber || "");
      setError(null);
    }
  }, [order]);

  if (!isOpen || !order) return null;

  const handleAssign = (e: React.FormEvent) => {
    e.preventDefault();
    if (driverName.trim().length < 2) {
      setError("Please enter the driver's name.");
      return;
    }
    const digits = driverPhone.replace(/\D/g, "");
    if (digits.length < 10) {
      setError("Please enter a valid 10-digit driver phone number.");
      return;
    }
    setError(null);
    onAssign(
      order.id,
      driverName.trim(),
      driverPhone.trim(),
      commonVanInfo.trim() || "Yog Milk Delivery Van"
    );
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-primary/40 backdrop-blur-xs animate-in fade-in">
      <div className="w-full max-w-lg bg-white rounded-2xl border border-dairy-subtle shadow-2xl overflow-hidden flex flex-col">
        {/* Header */}
        <div className="px-6 py-4 bg-dairy-surface-low border-b border-dairy-subtle flex items-center justify-between">
          <div className="flex items-center gap-2.5">
            <div className="w-9 h-9 rounded-xl bg-primary text-white flex items-center justify-center">
              <Truck className="h-5 w-5" />
            </div>
            <div>
              <h3 className="font-serif text-lg font-bold text-primary">
                Assign Delivery Driver
              </h3>
              <p className="text-xs text-muted-foreground">
                Consignment for{" "}
                <strong className="text-dairy-dark">{order.orderCode}</strong>
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg text-muted-foreground hover:text-dairy-dark hover:bg-dairy-surface transition-colors"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* Content Form */}
        <form onSubmit={handleAssign} className="p-6 space-y-4 text-xs">
          {/* Outlet Summary */}
          <div className="p-3 rounded-xl bg-dairy-surface-low border border-dairy-subtle text-xs">
            <p className="font-bold text-dairy-dark">
              {order.retailerBusinessName}
            </p>
            <p className="text-muted-foreground flex items-center gap-1 mt-0.5">
              <MapPin className="h-3 w-3" />
              {order.deliveryAddress}
            </p>
            <div className="mt-2 text-[11px] font-mono text-secondary font-bold">
              {order.crateCount ?? 0} Crates · ₹{order.totalPayable.toFixed(2)}
            </div>
          </div>

          {/* Quick-Pick Previously Assigned Drivers (from Supabase) */}
          {knownDrivers.length > 0 && (
          <div>
            <label className="block font-bold text-dairy-dark mb-1.5">
              Recent Drivers
            </label>
            <div className="flex flex-wrap gap-1.5">
              {knownDrivers.map((d) => (
                <button
                  key={`${d.name}-${d.phone}`}
                  type="button"
                  onClick={() => {
                    setDriverName(d.name);
                    setDriverPhone(d.phone);
                    if (d.vanInfo) setCommonVanInfo(d.vanInfo);
                    setError(null);
                  }}
                  className={`px-2.5 py-1.5 rounded-lg border text-[11px] font-semibold transition-colors ${
                    driverName === d.name
                      ? "bg-primary text-white border-primary"
                      : "bg-dairy-surface-low text-dairy-dark border-dairy-subtle hover:bg-dairy-surface"
                  }`}
                >
                  {d.name}
                </button>
              ))}
            </div>
          </div>
          )}

          {/* Driver Name */}
          <div>
            <label className="block font-bold text-dairy-dark mb-1">
              Driver Name *
            </label>
            <div className="relative">
              <User className="h-3.5 w-3.5 text-muted-foreground absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={driverName}
                onChange={(e) => setDriverName(e.target.value)}
                placeholder="Enter driver full name"
                className="w-full pl-9 pr-3 py-2 rounded-xl border border-dairy-subtle bg-white text-xs font-medium focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>
          </div>

          {/* Driver Phone */}
          <div>
            <label className="block font-bold text-dairy-dark mb-1">
              Driver Phone Number *
            </label>
            <div className="relative">
              <Phone className="h-3.5 w-3.5 text-muted-foreground absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="tel"
                value={driverPhone}
                onChange={(e) => setDriverPhone(e.target.value)}
                placeholder="+91 98XXXXXXXX"
                className="w-full pl-9 pr-3 py-2 rounded-xl border border-dairy-subtle bg-white text-xs font-medium focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>
          </div>

          {/* Common Van Info */}
          <div>
            <label className="block font-bold text-dairy-dark mb-1">
              Common Van Info
            </label>
            <div className="relative">
              <Truck className="h-3.5 w-3.5 text-muted-foreground absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                type="text"
                value={commonVanInfo}
                onChange={(e) => setCommonVanInfo(e.target.value)}
                placeholder="Enter delivery van or route info"
                className="w-full pl-9 pr-3 py-2 rounded-xl border border-dairy-subtle bg-white text-xs font-medium focus:outline-none focus:ring-1 focus:ring-primary"
              />
            </div>
            <p className="text-[10px] text-muted-foreground mt-1">
              Note: Retailers only see the Driver Name and Driver Phone Number.
            </p>
          </div>

          {error && (
            <div className="p-2.5 rounded-xl bg-red-50 border border-red-200 text-red-700 text-[11px] font-semibold">
              {error}
            </div>
          )}

          {/* Footer Actions */}
          <div className="pt-3 border-t border-dairy-subtle flex items-center justify-end gap-2">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 rounded-xl border border-dairy-subtle text-dairy-dark hover:bg-dairy-surface"
            >
              Cancel
            </button>
            <button
              type="submit"
              className="px-5 py-2 rounded-xl bg-primary hover:bg-primary-container text-white font-bold shadow-md transition-all flex items-center gap-1.5"
            >
              <Check className="h-4 w-4" />
              <span>Confirm Driver Assignment</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
