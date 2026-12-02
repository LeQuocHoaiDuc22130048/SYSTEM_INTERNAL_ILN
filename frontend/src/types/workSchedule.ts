export interface WorkScheduleConfig {
  morningStart: string;
  morningEnd: string;
  afternoonStart: string;
  afternoonEnd: string;
  lateGraceMinutes: number;
  overtimeStart: string;
  overtimeMinCheckout: string;
  overtimeWorkDayCredit: number;
  sundayWorkDayCredit: number;
  standardWorkDays: number;
  shiftSummary: string;
  updatedAt?: string;
}

export interface WorkHoliday {
  id: string;
  holidayDate: string; // YYYY-MM-DD
  name: string;
  workDayCredit: number;
  workedWorkDayCredit: number;
  note?: string | null;
}

export interface EmployeeWorkSchedule {
  id: string;
  employeeId: string;
  employeeName: string;
  employeeCode?: string | null;
  workDate: string; // YYYY-MM-DD
  shiftStart: string; // HH:mm or HH:mm:ss
  shiftEnd: string;
  morningEnd?: string | null;
  afternoonStart?: string | null;
  overtimeStart?: string | null;
  overtimeMinCheckout?: string | null;
  note?: string | null;
}

export const DEFAULT_WORK_SCHEDULE_CONFIG: WorkScheduleConfig = {
  morningStart: '08:30',
  morningEnd: '12:00',
  afternoonStart: '13:30',
  afternoonEnd: '17:30',
  lateGraceMinutes: 15,
  overtimeStart: '17:30',
  overtimeMinCheckout: '21:00',
  overtimeWorkDayCredit: 1.5,
  sundayWorkDayCredit: 1.5,
  standardWorkDays: 26,
  shiftSummary: 'Ca hành chính (Sáng: 08:30 - 12:00, Chiều: 13:30 - 17:30)',
};

export function normalizeHHmm(timeStr?: string | null, fallback = '08:30'): string {
  if (!timeStr) return fallback;
  const parts = timeStr.trim().split(':');
  if (parts.length < 2) return fallback;
  const h = parts[0].padStart(2, '0');
  const m = parts[1].padStart(2, '0');
  return `${h}:${m}`;
}

export function parseTimeToMinutes(timeStr?: string | null): number | null {
  if (!timeStr) return null;
  const parts = timeStr.trim().split(':').map(Number);
  if (parts.length < 2 || Number.isNaN(parts[0]) || Number.isNaN(parts[1])) {
    return null;
  }
  return parts[0] * 60 + parts[1];
}

export function getScheduleTimingRules(config?: WorkScheduleConfig | null) {
  const cfg = config ?? DEFAULT_WORK_SCHEDULE_CONFIG;
  const morningStartMin = parseTimeToMinutes(cfg.morningStart) ?? 8 * 60 + 30;
  const morningEndMin = parseTimeToMinutes(cfg.morningEnd) ?? 12 * 60;
  const afternoonStartMin = parseTimeToMinutes(cfg.afternoonStart) ?? 13 * 60 + 30;
  const afternoonEndMin = parseTimeToMinutes(cfg.afternoonEnd) ?? 17 * 60 + 30;
  const overtimeStartMin = parseTimeToMinutes(cfg.overtimeStart) ?? afternoonEndMin;
  const overtimeMinCheckoutMin = parseTimeToMinutes(cfg.overtimeMinCheckout) ?? 21 * 60;
  const lunchMinutes = Math.max(0, afternoonStartMin - morningEndMin);
  const afternoonCheckInCutoffMin = lunchMinutes >= 60
    ? morningEndMin + 30
    : morningEndMin + Math.floor(lunchMinutes / 2);
  const morningCheckOutCutoffMin = lunchMinutes >= 60
    ? afternoonStartMin - 30
    : morningEndMin + Math.floor(lunchMinutes / 2);
  const lateGraceMinutes = Number.isFinite(cfg.lateGraceMinutes) ? cfg.lateGraceMinutes : 15;

  return {
    config: cfg,
    morningStartMin,
    morningEndMin,
    afternoonStartMin,
    afternoonEndMin,
    overtimeStartMin,
    overtimeMinCheckoutMin,
    lunchMinutes,
    afternoonCheckInCutoffMin,
    morningCheckOutCutoffMin,
    lateGraceMinutes,
  };
}

export function isOvertimeTimePair(
  checkOutHHmm?: string | null,
  checkInHHmm?: string | null,
  config?: WorkScheduleConfig | null,
  customOtMinCheckout?: string | null
): boolean {
  const inMin = parseTimeToMinutes(checkInHHmm);
  const outMin = parseTimeToMinutes(checkOutHHmm);
  if (inMin === null || outMin === null) return false;
  const rules = getScheduleTimingRules(config);
  const otMin = parseTimeToMinutes(customOtMinCheckout) ?? rules.overtimeMinCheckoutMin;
  return inMin < rules.afternoonCheckInCutoffMin && outMin >= otMin;
}

export function formatWorkDayNumber(value: number): string {
  if (!Number.isFinite(value)) return '0';
  return Number.isInteger(value) ? String(value) : String(Number(value.toFixed(2)));
}
