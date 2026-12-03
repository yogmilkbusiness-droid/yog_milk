"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import {
  CalendarClock,
  Clock,
  ShieldCheck,
  AlertCircle,
  Plus,
  Trash2,
  CheckCircle2,
  Calendar,
  ArrowRight,
  X,
  RefreshCw,
  Edit2,
  Save,
} from "lucide-react";
import { PageHeading } from "@/components/layout/PageHeading";
import {
  ClosureType,
  DaySchedule,
  GateCalculationResult,
  OrderingScheduleConfig,
  ScheduledException,
} from "@/lib/contracts/schedule";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { SupabaseScheduleRepository } from "@/lib/repositories/schedule-repository";
import {
  calculateLiveGateStatus,
  ScheduleService,
} from "@/lib/services/schedule-service";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { cn } from "@/lib/utils";

export default function OrderingSchedulePage() {
  const { permissions } = useAdminAuth();
  const canManage = Boolean(permissions?.canManageSchedule);

  const scheduleService = useMemo(
    () =>
      new ScheduleService(
        new SupabaseScheduleRepository(createSupabaseBrowserClient())
      ),
    []
  );

  const [config, setConfig] = useState<OrderingScheduleConfig | null>(null);
  const [draftWeeklyDays, setDraftWeeklyDays] = useState<DaySchedule[]>([]);
  const [hasUnsavedChanges, setHasUnsavedChanges] = useState(false);

  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [isSavingWeekly, setIsSavingWeekly] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [weeklyError, setWeeklyError] = useState<string | null>(null);

  // Virtual Clock Simulator for testing Open/Closed states
  const [simulationMode, setSimulationMode] = useState<
    "LIVE" | "MORNING_OPEN" | "NIGHT_CLOSED" | "EXCEPTION_CLOSED"
  >("LIVE");

  // Add / Edit Exception Modal
  const [isExceptionModalOpen, setIsExceptionModalOpen] = useState(false);
  const [editingExceptionId, setEditingExceptionId] = useState<string | null>(
    null
  );
  const [excDate, setExcDate] = useState("");
  const [excName, setExcName] = useState("");
  const [excReason, setExcReason] = useState("");
  const [excType, setExcType] = useState<ClosureType>("HOLIDAY");
  const [excError, setExcError] = useState<string | null>(null);
  const [isSubmittingExc, setIsSubmittingExc] = useState(false);
  const [deletingExcId, setDeletingExcId] = useState<string | null>(null);

  // Toast feedback
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [toastIsError, setToastIsError] = useState(false);

  const showToast = useCallback((msg: string, isError = false) => {
    setToastMessage(msg);
    setToastIsError(isError);
    setTimeout(() => {
      setToastMessage(null);
    }, 3500);
  }, []);

  const loadSchedule = useCallback(
    async (background = false) => {
      if (background) {
        setIsRefreshing(true);
      } else {
        setIsLoading(true);
      }
      setLoadError(null);
      try {
        const liveConfig = await scheduleService.getSchedule();
        setConfig(liveConfig);
        setDraftWeeklyDays(liveConfig.weeklyDays);
        setHasUnsavedChanges(false);
        setWeeklyError(null);
      } catch (err) {
        setLoadError(
          err instanceof Error
            ? err.message
            : "Failed to load ordering schedule from Supabase."
        );
      } finally {
        setIsLoading(false);
        setIsRefreshing(false);
      }
    },
    [scheduleService]
  );

  useEffect(() => {
    void loadSchedule(false);
  }, [loadSchedule]);

  const effectiveConfig = useMemo<OrderingScheduleConfig | null>(() => {
    if (!config) return null;
    return {
      ...config,
      weeklyDays: draftWeeklyDays.length === 7 ? draftWeeklyDays : config.weeklyDays,
      applicableDays: (draftWeeklyDays.length === 7
        ? draftWeeklyDays
        : config.weeklyDays
      )
        .filter((d) => d.enabled)
        .map((d) => d.day),
    };
  }, [config, draftWeeklyDays]);

  const simulatedDate = useMemo(() => {
    const d = new Date();
    if (simulationMode === "MORNING_OPEN") {
      d.setHours(10, 30, 0, 0);
    } else if (simulationMode === "NIGHT_CLOSED") {
      d.setHours(20, 15, 0, 0);
    } else if (
      simulationMode === "EXCEPTION_CLOSED" &&
      effectiveConfig &&
      effectiveConfig.scheduledExceptions.length > 0
    ) {
      const [y, m, dt] = effectiveConfig.scheduledExceptions[0].date
        .split("-")
        .map(Number);
      d.setFullYear(y, m - 1, dt);
      d.setHours(11, 0, 0, 0);
    }
    return d;
  }, [simulationMode, effectiveConfig]);

  const gateStatus: GateCalculationResult | null = useMemo(() => {
    if (!effectiveConfig) return null;
    return calculateLiveGateStatus(effectiveConfig, simulatedDate);
  }, [effectiveConfig, simulatedDate]);

  const toggleDayEnabled = (dayCode: DaySchedule["dayCode"]) => {
    if (!canManage) return;
    setWeeklyError(null);
    setDraftWeeklyDays((prev) =>
      prev.map((d) =>
        d.dayCode === dayCode ? { ...d, enabled: !d.enabled } : d
      )
    );
    setHasUnsavedChanges(true);
  };

  const handleTimeChange = (
    dayCode: DaySchedule["dayCode"],
    field: "openTime" | "closeTime",
    val: string
  ) => {
    if (!canManage) return;
    setWeeklyError(null);
    setDraftWeeklyDays((prev) =>
      prev.map((d) => (d.dayCode === dayCode ? { ...d, [field]: val } : d))
    );
    setHasUnsavedChanges(true);
  };

  const handleSaveWeeklySchedule = async () => {
    if (!canManage || !config?.id || isSavingWeekly) return;
    setWeeklyError(null);
    setIsSavingWeekly(true);
    try {
      const updated = await scheduleService.saveWeeklySchedule(
        config.id,
        draftWeeklyDays,
        config.cutoffBufferMinutes
      );
      setConfig(updated);
      setDraftWeeklyDays(updated.weeklyDays);
      setHasUnsavedChanges(false);
      showToast("Weekly ordering schedule saved to Supabase.");
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : "Failed to save weekly schedule.";
      setWeeklyError(msg);
      showToast(msg, true);
    } finally {
      setIsSavingWeekly(false);
    }
  };

  const handleDiscardWeeklyChanges = () => {
    if (!config) return;
    setDraftWeeklyDays(config.weeklyDays);
    setHasUnsavedChanges(false);
    setWeeklyError(null);
  };

  const openAddExceptionModal = () => {
    if (!canManage) return;
    setEditingExceptionId(null);
    setExcDate("");
    setExcName("");
    setExcReason("");
    setExcType("HOLIDAY");
    setExcError(null);
    setIsExceptionModalOpen(true);
  };

  const openEditExceptionModal = (exc: ScheduledException) => {
    if (!canManage) return;
    setEditingExceptionId(exc.id);
    setExcDate(exc.date);
    setExcName(exc.name);
    setExcReason(exc.reason);
    setExcType(exc.closureType ?? "HOLIDAY");
    setExcError(null);
    setIsExceptionModalOpen(true);
  };

  const handleSubmitException = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canManage || !config?.id || isSubmittingExc) return;

    setExcError(null);
    setIsSubmittingExc(true);
    try {
      const updated = editingExceptionId
        ? await scheduleService.updateException(editingExceptionId, {
            date: excDate,
            name: excName,
            reason: excReason,
            closureType: excType,
          })
        : await scheduleService.addException(config.id, {
            date: excDate,
            name: excName,
            reason: excReason,
            closureType: excType,
          });

      setConfig(updated);
      setIsExceptionModalOpen(false);
      showToast(
        editingExceptionId
          ? "Scheduled closure updated."
          : "Closed date added to schedule."
      );
    } catch (err) {
      setExcError(
        err instanceof Error ? err.message : "Failed to save scheduled closure."
      );
    } finally {
      setIsSubmittingExc(false);
    }
  };

  const handleRemoveException = async (id: string, name: string) => {
    if (!canManage || deletingExcId) return;
    const confirmed = window.confirm(
      `Remove scheduled closure "${name}"? Normal weekly hours will apply on that date.`
    );
    if (!confirmed) return;

    setDeletingExcId(id);
    try {
      const updated = await scheduleService.removeException(id);
      setConfig(updated);
      showToast(`Removed closed date: ${name}`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to remove closure.",
        true
      );
    } finally {
      setDeletingExcId(null);
    }
  };

  if (isLoading) {
    return (
      <div className="p-8 max-w-[1400px] mx-auto space-y-6 animate-pulse">
        <div className="h-8 w-64 bg-slate-200 rounded-lg" />
        <div className="h-44 bg-slate-100 rounded-2xl" />
        <div className="h-80 bg-white border border-slate-200 rounded-2xl" />
      </div>
    );
  }

  if (loadError || !config || !gateStatus) {
    return (
      <div className="p-8 max-w-lg mx-auto my-8 bg-white rounded-2xl border border-rose-200 p-8 text-center space-y-4">
        <AlertCircle className="w-8 h-8 text-rose-600 mx-auto" />
        <h2 className="font-serif text-lg font-bold text-rose-900">
          Unable to Load Ordering Schedule
        </h2>
        <p className="text-xs text-rose-700">
          {loadError || "Ordering schedule data is unavailable."}
        </p>
        <button
          type="button"
          onClick={() => void loadSchedule(false)}
          className="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-[#051256] text-white text-xs font-bold"
        >
          <RefreshCw className="w-3.5 h-3.5" />
          <span>Retry</span>
        </button>
      </div>
    );
  }

  return (
    <div className="p-8 max-w-[1400px] mx-auto space-y-7">
      {/* Toast Feedback */}
      {toastMessage && (
        <div
          className={cn(
            "fixed bottom-6 right-6 z-50 text-white px-5 py-3 rounded-xl shadow-xl flex items-center gap-3 border border-white/20 animate-in fade-in slide-in-from-bottom-4",
            toastIsError ? "bg-rose-700" : "bg-[#051256]"
          )}
        >
          {toastIsError ? (
            <AlertCircle className="w-5 h-5 text-white shrink-0" />
          ) : (
            <CheckCircle2 className="w-5 h-5 text-emerald-400 shrink-0" />
          )}
          <span className="text-sm font-medium">{toastMessage}</span>
        </div>
      )}

      {/* Page Heading */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <PageHeading
          title="Ordering Schedule & Operational Gate"
          description="Automated recurring ordering window configuration and calendar exception management."
          breadcrumbs={[
            { label: "Dashboard", href: "/" },
            { label: "Ordering Schedule" },
          ]}
        />

        <div className="flex items-center gap-3 shrink-0">
          {!canManage && (
            <span className="px-3 py-1.5 rounded-xl bg-slate-100 border border-slate-200 text-xs font-semibold text-slate-600">
              Read-only Schedule Access
            </span>
          )}
          <button
            type="button"
            disabled={isRefreshing}
            onClick={() => void loadSchedule(true)}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl border border-slate-200 bg-white text-xs font-bold text-[#051256] hover:bg-slate-50 disabled:opacity-50"
          >
            <RefreshCw
              className={cn("w-3.5 h-3.5", isRefreshing && "animate-spin")}
            />
            <span>Refresh</span>
          </button>
        </div>
      </div>

      {/* 1. DYNAMIC OPERATIONAL GATE STATUS BANNER (Rule 4.1) */}
      <div
        className={cn(
          "rounded-2xl p-6 border shadow-sm transition-all relative overflow-hidden",
          gateStatus.isOpen
            ? "bg-[#E3F6EC] border-[#1F9D63]/30 text-[#0E4A2D]"
            : "bg-[#FFF4DB] border-[#E8A317]/40 text-[#7A4F00]"
        )}
      >
        <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-6 relative z-10">
          <div className="space-y-2">
            <div className="flex items-center gap-3">
              <span
                className={cn(
                  "inline-flex items-center gap-2 px-3 py-1 rounded-full text-xs font-bold uppercase tracking-wider shadow-xs",
                  gateStatus.isOpen
                    ? "bg-[#1F9D63] text-white"
                    : "bg-[#E8A317] text-white"
                )}
              >
                <span className="w-2 h-2 rounded-full bg-white animate-pulse" />
                {gateStatus.isOpen
                  ? "GATE IS CURRENTLY OPEN"
                  : "GATE IS CURRENTLY CLOSED"}
              </span>
              <span className="text-xs font-medium opacity-80">
                Timezone: {config.timezone} · Active Day:{" "}
                {gateStatus.currentDayName}
              </span>
            </div>

            <h2 className="text-2xl font-serif font-bold tracking-tight text-slate-900">
              {gateStatus.isOpen
                ? `Ordering Open — Closes ${gateStatus.nextClosingFormatted}`
                : `Ordering Closed — Next Open: ${gateStatus.nextOpeningFormatted}`}
            </h2>

            <p className="text-xs max-w-2xl text-slate-700 leading-relaxed">
              {gateStatus.isOpen
                ? "Shops can view milk & dairy stock and send orders for tomorrow morning delivery."
                : gateStatus.activeClosureReason ||
                  "Ordering is paused right now. Shops will see a message until the next opening time."}
            </p>
          </div>

          {/* Virtual Clock & Test Simulator Widget */}
          <div className="bg-white/80 backdrop-blur-sm p-4 rounded-xl border border-black/10 shrink-0 space-y-2.5">
            <div className="flex items-center justify-between gap-3 text-xs font-bold text-slate-800">
              <span className="flex items-center gap-1.5">
                <Clock className="w-3.5 h-3.5 text-[#051256]" />
                Virtual Clock Test Simulator
              </span>
              <span className="text-[10px] px-1.5 py-0.5 rounded bg-slate-100 font-mono">
                {gateStatus.currentTimeString} IST
              </span>
            </div>
            <p className="text-[11px] text-slate-500">
              Simulate daytime/nighttime to verify live retailer gate behavior:
            </p>
            <div className="grid grid-cols-2 gap-1.5">
              <button
                type="button"
                onClick={() => setSimulationMode("LIVE")}
                className={cn(
                  "px-2.5 py-1.5 rounded-lg text-xs font-medium transition-all text-left",
                  simulationMode === "LIVE"
                    ? "bg-[#051256] text-white font-semibold"
                    : "bg-slate-100 text-slate-700 hover:bg-slate-200"
                )}
              >
                Live Device Clock
              </button>
              <button
                type="button"
                onClick={() => setSimulationMode("MORNING_OPEN")}
                className={cn(
                  "px-2.5 py-1.5 rounded-lg text-xs font-medium transition-all text-left",
                  simulationMode === "MORNING_OPEN"
                    ? "bg-[#1F9D63] text-white font-semibold"
                    : "bg-slate-100 text-slate-700 hover:bg-slate-200"
                )}
              >
                10:30 AM (Open)
              </button>
              <button
                type="button"
                onClick={() => setSimulationMode("NIGHT_CLOSED")}
                className={cn(
                  "px-2.5 py-1.5 rounded-lg text-xs font-medium transition-all text-left",
                  simulationMode === "NIGHT_CLOSED"
                    ? "bg-[#E8A317] text-white font-semibold"
                    : "bg-slate-100 text-slate-700 hover:bg-slate-200"
                )}
              >
                08:15 PM (Closed)
              </button>
              <button
                type="button"
                onClick={() => setSimulationMode("EXCEPTION_CLOSED")}
                className={cn(
                  "px-2.5 py-1.5 rounded-lg text-xs font-medium transition-all text-left",
                  simulationMode === "EXCEPTION_CLOSED"
                    ? "bg-rose-700 text-white font-semibold"
                    : "bg-slate-100 text-slate-700 hover:bg-slate-200"
                )}
              >
                Holiday Exception
              </button>
            </div>
          </div>
        </div>

        {/* Strict Rule 4.1 Notice */}
        <div className="mt-4 pt-3.5 border-t border-black/10 flex items-center gap-2 text-xs text-slate-600">
          <ShieldCheck className="w-4 h-4 text-[#051256] shrink-0" />
          <span>
            <strong>Automatic Schedule Only (No Manual Switch):</strong>{" "}
            Ordering opens and closes automatically using daily opening hours
            and closed holiday dates below.
          </span>
        </div>
      </div>

      {/* 2. WEEKLY ORDERING SCHEDULE */}
      <section className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-5">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div>
            <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
              <Calendar className="w-4 h-4 text-[#051256]" />
              Weekly Ordering Hours &amp; Morning Delivery Days
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              Set daily opening and closing times for shop orders (
              {config.timezone}).
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <div className="flex items-center gap-2 text-xs font-medium text-slate-600 bg-slate-50 px-3 py-1.5 rounded-xl border border-slate-200">
              <span>Cutoff Buffer:</span>
              <strong className="text-slate-900 font-bold">
                {config.cutoffBufferMinutes} mins
              </strong>
            </div>

            {canManage && hasUnsavedChanges && (
              <>
                <button
                  type="button"
                  disabled={isSavingWeekly}
                  onClick={handleDiscardWeeklyChanges}
                  className="px-3 py-1.5 rounded-xl border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50 disabled:opacity-50"
                >
                  Discard
                </button>
                <button
                  type="button"
                  disabled={isSavingWeekly}
                  onClick={() => void handleSaveWeeklySchedule()}
                  className="inline-flex items-center gap-1.5 px-4 py-1.5 rounded-xl bg-[#051256] hover:bg-[#051256]/90 text-white text-xs font-bold shadow-xs disabled:opacity-50"
                >
                  <Save className="w-3.5 h-3.5" />
                  <span>
                    {isSavingWeekly ? "Saving..." : "Save Weekly Schedule"}
                  </span>
                </button>
              </>
            )}
          </div>
        </div>

        {weeklyError && (
          <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
            <AlertCircle className="w-4 h-4 text-rose-600 shrink-0 mt-0.5" />
            <span>{weeklyError}</span>
          </div>
        )}

        <div className="overflow-x-auto">
          <table className="w-full text-left border-collapse">
            <thead>
              <tr className="border-b border-slate-200 text-[11px] font-bold uppercase tracking-wider text-slate-500 bg-slate-50/60">
                <th className="py-3 px-4">Weekday</th>
                <th className="py-3 px-4">Ordering Gate</th>
                <th className="py-3 px-4">Opening Time</th>
                <th className="py-3 px-4">Closing Time</th>
                <th className="py-3 px-4">Linked Delivery Dispatch</th>
                <th className="py-3 px-4">Target Slot</th>
                <th className="py-3 px-4 text-right">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 text-xs">
              {draftWeeklyDays.map((day) => {
                const isToday = day.day === gateStatus.currentDayName;
                const invalidWindow =
                  day.enabled && day.openTime >= day.closeTime;
                return (
                  <tr
                    key={day.dayCode}
                    className={cn(
                      "hover:bg-slate-50/70 transition-colors",
                      isToday && "bg-blue-50/40",
                      invalidWindow && "bg-rose-50/50"
                    )}
                  >
                    <td className="py-3.5 px-4 font-semibold text-slate-900 flex items-center gap-2">
                      <span>{day.day}</span>
                      {isToday && (
                        <span className="px-1.5 py-0.5 rounded text-[10px] font-bold bg-[#051256] text-white">
                          Today
                        </span>
                      )}
                    </td>
                    <td className="py-3.5 px-4">
                      <button
                        type="button"
                        disabled={!canManage || isSavingWeekly}
                        onClick={() => toggleDayEnabled(day.dayCode)}
                        className={cn(
                          "relative inline-flex h-5 w-9 shrink-0 rounded-full border-2 border-transparent transition-colors duration-200 ease-in-out focus:outline-none disabled:opacity-60",
                          canManage ? "cursor-pointer" : "cursor-default",
                          day.enabled ? "bg-[#1F9D63]" : "bg-slate-300"
                        )}
                      >
                        <span
                          className={cn(
                            "pointer-events-none inline-block h-4 w-4 transform rounded-full bg-white shadow-lg ring-0 transition duration-200 ease-in-out",
                            day.enabled ? "translate-x-4" : "translate-x-0"
                          )}
                        />
                      </button>
                    </td>
                    <td className="py-3.5 px-4">
                      <input
                        type="time"
                        value={day.openTime}
                        disabled={!canManage || !day.enabled || isSavingWeekly}
                        onChange={(e) =>
                          handleTimeChange(
                            day.dayCode,
                            "openTime",
                            e.target.value
                          )
                        }
                        className="px-2.5 py-1 rounded-lg border border-slate-200 bg-white text-xs font-mono disabled:opacity-50"
                      />
                    </td>
                    <td className="py-3.5 px-4">
                      <input
                        type="time"
                        value={day.closeTime}
                        disabled={!canManage || !day.enabled || isSavingWeekly}
                        onChange={(e) =>
                          handleTimeChange(
                            day.dayCode,
                            "closeTime",
                            e.target.value
                          )
                        }
                        className="px-2.5 py-1 rounded-lg border border-slate-200 bg-white text-xs font-mono disabled:opacity-50"
                      />
                    </td>
                    <td className="py-3.5 px-4 font-medium text-slate-700">
                      <span className="flex items-center gap-1.5">
                        <ArrowRight className="w-3.5 h-3.5 text-slate-400" />
                        {day.dispatchDay}
                      </span>
                    </td>
                    <td className="py-3.5 px-4 font-mono text-slate-600">
                      {day.dispatchSlot}
                    </td>
                    <td className="py-3.5 px-4 text-right">
                      {invalidWindow ? (
                        <span className="px-2 py-0.5 rounded text-[11px] font-semibold bg-rose-100 text-rose-800 border border-rose-200">
                          Open must be &lt; Close
                        </span>
                      ) : (
                        <span
                          className={cn(
                            "px-2 py-0.5 rounded text-[11px] font-semibold",
                            day.enabled
                              ? "bg-emerald-50 text-emerald-800 border border-emerald-200"
                              : "bg-slate-100 text-slate-600 border border-slate-200"
                          )}
                        >
                          {day.enabled
                            ? "Scheduled Active"
                            : "Day Off / Closed"}
                        </span>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </section>

      {/* 3. SCHEDULED HOLIDAY & EXCEPTION CLOSURES */}
      <section className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-5">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 border-b border-slate-100 pb-4">
          <div>
            <h2 className="text-base font-bold text-slate-900 flex items-center gap-2">
              <CalendarClock className="w-4 h-4 text-[#051256]" />
              Scheduled Exception Closures &amp; Chilling Hub Holidays
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              Specific dates where the ordering window is completely closed for
              sanitization, maintenance, or regional festivals.
            </p>
          </div>
          {canManage && (
            <button
              type="button"
              onClick={openAddExceptionModal}
              className="px-4 py-2 bg-[#051256] text-white rounded-xl text-xs font-semibold hover:bg-[#051256]/90 transition-all flex items-center gap-2 shadow-xs shrink-0"
            >
              <Plus className="w-4 h-4" />
              <span>Add Scheduled Closure</span>
            </button>
          )}
        </div>

        {config.scheduledExceptions.length === 0 ? (
          <div className="p-8 text-center text-slate-500 text-xs bg-slate-50 rounded-xl">
            No holiday exceptions currently scheduled. Daily recurring windows
            apply.
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {config.scheduledExceptions.map((exc) => (
              <div
                key={exc.id}
                className="p-4 rounded-xl border border-slate-200 bg-slate-50/50 hover:bg-white hover:shadow-xs transition-all flex flex-col justify-between space-y-3"
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="space-y-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="px-2 py-0.5 rounded text-[10px] font-mono font-bold bg-[#E8A317]/15 text-[#7A4F00] border border-[#E8A317]/30">
                        {exc.date}
                      </span>
                      {exc.closureType && (
                        <span className="px-1.5 py-0.5 rounded text-[10px] font-mono bg-slate-100 text-slate-600 border border-slate-200">
                          {exc.closureType}
                        </span>
                      )}
                      <span className="text-[10px] uppercase font-bold text-slate-400">
                        {exc.status}
                      </span>
                    </div>
                    <h3 className="text-xs font-bold text-slate-900">
                      {exc.name}
                    </h3>
                    <p className="text-[11px] text-slate-600 leading-relaxed">
                      {exc.reason}
                    </p>
                  </div>
                  {canManage && (
                    <div className="flex items-center gap-1 shrink-0">
                      <button
                        type="button"
                        onClick={() => openEditExceptionModal(exc)}
                        className="p-1.5 rounded-lg text-slate-400 hover:text-[#051256] hover:bg-slate-100 transition-colors"
                        title="Edit closure"
                      >
                        <Edit2 className="w-4 h-4" />
                      </button>
                      <button
                        type="button"
                        disabled={deletingExcId === exc.id}
                        onClick={() =>
                          void handleRemoveException(exc.id, exc.name)
                        }
                        className="p-1.5 rounded-lg text-slate-400 hover:text-rose-600 hover:bg-rose-50 transition-colors disabled:opacity-50"
                        title="Remove exception"
                      >
                        <Trash2 className="w-4 h-4" />
                      </button>
                    </div>
                  )}
                </div>
                <div className="pt-2 border-t border-slate-200/60 flex items-center justify-between text-[11px] text-slate-500">
                  <span>Ordering Window: Closed All Day</span>
                  <span className="text-slate-600 font-medium">
                    Overrides Weekly Hours
                  </span>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>

      {/* 4. MODAL: ADD / EDIT EXCEPTION CLOSURE */}
      {canManage && isExceptionModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/50 backdrop-blur-xs animate-in fade-in">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-2xl border border-slate-200 space-y-5">
            <div className="flex items-center justify-between border-b border-slate-100 pb-3">
              <h3 className="text-sm font-bold text-slate-900 flex items-center gap-2">
                <CalendarClock className="w-4 h-4 text-[#051256]" />
                {editingExceptionId
                  ? "Edit Scheduled Closure"
                  : "Schedule Holiday or Hub Closure"}
              </h3>
              <button
                type="button"
                disabled={isSubmittingExc}
                onClick={() => setIsExceptionModalOpen(false)}
                className="p-1 rounded-lg text-slate-400 hover:text-slate-700 disabled:opacity-50"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {excError && (
              <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
                <AlertCircle className="w-4 h-4 text-rose-600 shrink-0 mt-0.5" />
                <span>{excError}</span>
              </div>
            )}

            <form onSubmit={handleSubmitException} className="space-y-4">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-700 mb-1">
                    Closure Date
                  </label>
                  <input
                    type="date"
                    required
                    disabled={isSubmittingExc}
                    value={excDate}
                    onChange={(e) => setExcDate(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-200 text-xs focus:outline-none focus:border-[#051256]"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-700 mb-1">
                    Closure Type
                  </label>
                  <select
                    value={excType}
                    disabled={isSubmittingExc}
                    onChange={(e) => setExcType(e.target.value as ClosureType)}
                    className="w-full px-3 py-2 rounded-xl border border-slate-200 text-xs bg-white focus:outline-none focus:border-[#051256]"
                  >
                    <option value="HOLIDAY">HOLIDAY</option>
                    <option value="MAINTENANCE">MAINTENANCE</option>
                    <option value="SPECIAL_EVENT">SPECIAL_EVENT</option>
                  </select>
                </div>
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700 mb-1">
                  Closure Title / Occasion
                </label>
                <input
                  type="text"
                  required
                  disabled={isSubmittingExc}
                  placeholder="e.g. Diwali Sanitization & Cold-Chain Maintenance"
                  value={excName}
                  onChange={(e) => setExcName(e.target.value)}
                  className="w-full px-3 py-2 rounded-xl border border-slate-200 text-xs focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-700 mb-1">
                  Operational Reason (Visible to Retailers)
                </label>
                <textarea
                  rows={3}
                  required
                  disabled={isSubmittingExc}
                  placeholder="e.g. Annual chilling vat calibration. Deliveries resume normal schedule next dawn."
                  value={excReason}
                  onChange={(e) => setExcReason(e.target.value)}
                  className="w-full px-3 py-2 rounded-xl border border-slate-200 text-xs focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div className="flex items-center justify-end gap-3 pt-3 border-t border-slate-100">
                <button
                  type="button"
                  disabled={isSubmittingExc}
                  onClick={() => setIsExceptionModalOpen(false)}
                  className="px-4 py-2 rounded-xl border border-slate-200 text-xs font-semibold text-slate-700 hover:bg-slate-50 disabled:opacity-50"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isSubmittingExc}
                  className="px-4 py-2 rounded-xl bg-[#051256] text-white text-xs font-semibold hover:bg-[#051256]/90 disabled:opacity-50"
                >
                  {isSubmittingExc
                    ? "Saving..."
                    : editingExceptionId
                    ? "Save Closure Changes"
                    : "Confirm & Save Exception"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
