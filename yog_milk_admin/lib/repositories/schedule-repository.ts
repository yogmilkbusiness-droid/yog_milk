import { SupabaseClient } from "@supabase/supabase-js";
import {
  DaySchedule,
  LiveScheduleRepository,
  OrderingScheduleConfig,
  OrderingScheduleExceptionRow,
  OrderingScheduleRow,
  ScheduleExceptionInput,
  ScheduledException,
} from "@/lib/contracts/schedule";

export type ScheduleErrorCode =
  | "UNAUTHENTICATED"
  | "FORBIDDEN"
  | "NOT_FOUND"
  | "VALIDATION_ERROR"
  | "CONFLICT"
  | "NETWORK_ERROR"
  | "DATABASE_ERROR";

export class ScheduleError extends Error {
  public readonly code: ScheduleErrorCode;

  constructor(code: ScheduleErrorCode, message: string) {
    super(message);
    this.name = "ScheduleError";
    this.code = code;
  }
}

const WEEKDAY_TEMPLATES: Array<{
  isoDow: number;
  day: string;
  dayCode: DaySchedule["dayCode"];
  dispatchDay: string;
}> = [
  { isoDow: 1, day: "Monday", dayCode: "MON", dispatchDay: "Tuesday Dawn" },
  { isoDow: 2, day: "Tuesday", dayCode: "TUE", dispatchDay: "Wednesday Dawn" },
  { isoDow: 3, day: "Wednesday", dayCode: "WED", dispatchDay: "Thursday Dawn" },
  { isoDow: 4, day: "Thursday", dayCode: "THU", dispatchDay: "Friday Dawn" },
  { isoDow: 5, day: "Friday", dayCode: "FRI", dispatchDay: "Saturday Dawn" },
  { isoDow: 6, day: "Saturday", dayCode: "SAT", dispatchDay: "Sunday Dawn" },
  { isoDow: 7, day: "Sunday", dayCode: "SUN", dispatchDay: "Monday Dawn" },
];

function toHHMM(timeStr: string | null | undefined, fallback: string): string {
  if (!timeStr) return fallback;
  const match = String(timeStr).match(/^(\d{2}:\d{2})/);
  return match ? match[1] : fallback;
}

function getTodayIstDateString(): string {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Kolkata",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
}

function mapExceptionRow(
  row: OrderingScheduleExceptionRow,
  todayIst: string
): ScheduledException {
  let status: ScheduledException["status"] = "SCHEDULED";
  if (row.exception_date === todayIst) status = "ACTIVE";
  else if (row.exception_date < todayIst) status = "PASSED";

  return {
    id: row.id,
    date: row.exception_date,
    name: row.name,
    reason: row.reason,
    closureType: row.closure_type,
    status,
  };
}

function buildWeeklyDays(row: OrderingScheduleRow): DaySchedule[] {
  const defaultOpen = toHHMM(row.open_time, "07:00");
  const defaultClose = toHHMM(row.close_time, "17:00");
  const defaultSlot = row.next_dawn_dispatch_slot || "05:00 AM - 08:00 AM";
  const operatingSet = new Set(row.operating_days ?? [1, 2, 3, 4, 5, 6]);
  const storedMap = new Map<string, DaySchedule>();

  if (Array.isArray(row.weekly_days)) {
    for (const item of row.weekly_days) {
      if (item && typeof item.dayCode === "string") {
        storedMap.set(item.dayCode.toUpperCase(), item);
      }
    }
  }

  return WEEKDAY_TEMPLATES.map((tpl) => {
    const stored = storedMap.get(tpl.dayCode);
    if (stored) {
      return {
        day: tpl.day,
        dayCode: tpl.dayCode,
        enabled: Boolean(stored.enabled),
        openTime: toHHMM(stored.openTime, defaultOpen),
        closeTime: toHHMM(stored.closeTime, defaultClose),
        dispatchDay: stored.dispatchDay || tpl.dispatchDay,
        dispatchSlot: stored.dispatchSlot || defaultSlot,
      };
    }
    return {
      day: tpl.day,
      dayCode: tpl.dayCode,
      enabled: operatingSet.has(tpl.isoDow),
      openTime: defaultOpen,
      closeTime: defaultClose,
      dispatchDay: tpl.dispatchDay,
      dispatchSlot: defaultSlot,
    };
  });
}

function classifyError(error: {
  code?: string;
  message?: string;
  status?: number;
}): ScheduleError {
  const msg = error.message ?? "Unexpected schedule database error.";
  if (
    error.status === 401 ||
    /jwt|session|not authenticated|auth\.uid/i.test(msg)
  ) {
    return new ScheduleError(
      "UNAUTHENTICATED",
      "Your administrator session has expired or is not signed in."
    );
  }
  if (
    error.code === "42501" ||
    error.status === 403 ||
    /row-level security|permission denied|insufficient_privilege|unauthorized/i.test(
      msg
    )
  ) {
    return new ScheduleError(
      "FORBIDDEN",
      "Access denied: Only SUPER_ADMIN or DISPATCH_COORDINATOR can modify the ordering schedule."
    );
  }
  if (error.code === "23505") {
    return new ScheduleError(
      "CONFLICT",
      "A scheduled closure already exists for this date."
    );
  }
  if (error.code === "23514" || error.code === "22023") {
    return new ScheduleError("VALIDATION_ERROR", msg);
  }
  if (error.code === "P0002" || /not found/i.test(msg)) {
    return new ScheduleError("NOT_FOUND", msg);
  }
  if (/fetch|network|failed to fetch|timeout/i.test(msg)) {
    return new ScheduleError(
      "NETWORK_ERROR",
      "Network error while communicating with Supabase. Please retry."
    );
  }
  return new ScheduleError("DATABASE_ERROR", msg);
}

export class SupabaseScheduleRepository implements LiveScheduleRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private async ensureAuthenticatedUserId(): Promise<string> {
    const { data, error } = await this.supabase.auth.getUser();
    if (error || !data.user) {
      throw new ScheduleError(
        "UNAUTHENTICATED",
        "Sign in with an active administrator account to access ordering schedule."
      );
    }
    return data.user.id;
  }

  async getConfig(): Promise<OrderingScheduleConfig> {
    try {
      await this.ensureAuthenticatedUserId();

      const [scheduleRes, exceptionsRes] = await Promise.all([
        this.supabase
          .from("ordering_schedules")
          .select("*")
          .limit(1)
          .maybeSingle<OrderingScheduleRow>(),
        this.supabase
          .from("ordering_schedule_exceptions")
          .select("*")
          .order("exception_date", { ascending: true })
          .returns<OrderingScheduleExceptionRow[]>(),
      ]);

      if (scheduleRes.error) throw classifyError(scheduleRes.error);
      if (exceptionsRes.error) throw classifyError(exceptionsRes.error);

      if (!scheduleRes.data) {
        throw new ScheduleError(
          "NOT_FOUND",
          "Ordering schedule record is not initialized in the database."
        );
      }

      const row = scheduleRes.data;
      const weeklyDays = buildWeeklyDays(row);
      const todayIst = getTodayIstDateString();
      const scheduledExceptions = (exceptionsRes.data ?? []).map((exc) =>
        mapExceptionRow(exc, todayIst)
      );

      return {
        id: row.id,
        timezone: row.timezone || "Asia/Kolkata",
        openTime: toHHMM(row.open_time, "07:00"),
        closeTime: toHHMM(row.close_time, "17:00"),
        applicableDays: weeklyDays.filter((d) => d.enabled).map((d) => d.day),
        weeklyDays,
        specialClosures: scheduledExceptions.map((e) => ({
          date: e.date,
          reason: e.reason,
        })),
        scheduledExceptions,
        cutoffBufferMinutes: row.cutoff_buffer_minutes ?? 30,
        nextDawnDispatchSlot:
          row.next_dawn_dispatch_slot || "05:00 AM - 08:00 AM",
        lastModifiedBy: row.updated_by ?? undefined,
        lastModifiedAt: row.updated_at,
      };
    } catch (err) {
      if (err instanceof ScheduleError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateWeeklySchedule(
    scheduleId: string,
    weeklyDays: DaySchedule[],
    cutoffBufferMinutes?: number
  ): Promise<OrderingScheduleConfig> {
    try {
      const userId = await this.ensureAuthenticatedUserId();

      const operatingDays: number[] = [];
      for (const tpl of WEEKDAY_TEMPLATES) {
        const match = weeklyDays.find((d) => d.dayCode === tpl.dayCode);
        if (match?.enabled) {
          operatingDays.push(tpl.isoDow);
        }
      }

      const firstEnabled = weeklyDays.find((d) => d.enabled);
      const fallbackOpen = firstEnabled ? firstEnabled.openTime : "07:00";
      const fallbackClose = firstEnabled ? firstEnabled.closeTime : "17:00";

      const payload: Record<string, unknown> = {
        operating_days: operatingDays,
        weekly_days: weeklyDays,
        open_time: `${fallbackOpen}:00`,
        close_time: `${fallbackClose}:00`,
        updated_by: userId,
      };
      if (cutoffBufferMinutes !== undefined) {
        payload.cutoff_buffer_minutes = cutoffBufferMinutes;
      }

      const { data, error } = await this.supabase
        .from("ordering_schedules")
        .update(payload)
        .eq("id", scheduleId)
        .select("id")
        .maybeSingle<{ id: string }>();

      if (error) throw classifyError(error);
      if (!data) {
        throw new ScheduleError(
          "FORBIDDEN",
          "Unable to update schedule. Check permissions or schedule ID."
        );
      }

      return this.getConfig();
    } catch (err) {
      if (err instanceof ScheduleError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async addException(
    scheduleId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig> {
    try {
      const userId = await this.ensureAuthenticatedUserId();

      const { error } = await this.supabase
        .from("ordering_schedule_exceptions")
        .insert({
          schedule_id: scheduleId,
          exception_date: input.date,
          name: input.name.trim(),
          reason: input.reason.trim(),
          closure_type: input.closureType ?? "HOLIDAY",
          created_by: userId,
        });

      if (error) throw classifyError(error);
      return this.getConfig();
    } catch (err) {
      if (err instanceof ScheduleError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async updateException(
    exceptionId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig> {
    try {
      await this.ensureAuthenticatedUserId();

      const { data, error } = await this.supabase
        .from("ordering_schedule_exceptions")
        .update({
          exception_date: input.date,
          name: input.name.trim(),
          reason: input.reason.trim(),
          closure_type: input.closureType ?? "HOLIDAY",
        })
        .eq("id", exceptionId)
        .select("id")
        .maybeSingle<{ id: string }>();

      if (error) throw classifyError(error);
      if (!data) {
        throw new ScheduleError(
          "NOT_FOUND",
          "Closure not found or permission denied."
        );
      }
      return this.getConfig();
    } catch (err) {
      if (err instanceof ScheduleError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  async removeException(exceptionId: string): Promise<OrderingScheduleConfig> {
    try {
      await this.ensureAuthenticatedUserId();

      const { error } = await this.supabase
        .from("ordering_schedule_exceptions")
        .delete()
        .eq("id", exceptionId);

      if (error) throw classifyError(error);
      return this.getConfig();
    } catch (err) {
      if (err instanceof ScheduleError) throw err;
      throw classifyError({
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }
}
