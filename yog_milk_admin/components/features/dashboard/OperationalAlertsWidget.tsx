"use client";

import { useCallback, useEffect, useState } from "react";
import Link from "next/link";
import {
  ArrowRight,
  ShieldAlert,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { NotificationsService } from "@/lib/services/notifications-service";
import { AdminNotification } from "@/lib/contracts/notification";
import { cn } from "@/lib/utils";

export function OperationalAlertsWidget() {
  const [alerts, setAlerts] = useState<AdminNotification[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const loadAlerts = useCallback(async () => {
    setErrorMsg(null);
    try {
      const service = new NotificationsService(createSupabaseBrowserClient());
      setAlerts(await service.listNotifications({ category: "ALL" }));
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Unable to load operational alerts."
      );
    } finally {
      setIsLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadAlerts();
    const service = new NotificationsService(createSupabaseBrowserClient());
    return service.subscribeToNotifications(() => {
      void loadAlerts();
    });
  }, [loadAlerts]);

  const unreadCount = alerts.filter((a) => !a.isRead).length;

  return (
    <div className="bg-white p-5 lg:p-6 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
      <div>
        <div className="flex items-center justify-between pb-3.5 border-b border-dairy-subtle">
          <div className="flex items-center gap-2">
            <ShieldAlert className="h-4 w-4 text-secondary" />
            <h2 className="font-serif text-base font-bold text-primary">
              Urgent Alerts
            </h2>
          </div>
          <span className="px-2.5 py-0.5 rounded-full bg-amber-100 text-amber-900 text-[11px] font-bold font-sans tabular-nums">
            {unreadCount} Active
          </span>
        </div>

        <div className="divide-y divide-dairy-subtle/80 mt-1">
          {isLoading ? (
            <p className="py-6 text-center text-xs text-muted-foreground">
              Loading alerts...
            </p>
          ) : errorMsg ? (
            <p className="py-6 text-center text-xs text-rose-700">
              {errorMsg}
            </p>
          ) : (
            <>
          {alerts.slice(0, 5).map((alert) => {
            const isUrgent = alert.priority === "URGENT" || alert.priority === "HIGH";
            const isWarning = alert.category === "PAYMENTS";
            let badgeStyle = "bg-dairy-surface-low text-muted-foreground border-dairy-subtle";
            if (isUrgent) {
              badgeStyle = "bg-rose-50 text-rose-700 border-rose-200";
            } else if (isWarning) {
              badgeStyle = "bg-amber-50 text-amber-800 border-amber-200";
            } else {
              badgeStyle = "bg-blue-50 text-blue-700 border-blue-200";
            }

            const actionHref =
              alert.category === "PAYMENTS"
                ? "/payments"
                : alert.category === "DELIVERIES"
                  ? "/deliveries"
                  : alert.category === "ORDERS"
                    ? "/orders"
                    : "/notifications";

            return (
              <div key={alert.id} className="py-3">
                <div className="flex items-start justify-between gap-2">
                  <span
                    className={cn(
                      "inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded border",
                      badgeStyle
                    )}
                  >
                    <span
                      className={cn(
                        "w-1.5 h-1.5 rounded-full",
                        isUrgent
                          ? "bg-rose-500"
                          : isWarning
                          ? "bg-amber-500"
                          : "bg-blue-500"
                      )}
                    />
                    {alert.title}
                  </span>
                  <Link
                    href={actionHref}
                    className="text-xs font-bold text-secondary hover:underline flex items-center gap-0.5"
                  >
                    View
                  </Link>
                </div>
                <p className="text-xs font-bold text-dairy-dark mt-1.5">
                  {alert.targetAudience ?? alert.category}
                </p>
                <p className="text-[11px] text-muted-foreground mt-0.5 leading-snug">
                  {alert.message}
                </p>
              </div>
            );
          })}
          {alerts.length === 0 && (
            <p className="py-6 text-center text-xs text-muted-foreground">
              No active operational alerts.
            </p>
          )}
            </>
          )}
        </div>
      </div>

      <div className="pt-3 border-t border-dairy-subtle text-center">
        <Link
          href="/notifications"
          className="text-xs font-bold text-primary hover:text-secondary flex items-center justify-center gap-1"
        >
          <span>View All Alerts</span>
          <ArrowRight className="h-3.5 w-3.5" />
        </Link>
      </div>
    </div>
  );
}

