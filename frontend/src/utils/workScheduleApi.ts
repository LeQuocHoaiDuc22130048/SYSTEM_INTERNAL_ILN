import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type {
  EmployeeWorkSchedule,
  WorkHoliday,
  WorkScheduleConfig,
} from '../types/workSchedule';
import { DEFAULT_WORK_SCHEDULE_CONFIG, normalizeHHmm } from '../types/workSchedule';

export interface UpdateWorkScheduleConfigPayload {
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
}

export interface CreateHolidaysPayload {
  fromDate: string;
  toDate?: string;
  name: string;
  workDayCredit: number;
  workedWorkDayCredit?: number;
  note?: string;
}

export interface UpdateHolidayPayload {
  holidayDate: string;
  name: string;
  workDayCredit: number;
  workedWorkDayCredit: number;
  note?: string;
}

export interface BatchSchedulePayload {
  employeeIds: string[];
  fromDate: string;
  toDate?: string;
  skipSundays?: boolean;
  shiftStart: string;
  shiftEnd: string;
  morningEnd?: string | null;
  afternoonStart?: string | null;
  overtimeStart?: string | null;
  overtimeMinCheckout?: string | null;
  note?: string;
}

async function parseApiJson<T>(response: Response, fallbackMessage: string): Promise<T> {
  let body: any = null;
  try {
    body = await response.json();
  } catch {
    body = null;
  }
  if (!response.ok) {
    throw new Error(body?.message || fallbackMessage);
  }
  return body?.data as T;
}

export function normalizeConfig(raw?: Partial<WorkScheduleConfig> | null): WorkScheduleConfig {
  if (!raw) return DEFAULT_WORK_SCHEDULE_CONFIG;
  const morningStart = normalizeHHmm(raw.morningStart, DEFAULT_WORK_SCHEDULE_CONFIG.morningStart);
  const morningEnd = normalizeHHmm(raw.morningEnd, DEFAULT_WORK_SCHEDULE_CONFIG.morningEnd);
  const afternoonStart = normalizeHHmm(raw.afternoonStart, DEFAULT_WORK_SCHEDULE_CONFIG.afternoonStart);
  const afternoonEnd = normalizeHHmm(raw.afternoonEnd, DEFAULT_WORK_SCHEDULE_CONFIG.afternoonEnd);
  return {
    morningStart,
    morningEnd,
    afternoonStart,
    afternoonEnd,
    lateGraceMinutes: raw.lateGraceMinutes ?? DEFAULT_WORK_SCHEDULE_CONFIG.lateGraceMinutes,
    overtimeStart: normalizeHHmm(raw.overtimeStart, DEFAULT_WORK_SCHEDULE_CONFIG.overtimeStart),
    overtimeMinCheckout: normalizeHHmm(raw.overtimeMinCheckout, DEFAULT_WORK_SCHEDULE_CONFIG.overtimeMinCheckout),
    overtimeWorkDayCredit: raw.overtimeWorkDayCredit ?? DEFAULT_WORK_SCHEDULE_CONFIG.overtimeWorkDayCredit,
    sundayWorkDayCredit: raw.sundayWorkDayCredit ?? DEFAULT_WORK_SCHEDULE_CONFIG.sundayWorkDayCredit,
    standardWorkDays: raw.standardWorkDays ?? DEFAULT_WORK_SCHEDULE_CONFIG.standardWorkDays,
    shiftSummary:
      raw.shiftSummary ||
      `Ca hành chính (Sáng: ${morningStart} - ${morningEnd}, Chiều: ${afternoonStart} - ${afternoonEnd})`,
    updatedAt: raw.updatedAt,
  };
}

export async function fetchWorkScheduleConfig(): Promise<WorkScheduleConfig> {
  const response = await fetch('/api/v1/attendance/schedule-config', {
    headers: getAuthHeaders(),
  });
  const data = await parseApiJson<WorkScheduleConfig>(
    response,
    'Không thể tải cấu hình lịch làm việc'
  );
  return normalizeConfig(data);
}

export async function updateWorkScheduleConfig(
  payload: UpdateWorkScheduleConfigPayload
): Promise<WorkScheduleConfig> {
  const response = await fetch('/api/v1/attendance/schedule-config', {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(payload),
  });
  const data = await parseApiJson<WorkScheduleConfig>(
    response,
    'Không thể lưu cấu hình lịch làm việc'
  );
  return normalizeConfig(data);
}

export async function fetchWorkHolidays(params?: {
  year?: number;
  from?: string;
  to?: string;
}): Promise<WorkHoliday[]> {
  const query = new URLSearchParams();
  if (params?.year) query.set('year', String(params.year));
  if (params?.from) query.set('from', params.from);
  if (params?.to) query.set('to', params.to);
  const qs = query.toString();
  const response = await fetch(`/api/v1/attendance/holidays${qs ? `?${qs}` : ''}`, {
    headers: getAuthHeaders(),
  });
  const data = await parseApiJson<WorkHoliday[]>(response, 'Không thể tải danh sách ngày lễ');
  return data ?? [];
}

export async function createWorkHolidays(payload: CreateHolidaysPayload): Promise<WorkHoliday[]> {
  const response = await fetch('/api/v1/attendance/holidays', {
    method: 'POST',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(payload),
  });
  const data = await parseApiJson<WorkHoliday[]>(response, 'Không thể tạo ngày lễ');
  return data ?? [];
}

export async function updateWorkHoliday(
  id: string,
  payload: UpdateHolidayPayload
): Promise<WorkHoliday> {
  const response = await fetch(`/api/v1/attendance/holidays/${id}`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(payload),
  });
  return parseApiJson<WorkHoliday>(response, 'Không thể cập nhật ngày lễ');
}

export async function deleteWorkHoliday(id: string): Promise<void> {
  const response = await fetch(`/api/v1/attendance/holidays/${id}`, {
    method: 'DELETE',
    headers: getAuthHeaders(),
  });
  await parseApiJson<void>(response, 'Không thể xóa ngày lễ');
}

export async function fetchEmployeeSchedules(params: {
  from: string;
  to: string;
  employeeId?: string;
}): Promise<EmployeeWorkSchedule[]> {
  const query = new URLSearchParams({
    from: params.from,
    to: params.to,
  });
  if (params.employeeId) query.set('employeeId', params.employeeId);
  const response = await fetch(`/api/v1/attendance/schedules?${query.toString()}`, {
    headers: getAuthHeaders(),
  });
  const data = await parseApiJson<EmployeeWorkSchedule[]>(
    response,
    'Không thể tải lịch ca làm việc riêng'
  );
  return (data ?? []).map((item) => ({
    ...item,
    shiftStart: normalizeHHmm(item.shiftStart),
    shiftEnd: normalizeHHmm(item.shiftEnd, '17:30'),
    morningEnd: item.morningEnd ? normalizeHHmm(item.morningEnd) : null,
    afternoonStart: item.afternoonStart ? normalizeHHmm(item.afternoonStart) : null,
    overtimeStart: item.overtimeStart ? normalizeHHmm(item.overtimeStart) : null,
    overtimeMinCheckout: item.overtimeMinCheckout ? normalizeHHmm(item.overtimeMinCheckout) : null,
  }));
}

export async function batchUpsertEmployeeSchedules(
  payload: BatchSchedulePayload
): Promise<EmployeeWorkSchedule[]> {
  const response = await fetch('/api/v1/attendance/schedules/batch', {
    method: 'POST',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(payload),
  });
  const data = await parseApiJson<EmployeeWorkSchedule[]>(
    response,
    'Không thể cập nhật lịch ca làm việc'
  );
  return data ?? [];
}

export async function deleteEmployeeSchedule(id: string): Promise<void> {
  const response = await fetch(`/api/v1/attendance/schedules/${id}`, {
    method: 'DELETE',
    headers: getAuthHeaders(),
  });
  await parseApiJson<void>(response, 'Không thể xóa lịch ca làm việc');
}
