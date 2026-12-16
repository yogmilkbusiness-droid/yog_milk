"use client";

import { useState, useRef, useEffect, useCallback } from "react";
import Link from "next/link";
import {
  Bell,
  AlertTriangle,
  IndianRupee,
  Clock,
  Truck,
  CheckCheck,
  ChevronRight,
  ShieldAlert,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { NotificationsService } from "@/lib/services/notifications-service";
import { AdminNotification } from "@/lib/contracts/notification";
import { cn } from "@/lib/utils";

export function NotificationPanel() {
  const [isOpen, setIsOpen] = useState(false);
  const [notifications, setNotifications] = useState<AdminNotification[]>([]);
  const [activeTab, setActiveTab] = useState<"alerts" | "system">("alerts");
  const panelRef = useRef<HTMLDivElement>(null);

  const loadNotifications = useCallback(async () => {
    try {
      const service = new NotificationsService(createSupabaseBrowserClient());
      setNotifications(await service.listNotifications({ category: "ALL" }));
    } catch {
      // Preserve last list on transient error
    }
  }, []);

  useEffect(() => {
    void loadNotifications();
    const service = new NotificationsService(createSupabaseBrowserClient());
    return service.subscribeToNotifications(() => {
      void loadNotifications();
    });
  }, [loadNotifications]);

  useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (panelRef.current && !panelRef.current.contains(event.target as Node)) {
        setIsOpen(false);
      }
    }
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const unreadCount = notifications.filter((n) => !n.isRead).length;

  const markAllAsRead = async () => {
    try {
      const service = new NotificationsService(createSupabaseBrowserClient());
      await service.markAllAsRead();
      await loadNotifications();
    } catch {
      // Ignore transient error
    }
  };

  const markOneAsRead = async (id: string) => {
    try {
      const service = new NotificationsService(createSupabaseBrowserClient());
      await service.markAsRead(id);
      await loadNotifications();
    } catch {
      // Ignore transient error
    }
  };

  return (
    <div className="relative" ref={panelRef}>
      {/* Trigger Bell */}
      <button
        type="button"
        aria-label="Operational Notifications"
        onClick={() => setIsOpen(!isOpen)}
        className="relative p-2 rounded-xl text-dairy-dark hover:bg-dairy-surface-low transition-colors border border-transparent hover:border-dairy-subtle focus:outline-none"
      >
        <Bell className="h-5 w-5 text-muted-foreground" />
        {unreadCount > 0 && (
          <span className="absolute top-1 right-1 h-4 min-w-4 px-1 rounded-full bg-secondary text-white text-[10px] font-bold flex items-center justify-center font-mono shadow-sm animate-pulse">
            {unreadCount}
          </span>
        )}
      </button>

      {/* Popover Drawer */}
      {isOpen && (
        <div className="absolute right-0 mt-2 w-96 max-w-[calc(100vw-2rem)] bg-white rounded-2xl shadow-2xl border border-dairy-subtle z-50 overflow-hidden animate-in fade-in-50 zoom-in-95">
          {/* Header */}
          <div className="p-4 border-b border-dairy-subtle bg-dairy-surface-low flex items-center justify-between">
            <div>
              <div className="flex items-center gap-2">
                <ShieldAlert className="h-4 w-4 text-secondary" />
                <h3 className="font-serif font-bold text-base text-primary">
                  Alerts &amp; Updates
                </h3>
                {unreadCount > 0 && (
                  <span className="text-[10px] bg-secondary/10 text-secondary font-bold px-2 py-0.5 rounded-full">
                    {unreadCount} new
                  </span>
                )}
              </div>
              <p className="text-[11px] text-muted-foreground mt-0.5">
                Orders, payments &amp; deliveries
              </p>
            </div>
            {unreadCount > 0 && (
              <button
                type="button"
                onClick={markAllAsRead}
                className="text-[11px] text-primary hover:text-secondary font-semibold flex items-center gap-1 transition-colors"
              >
                <CheckCheck className="h-3.5 w-3.5" />
                Mark all read
              </button>
            )}
          </div>

          {/* Tab Selector */}
          <div className="flex border-b border-dairy-subtle bg-white text-xs font-semibold px-4 pt-2 gap-4">
            <button
              type="button"
              onClick={() => setActiveTab("alerts")}
              className={cn(
                "pb-2 border-b-2 transition-colors",
                activeTab === "alerts"
                  ? "border-primary text-primary"
                  : "border-transparent text-muted-foreground hover:text-dairy-dark"
              )}
            >
              Dispatch &amp; Orders ({notifications.length})
            </button>
            <button
              type="button"
              onClick={() => setActiveTab("system")}
              className={cn(
                "pb-2 border-b-2 transition-colors",
                activeTab === "system"
                  ? "border-primary text-primary"
                  : "border-transparent text-muted-foreground hover:text-dairy-dark"
              )}
            >
              Daily Checks
            </button>
          </div>

          {/* List Content */}
          <div className="max-h-[380px] overflow-y-auto divide-y divide-dairy-subtle/80">
            {activeTab === "alerts" ? (
              notifications.length === 0 ? (
                <div className="p-6 text-center text-xs text-muted-foreground">
                  No notifications recorded in Supabase yet.
                </div>
              ) : (
              notifications.slice(0, 12).map((notif) => {
                const isUrgent = notif.priority === "URGENT" || notif.priority === "HIGH";
                const isPayment = notif.category === "PAYMENTS";
                const isDelivery = notif.category === "DELIVERIES";
                let badgeColor = "bg-dairy-surface-low text-muted-foreground border-dairy-subtle";
                let IconComponent = Clock;

                if (isUrgent) {
                  badgeColor = "bg-rose-50 text-rose-700 border-rose-200";
                  IconComponent = AlertTriangle;
                } else if (isPayment) {
                  badgeColor = "bg-amber-50 text-amber-800 border-amber-200";
                  IconComponent = IndianRupee;
                } else if (isDelivery) {
                  badgeColor = "bg-blue-50 text-blue-700 border-blue-200";
                  IconComponent = Truck;
                }

                const actionHref = isPayment
                  ? "/payments"
                  : isDelivery
                    ? "/deliveries"
                    : notif.category === "ORDERS"
                      ? "/orders"
                      : "/notifications";

                return (
                  <div
                    key={notif.id}
                    className={cn(
                      "p-3.5 hover:bg-dairy-surface-low/60 transition-colors text-xs",
                      !notif.isRead && "bg-secondary/5"
                    )}
                  >
                    <div className="flex items-start justify-between gap-2 mb-1">
                      <div className="flex items-center gap-1.5">
                        <span
                          className={cn(
                            "px-2 py-0.5 rounded text-[10px] font-bold border flex items-center gap-1",
                            badgeColor
                          )}
                        >
                          <IconComponent className="h-3 w-3" />
                          {notif.title}
                        </span>
                        {!notif.isRead && (
                          <span className="w-1.5 h-1.5 rounded-full bg-secondary" />
                        )}
                      </div>
                      <span className="text-[10px] font-mono text-muted-foreground">
                        {new Date(notif.timestamp).toLocaleTimeString("en-IN", {
                          hour: "2-digit",
                          minute: "2-digit",
                        })}
                      </span>
                    </div>

                    <p className="font-semibold text-dairy-dark mt-1">
                      {notif.targetAudience ?? notif.category}
                    </p>
                    <p className="text-[11px] text-muted-foreground mt-0.5 leading-snug">
                      {notif.message}
                    </p>

                    <div className="mt-2 flex items-center justify-between pt-1 border-t border-dairy-subtle/50">
                      <Link
                        href={actionHref}
                        onClick={() => {
                          void markOneAsRead(notif.id);
                          setIsOpen(false);
                        }}
                        className="text-[11px] font-bold text-secondary hover:text-secondary-container hover:underline flex items-center gap-0.5"
                      >
                        Open
                      </Link>
                      {!notif.isRead && (
                        <button
                          type="button"
                          onClick={() => void markOneAsRead(notif.id)}
                          className="text-[10px] text-muted-foreground hover:text-dairy-dark"
                        >
                          Mark read
                        </button>
                      )}
                    </div>
                  </div>
                );
              }))
            ) : (
              <div className="p-6 text-center text-xs text-muted-foreground space-y-2">
                <div className="w-10 h-10 rounded-full bg-emerald-50 text-emerald-600 flex items-center justify-center mx-auto">
                  <CheckCheck className="h-5 w-5" />
                </div>
                <p className="font-serif text-sm font-bold text-primary">
                  All Caught Up
                </p>
                <p className="text-[11px]">
                  Live alert updates active.
                </p>
              </div>
            )}
          </div>

          {/* Footer */}
          <div className="p-3 bg-dairy-surface-low border-t border-dairy-subtle text-center">
            <Link
              href="/notifications"
              onClick={() => setIsOpen(false)}
              className="text-xs font-bold text-primary hover:text-secondary flex items-center justify-center gap-1"
            >
              <span>View All Alerts</span>
              <ChevronRight className="h-3.5 w-3.5" />
            </Link>
          </div>
        </div>
      )}
    </div>
  );
}

