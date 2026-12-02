export interface EmployeeMonthlyStats {
  id: string;
  name: string;
  employeeCode: string;
  dept: string;
  workDays: number;
  lateCount: number;
  absentDays: number;
  totalHours: number;
  overtimeHours: number;
  leavedays: number;
  dailyPattern: string; // p=present, l=late, a=absent, v=leave, h=holiday/weekend, o=overtime, f=future
  dailyWorkDays?: Record<string | number, number>;
  updateNotes?: Record<string | number, string>;
  dailyTimes?: Record<string | number, string>;
  notes?: string;
}

export interface EmployeeInfo {
  id: string;
  name: string;
  dept: string;
  shiftName: string;
  shiftStart: string;
  shiftEnd: string;
}

export interface HistorySummary {
  workDays: number;
  totalHours: number;
  lateCount: number;
  absentDays: number;
  overtimeHours: number;
}

export interface HistoryEvent {
  id?: string;
  logTime: string;
  type: 'CHECK_IN' | 'CHECK_OUT';
  source: 'FACE' | 'MANUAL' | 'QR';
  confidence: number;
  note: string;
}

import type { WorkScheduleConfig } from './types/workSchedule';

export interface DailyHistoryLog {
  date: string;
  dayOfWeek: string;
  status: 'PRESENT' | 'LATE' | 'ABSENT' | 'LEAVE' | 'HOLIDAY' | 'OVERTIME' | 'FIELD_WORK' | 'HALF_DAY_MORNING' | 'HALF_DAY_AFTERNOON' | 'HALF_DAY' | 'FUTURE';
  note?: string;
  events: HistoryEvent[];
  workDays?: number;
  holidayName?: string | null;
  shiftStart?: string;
  shiftEnd?: string;
}

export interface EmployeeHistoryResponse {
  employee: EmployeeInfo;
  summary: HistorySummary;
  days: DailyHistoryLog[];
  scheduleConfig?: WorkScheduleConfig;
}

/** Thông tin user đang đăng nhập, trả về từ API login */
export interface UserInfo {
  id?: string;
  username: string;
  fullName?: string;
  role?: string;
  status?: string;
  avatarUrl?: string;
  department?: string;
  phone?: string;
  employeeCode?: string;
  permissions?: string[];
}

/** Ký tự đại diện cho trạng thái ngày trong dailyPattern (p=present, w=working, l=late, a=absent, v=leave, h=holiday, o=overtime, m=half-morning, c=half-afternoon, f=future) */
export type DailyStatusChar = 'p' | 'w' | 'l' | 'a' | 'v' | 'h' | 'o' | 'm' | 'c' | 'f';

/** Loại chấm công thủ công */
export type AttendanceCheckType = 'IN' | 'OUT';
