export interface DaySchedule {
  day: string; // "Monday", "Tuesday", etc.
  dayCode: "MON" | "TUE" | "WED" | "THU" | "FRI" | "SAT" | "SUN";
  enabled: boolean;
  openTime: string; // "07:00"
  closeTime: string; // "17:00"
  dispatchDay: string; // "Tuesday Dawn", etc.
  dispatchSlot: string; // "05:00 AM - 08:00 AM"
}

export type ClosureType = "HOLIDAY" | "MAINTENANCE" | "SPECIAL_EVENT";

export interface ScheduledException {
  id: string;
  date: string; // "YYYY-MM-DD"
  name: string;
  reason: string;
  closureType?: ClosureType;
  status: "SCHEDULED" | "ACTIVE" | "PASSED";
}

export interface OrderingScheduleConfig {
  id?: string;
  timezone: string; // "Asia/Kolkata"
  openTime: string; // "07:00" default
  closeTime: string; // "17:00" default
  applicableDays: string[];
  weeklyDays: DaySchedule[];
  specialClosures: {
    date: string; // "YYYY-MM-DD"
    reason: string;
  }[];
  scheduledExceptions: ScheduledException[];
  cutoffBufferMinutes: number; // e.g. 30
  nextDawnDispatchSlot: string; // "05:00 AM - 08:00 AM"
  lastModifiedBy?: string;
  lastModifiedAt?: string;
}

export interface GateCalculationResult {
  isOpen: boolean;
  currentTimeString: string;
  currentDayName: string;
  nextOpeningFormatted: string;
  nextClosingFormatted: string;
  activeClosureReason?: string;
  isExceptionClosure: boolean;
}

export interface ScheduleRepository {
  getConfig(): Promise<OrderingScheduleConfig>;
  updateConfig(
    updates: Partial<OrderingScheduleConfig>,
    adminId: string
  ): Promise<OrderingScheduleConfig>;
  addSpecialClosure(
    date: string,
    name: string,
    reason: string,
    adminId: string
  ): Promise<OrderingScheduleConfig>;
  removeSpecialClosure(
    id: string,
    adminId: string
  ): Promise<OrderingScheduleConfig>;
}

// ============================================================================
// Live Supabase Schedule Contracts (1:1 with PostgreSQL schema)
// ============================================================================

export interface OrderingScheduleRow {
  id: string;
  timezone: string;
  open_time: string;
  close_time: string;
  operating_days: number[];
  weekly_days: DaySchedule[];
  cutoff_buffer_minutes: number;
  next_dawn_dispatch_slot: string;
  updated_by: string | null;
  updated_at: string;
}

export interface OrderingScheduleExceptionRow {
  id: string;
  schedule_id: string;
  exception_date: string;
  name: string;
  reason: string;
  closure_type: ClosureType;
  created_by: string | null;
  created_at: string;
}

export interface ScheduleExceptionInput {
  date: string;
  name: string;
  reason: string;
  closureType?: ClosureType;
}

export interface LiveScheduleRepository {
  getConfig(): Promise<OrderingScheduleConfig>;
  updateWeeklySchedule(
    scheduleId: string,
    weeklyDays: DaySchedule[],
    cutoffBufferMinutes?: number
  ): Promise<OrderingScheduleConfig>;
  addException(
    scheduleId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig>;
  updateException(
    exceptionId: string,
    input: ScheduleExceptionInput
  ): Promise<OrderingScheduleConfig>;
  removeException(exceptionId: string): Promise<OrderingScheduleConfig>;
}
