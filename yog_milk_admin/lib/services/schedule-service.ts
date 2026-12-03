import { z } from "zod";
import {
  DaySchedule,
  GateCalculationResult,
  LiveScheduleRepository,
  OrderingScheduleConfig,
  ScheduleExceptionInput,
} from "@/lib/contracts/schedule";
import { ScheduleError } from "@/lib/repositories/schedule-repository";

const uuidSchema = z.string().uuid("Invalid identifier format.");
const timeRegex = /^([01]\d|2[0-3]):([0-5]\d)$/;
const dateRegex = /^\d{4}-\d{2}-\d{2}$/;

export const dayScheduleSchema = z
  .object({
    day: z.string().min(1),
    dayCode: z.enum(["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]),
    enabled: z.boolean(),
    openTime: z.string().regex(timeRegex, "Opening time must be HH:MM."),
    closeTime: z.string().regex(timeRegex, "Closing time must be HH:MM."),
    dispatchDay: z.string(),
    dispatchSlot: z.string(),
  })
  .refine((d) => !d.enabled || d.openTime < d.closeTime, {
    message: "Opening time must be earlier than closing time for enabled days.",
  });

export const scheduleExceptionSchema = z.object({
  date: z.string().regex(dateRegex, "Select a valid closure date (YYYY-MM-DD)."),
  name: z.string().trim().min(2, "Closure title must be at least 2 characters."),
  reason: z
    .string()
    .trim()
    .min(3, "Operational reason must be at least 3 characters."),
  closureType: z
    .enum(["HOLIDAY", "MAINTENANCE", "SPECIAL_EVENT"])
    .optional(),
});

const SCHEDULE_UPDATED_EVENT = "yog-schedule-updated";

export function notifyScheduleUpdated(): void {
  if (typeof window !== "undefined") {
    window.dispatchEvent(new CustomEvent(SCHEDULE_UPDATED_EVENT));
  }
}

export function subscribeScheduleUpdated(callback: () => void): () => void {
  if (typeof window === "undefined") return () => {};
  const handler = () => callback();
  window.addEventListener(SCHEDULE_UPDATED_EVENT, handler);
  return () => window.removeEventListener(SCHEDULE_UPDATED_EVENT, handler);
}

function formatTime12h(hhmm: string): string {
  const [hStr, mStr] = hhmm.split(":");
  const h = parseInt(hStr, 10);
  const m = parseInt(mStr, 10);
  if (Number.isNaN(h) || Number.isNaN(m)) return hhmm;
  const suffix = h >= 12 ? "PM" : "AM";
  const h12 = h % 12 === 0 ? 12 : h % 12;
  return `${String(h12).padStart(2, "0")}:${String(m).padStart(2, "0")} ${suffix}`;
}

function getIstParts(date: Date, timeZone = "Asia/Kolkata") {
  const dateStr = new Intl.DateTimeFormat("en-CA", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(date);

  const time24 = new Intl.DateTimeFormat("en-GB", {
    timeZone,
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(date);

  const time12 = new Intl.DateTimeFormat("en-IN", {
    timeZone,
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: true,
  }).format(date);

  const dayName = new Intl.DateTimeFormat("en-US", {
    timeZone,
    weekday: "long",
  }).format(date);

  return { dateStr, time24, time12, dayName };
}

function findNextOpenWindow(
  config: OrderingScheduleConfig,
  referenceDate: Date,
  timeZone: string
): string {
  const exceptionSet = new Map(
    config.scheduledExceptions.map((e) => [e.date, e])
  );
  const dayMap = new Map(config.weeklyDays.map((d) => [d.day, d]));

  for (let offset = 1; offset <= 7; offset += 1) {
    const probe = new Date(referenceDate.getTime() + offset * 86_400_000);
    const { dateStr, dayName } = getIstParts(probe, timeZone);
    if (exceptionSet.has(dateStr)) continue;
    const dayCfg = dayMap.get(dayName);
    if (dayCfg?.enabled) {
      const label = offset === 1 ? "Tomorrow" : dayName;
      return `${label} ${formatTime12h(dayCfg.openTime)}`;
    }
  }
  return "Next Scheduled Window";
}

/**
 * Evaluates ordering gate status in the configured business timezone (`Asia/Kolkata`).
 * Mirrors PostgreSQL `public.is_ordering_window_open()`.
 */
export function calculateLiveGateStatus(
  config: OrderingScheduleConfig,
  referenceDate: Date = new Date()
): GateCalculationResult {
  const tz = config.timezone || "Asia/Kolkata";
  const { dateStr, time24, time12, dayName } = getIstParts(referenceDate, tz);

  const activeException = config.scheduledExceptions.find(
    (e) => e.date === dateStr
  );
  if (activeException) {
    return {
      isOpen: false,
      currentTimeString: time12,
      currentDayName: dayName,
      nextOpeningFormatted: findNextOpenWindow(config, referenceDate, tz),
      nextClosingFormatted: "Closed Today",
      activeClosureReason: `${activeException.name}: ${activeException.reason}`,
      isExceptionClosure: true,
    };
  }

  const todayCfg = config.weeklyDays.find((d) => d.day === dayName);
  if (!todayCfg || !todayCfg.enabled) {
    return {
      isOpen: false,
      currentTimeString: time12,
      currentDayName: dayName,
      nextOpeningFormatted: findNextOpenWindow(config, referenceDate, tz),
      nextClosingFormatted: "Closed Today",
      activeClosureReason: `Ordering is closed on ${dayName}.`,
      isExceptionClosure: false,
    };
  }

  if (time24 < todayCfg.openTime) {
    return {
      isOpen: false,
      currentTimeString: time12,
      currentDayName: dayName,
      nextOpeningFormatted: `Today ${formatTime12h(todayCfg.openTime)}`,
      nextClosingFormatted: formatTime12h(todayCfg.closeTime),
      isExceptionClosure: false,
    };
  }

  if (time24 >= todayCfg.closeTime) {
    return {
      isOpen: false,
      currentTimeString: time12,
      currentDayName: dayName,
      nextOpeningFormatted: findNextOpenWindow(config, referenceDate, tz),
      nextClosingFormatted: formatTime12h(todayCfg.closeTime),
      isExceptionClosure: false,
    };
  }

  return {
    isOpen: true,
    currentTimeString: time12,
    currentDayName: dayName,
    nextOpeningFormatted: `Today ${formatTime12h(todayCfg.openTime)}`,
    nextClosingFormatted: formatTime12h(todayCfg.closeTime),
    isExceptionClosure: false,
  };
}

export class ScheduleService {
  constructor(private readonly repository: LiveScheduleRepository) {}

  async getSchedule(): Promise<OrderingScheduleConfig> {
    return this.repository.getConfig();
  }

  async saveWeeklySchedule(
    scheduleId: string,
    weeklyDays: DaySchedule[],
    cutoffBufferMinutes?: number
  ): Promise<OrderingScheduleConfig> {
    const idCheck = uuidSchema.safeParse(scheduleId);
    if (!idCheck.success) {
      throw new ScheduleError("VALIDATION_ERROR", "Invalid schedule ID.");
    }

    const daysCheck = z.array(dayScheduleSchema).length(7).safeParse(weeklyDays);
    if (!daysCheck.success) {
      throw new ScheduleError(
        "VALIDATION_ERROR",
        daysCheck.error.issues[0]?.message ?? "Invalid weekly schedule."
      );
    }

    const updated = await this.repository.updateWeeklySchedule(
      idCheck.data,
      daysCheck.data,
      cutoffBufferMinutes
    );
    notifyScheduleUpdated();
    return updated;
  }

  async addException(
    scheduleId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig> {
    const idCheck = uuidSchema.safeParse(scheduleId);
    if (!idCheck.success) {
      throw new ScheduleError("VALIDATION_ERROR", "Invalid schedule ID.");
    }

    const parsed = scheduleExceptionSchema.safeParse(input);
    if (!parsed.success) {
      throw new ScheduleError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid closure details."
      );
    }

    const updated = await this.repository.addException(idCheck.data, parsed.data);
    notifyScheduleUpdated();
    return updated;
  }

  async updateException(
    exceptionId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig> {
    const idCheck = uuidSchema.safeParse(exceptionId);
    if (!idCheck.success) {
      throw new ScheduleError("VALIDATION_ERROR", "Invalid closure ID.");
    }

    const parsed = scheduleExceptionSchema.safeParse(input);
    if (!parsed.success) {
      throw new ScheduleError(
        "VALIDATION_ERROR",
        parsed.error.issues[0]?.message ?? "Invalid closure details."
      );
    }

    const updated = await this.repository.updateException(
      idCheck.data,
      parsed.data
    );
    notifyScheduleUpdated();
    return updated;
  }

  async removeException(exceptionId: string): Promise<OrderingScheduleConfig> {
    const idCheck = uuidSchema.safeParse(exceptionId);
    if (!idCheck.success) {
      throw new ScheduleError("VALIDATION_ERROR", "Invalid closure ID.");
    }

    const updated = await this.repository.removeException(idCheck.data);
    notifyScheduleUpdated();
    return updated;
  }
}
