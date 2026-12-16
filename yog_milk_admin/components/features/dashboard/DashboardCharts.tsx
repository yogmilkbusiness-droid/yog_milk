"use client";

import { useCallback, useEffect, useState } from "react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  DashboardDateRange,
  LiveHourlyIntakePoint,
  LiveStatusSegment,
  SupabaseDashboardRepository,
} from "@/lib/repositories/dashboard-repository";
import { cn } from "@/lib/utils";

export function DashboardCharts({
  range = "ALL_ORDERS",
}: {
  range?: DashboardDateRange;
}) {
  const [hoveredHour, setHoveredHour] = useState<string | null>(null);
  const [hourlyCurve, setHourlyCurve] = useState<LiveHourlyIntakePoint[]>([]);
  const [statusDist, setStatusDist] = useState<LiveStatusSegment[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const loadCharts = useCallback(async () => {
    setErrorMsg(null);
    try {
      const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
      const res = await repo.getChartsData(range);
      setHourlyCurve(res.hourlyCurve);
      setStatusDist(res.statusDist);
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Unable to load chart metrics."
      );
    } finally {
      setIsLoading(false);
    }
  }, [range]);

  useEffect(() => {
    void loadCharts();
    const repo = new SupabaseDashboardRepository(createSupabaseBrowserClient());
    return repo.subscribeRealtime(() => {
      void loadCharts();
    });
  }, [loadCharts]);

  const maxHourly = hourlyCurve.reduce(
    (m, i) => Math.max(m, i.dawnDispatch, i.afternoonIntake),
    1
  );
  const totalOrders = statusDist.reduce((s, d) => s + d.count, 0);
  const deliveredSeg = statusDist.find((s) => s.badgeVariant === "delivered");
  const deliveredPct = deliveredSeg?.percentage ?? 0;

  return (
    <div className="bg-white p-5 lg:p-6 rounded-2xl border border-dairy-subtle shadow-xs h-full flex flex-col justify-between">
      {/* Chart Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 pb-4 border-b border-dairy-subtle">
        <h2 className="font-serif text-lg font-bold text-primary">
          Hourly Order Volume
        </h2>
        <div className="flex items-center gap-4 text-xs">
          <span className="flex items-center gap-1.5 text-muted-foreground">
            <span className="w-3 h-3 rounded-sm bg-primary" /> Morning Delivery
          </span>
          <span className="flex items-center gap-1.5 text-muted-foreground">
            <span className="w-3 h-3 rounded-sm bg-secondary" /> New Orders
          </span>
        </div>
      </div>

      {/* Stylized Bar Curve with Tabular Hours */}
      <div className="mt-6">
        {isLoading ? (
          <div className="h-48 sm:h-56 rounded-xl bg-dairy-surface-low animate-pulse" />
        ) : errorMsg ? (
          <div className="h-48 sm:h-56 rounded-xl bg-rose-50 border border-rose-200 p-4 flex flex-col items-center justify-center text-center gap-2 text-xs text-rose-800">
            <span>{errorMsg}</span>
            <button
              type="button"
              onClick={() => void loadCharts()}
              className="px-3 py-1 rounded-lg bg-white border border-rose-200 font-semibold text-rose-700 hover:bg-rose-100"
            >
              Retry
            </button>
          </div>
        ) : totalOrders === 0 ? (
          <div className="h-48 sm:h-56 rounded-xl bg-dairy-surface-low/60 border border-dairy-subtle p-4 flex items-center justify-center text-center text-xs text-muted-foreground">
            No orders recorded for the selected time range.
          </div>
        ) : (
        <div className="h-48 sm:h-56 flex items-end gap-2 sm:gap-4 px-2 pb-2 border-b border-dairy-subtle">
          {hourlyCurve.map((item) => {
            const isDawn = item.dawnDispatch > 0;
            const value = item.dawnDispatch + item.afternoonIntake;
            const heightPercent = value > 0 ? Math.max(10, Math.round((value / maxHourly) * 100)) : 3;
            const isHovered = hoveredHour === item.time;

            return (
              <div
                key={item.time}
                onMouseEnter={() => setHoveredHour(item.time)}
                onMouseLeave={() => setHoveredHour(null)}
                className="flex-1 flex flex-col items-center gap-2 group cursor-pointer relative h-full justify-end"
              >
                {/* Bar */}
                <div
                  className="w-full rounded-t-md transition-all duration-200 relative flex flex-col justify-end"
                  style={{ height: `${heightPercent}%` }}
                >
                  <div
                    className={cn(
                      "w-full h-full rounded-t-md transition-colors",
                      value === 0
                        ? "bg-dairy-subtle/60"
                        : isDawn
                          ? item.highlight
                            ? "bg-primary group-hover:bg-primary-container"
                            : "bg-primary/80 group-hover:bg-primary"
                          : "bg-secondary/70 group-hover:bg-secondary"
                    )}
                  >
                    {value > 0 && item.highlight && (
                      <div className="w-full h-1.5 bg-secondary rounded-t" />
                    )}
                  </div>

                  {/* Tooltip */}
                  <div
                    className={cn(
                      "absolute -top-8 left-1/2 -translate-x-1/2 bg-primary text-white text-[10px] px-2 py-0.5 rounded-md font-mono whitespace-nowrap shadow-md pointer-events-none transition-opacity z-10",
                      isHovered ? "opacity-100" : "opacity-0"
                    )}
                  >
                    {value} orders {isDawn ? "(Morning)" : "(Intake)"}
                  </div>
                </div>

                {/* Time Label */}
                <span
                  className={cn(
                    "text-[10px] sm:text-[11px] font-mono",
                    item.highlight
                      ? "font-bold text-primary"
                      : "text-muted-foreground"
                  )}
                >
                  {item.time}
                </span>
              </div>
            );
          })}
        </div>
        )}

        {/* Status Distribution Progress Bar */}
        <div className="mt-5 pt-4 border-t border-dairy-subtle">
          <div className="flex justify-between items-center mb-2">
            <span className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">
              Order Status Breakdown ({totalOrders} Active Orders)
            </span>
            <span className="text-xs font-mono text-primary font-bold">
              Delivered: {deliveredPct}% Complete
            </span>
          </div>

          {/* Stacked Progress Strip */}
          <div className="h-3.5 w-full rounded-full bg-dairy-surface-low flex overflow-hidden border border-dairy-subtle">
            {statusDist.map((segment) => (
              <div
                key={segment.name}
                className="h-full transition-all"
                style={{
                  width: `${segment.percentage}%`,
                  backgroundColor: segment.color,
                }}
                title={`${segment.name}: ${segment.percentage}% (${segment.count} orders)`}
              />
            ))}
          </div>

          {/* Legends */}
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mt-3 text-xs">
            {statusDist.map((segment) => (
              <div key={segment.name} className="flex items-center gap-1.5">
                <span
                  className="w-2.5 h-2.5 rounded-full shrink-0"
                  style={{ backgroundColor: segment.color }}
                />
                <span className="text-dairy-dark font-medium">
                  {segment.name} ({segment.percentage}%)
                </span>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

