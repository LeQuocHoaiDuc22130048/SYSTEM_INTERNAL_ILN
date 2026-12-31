import React, { useState, useEffect, useCallback, useMemo, useRef } from 'react';
import {
  Clock,
  Zap,
  CalendarDays,
  Users,
  Plus,
  Edit3,
  Trash2,
  Save,
  RotateCcw,
  ChevronLeft,
  ChevronRight,
  Sparkles,
  X,
  Info,
  ChevronDown,
  ChevronUp,
} from '@/components/icons';
import type { EmployeeMonthlyStats } from '../mockData';
import type {
  EmployeeWorkSchedule,
  WorkHoliday,
  WorkScheduleConfig,
} from '../types/workSchedule';
import {
  DEFAULT_WORK_SCHEDULE_CONFIG,
  formatWorkDayNumber,
  parseTimeToMinutes,
} from '../types/workSchedule';
import {
  batchUpsertEmployeeSchedules,
  createWorkHolidays,
  deleteEmployeeSchedule,
  deleteWorkHoliday,
  fetchEmployeeSchedules,
  fetchWorkHolidays,
  updateWorkHoliday,
  updateWorkScheduleConfig,
} from '../utils/workScheduleApi';
import { usePermissionCheck } from '../utils/permissionContext';
import { TimePicker24h } from './TimePicker24h';
import { useDialogA11y } from '../hooks/useMotion';
import './ScheduleTab.css';

type ScheduleSubTab = 'config' | 'holidays' | 'shifts';

interface ScheduleTabProps {
  scheduleConfig: WorkScheduleConfig;
  onConfigUpdated: (config: WorkScheduleConfig) => void;
  onScheduleDataChanged: () => void;
  employees: EmployeeMonthlyStats[];
  currentMonth: number;
  currentYear: number;
  showToast: (message: string) => void;
}

function formatDateVi(isoDate: string): string {
  const parts = isoDate.split('-');
  if (parts.length !== 3) return isoDate;
  return `${parts[2]}/${parts[1]}/${parts[0]}`;
}

function getWeekdayVi(isoDate: string): string {
  const [y, m, d] = isoDate.split('-').map(Number);
  if (!y || !m || !d) return '';
  const dow = new Date(y, m - 1, d).getDay();
  return dow === 0 ? 'Chủ Nhật' : `Thứ ${dow + 1}`;
}

function addMinutesToTime(hhmm: string, addMinutes: number): string {
  const base = parseTimeToMinutes(hhmm);
  if (base === null) return hhmm;
  const total = (base + addMinutes + 24 * 60) % (24 * 60);
  const h = Math.floor(total / 60);
  const m = total % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

function monthRange(year: number, month: number): { from: string; to: string } {
  const lastDay = new Date(year, month, 0).getDate();
  const mm = String(month).padStart(2, '0');
  return {
    from: `${year}-${mm}-01`,
    to: `${year}-${mm}-${String(lastDay).padStart(2, '0')}`,
  };
}

export const ScheduleTab: React.FC<ScheduleTabProps> = ({
  scheduleConfig,
  onConfigUpdated,
  onScheduleDataChanged,
  employees,
  currentMonth,
  currentYear,
  showToast,
}) => {
  const canAction = usePermissionCheck();
  const canUpdate = canAction('SCHEDULE_UPDATE');

  const [subTab, setSubTab] = useState<ScheduleSubTab>('config');

  // === 1. Global Config Form ===
  const [formConfig, setFormConfig] = useState<WorkScheduleConfig>(scheduleConfig);
  const [savingConfig, setSavingConfig] = useState(false);

  useEffect(() => {
    setFormConfig(scheduleConfig);
  }, [scheduleConfig]);

  const configSummaryStats = useMemo(() => {
    const ms = parseTimeToMinutes(formConfig.morningStart) ?? 510;
    const me = parseTimeToMinutes(formConfig.morningEnd) ?? 720;
    const as = parseTimeToMinutes(formConfig.afternoonStart) ?? 810;
    const ae = parseTimeToMinutes(formConfig.afternoonEnd) ?? 1050;
    const lunchMins = Math.max(0, as - me);
    const workMins = Math.max(0, me - ms) + Math.max(0, ae - as);
    return {
      lunchMins,
      standardHours: (workMins / 60).toFixed(1),
      lateAfter: addMinutesToTime(formConfig.morningStart, formConfig.lateGraceMinutes || 0),
    };
  }, [formConfig]);

  const handleSaveConfig = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canUpdate) return;
    setSavingConfig(true);
    try {
      const updated = await updateWorkScheduleConfig({
        morningStart: formConfig.morningStart,
        morningEnd: formConfig.morningEnd,
        afternoonStart: formConfig.afternoonStart,
        afternoonEnd: formConfig.afternoonEnd,
        lateGraceMinutes: Number(formConfig.lateGraceMinutes),
        overtimeStart: formConfig.overtimeStart,
        overtimeMinCheckout: formConfig.overtimeMinCheckout,
        overtimeWorkDayCredit: Number(formConfig.overtimeWorkDayCredit),
        sundayWorkDayCredit: Number(formConfig.sundayWorkDayCredit),
        standardWorkDays: Number(formConfig.standardWorkDays),
      });
      onConfigUpdated(updated);
      onScheduleDataChanged();
      showToast('Đã lưu cấu hình lịch làm việc thành công!');
    } catch (err: any) {
      showToast(err?.message || 'Không thể lưu cấu hình lịch làm việc');
    } finally {
      setSavingConfig(false);
    }
  };

  const handleResetDefaultForm = () => {
    setFormConfig({ ...DEFAULT_WORK_SCHEDULE_CONFIG });
    showToast('Đã điền lại khung giờ mặc định. Nhấn "Lưu cấu hình" để áp dụng.');
  };

  // === 2. Holidays State ===
  const [holidayYear, setHolidayYear] = useState<number>(currentYear);
  const [holidays, setHolidays] = useState<WorkHoliday[]>([]);
  const [holidaysLoading, setHolidaysLoading] = useState(false);
  const [holidayModalOpen, setHolidayModalOpen] = useState(false);
  const [editingHoliday, setEditingHoliday] = useState<WorkHoliday | null>(null);
  const [holidayFromDate, setHolidayFromDate] = useState('');
  const [holidayToDate, setHolidayToDate] = useState('');
  const [holidayName, setHolidayName] = useState('');
  const [holidayWorkDayCredit, setHolidayWorkDayCredit] = useState<string>('1');
  const [holidayWorkedCredit, setHolidayWorkedCredit] = useState<string>('2');
  const [holidayNote, setHolidayNote] = useState('');
  const [holidaySaving, setHolidaySaving] = useState(false);

  const holidayDialogRef = useRef<HTMLDivElement>(null);
  useDialogA11y(holidayModalOpen, () => setHolidayModalOpen(false), holidayDialogRef);

  const loadHolidays = useCallback(async (year: number) => {
    setHolidaysLoading(true);
    try {
      const list = await fetchWorkHolidays({ year });
      setHolidays(list);
    } catch (err: any) {
      showToast(err?.message || 'Không thể tải danh sách ngày lễ');
    } finally {
      setHolidaysLoading(false);
    }
  }, [showToast]);

  useEffect(() => {
    void loadHolidays(holidayYear);
  }, [holidayYear, loadHolidays]);

  const openCreateHolidayModal = () => {
    const todayStr = new Date().toLocaleDateString('sv-SE');
    const defaultDate = todayStr.startsWith(`${holidayYear}-`) ? todayStr : `${holidayYear}-01-01`;
    setEditingHoliday(null);
    setHolidayFromDate(defaultDate);
    setHolidayToDate(defaultDate);
    setHolidayName('');
    setHolidayWorkDayCredit('1');
    setHolidayWorkedCredit('2');
    setHolidayNote('');
    setHolidayModalOpen(true);
  };

  const openEditHolidayModal = (item: WorkHoliday) => {
    setEditingHoliday(item);
    setHolidayFromDate(item.holidayDate);
    setHolidayToDate(item.holidayDate);
    setHolidayName(item.name);
    setHolidayWorkDayCredit(String(item.workDayCredit));
    setHolidayWorkedCredit(String(item.workedWorkDayCredit));
    setHolidayNote(item.note || '');
    setHolidayModalOpen(true);
  };

  const handleSaveHoliday = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canUpdate) return;
    const creditNum = Number(holidayWorkDayCredit);
    const workedNum = Number(holidayWorkedCredit);
    if (Number.isNaN(creditNum) || creditNum < 0 || creditNum > 5) {
      showToast('Ngày công ngày lễ phải nằm trong khoảng 0 đến 5');
      return;
    }
    if (Number.isNaN(workedNum) || workedNum < 0 || workedNum > 5) {
      showToast('Ngày công khi đi làm ngày lễ phải nằm trong khoảng 0 đến 5');
      return;
    }

    setHolidaySaving(true);
    try {
      if (editingHoliday) {
        await updateWorkHoliday(editingHoliday.id, {
          holidayDate: holidayFromDate,
          name: holidayName.trim(),
          workDayCredit: creditNum,
          workedWorkDayCredit: workedNum,
          note: holidayNote.trim() || undefined,
        });
        showToast(`Đã cập nhật ngày lễ "${holidayName.trim()}"`);
      } else {
        const created = await createWorkHolidays({
          fromDate: holidayFromDate,
          toDate: holidayToDate || holidayFromDate,
          name: holidayName.trim(),
          workDayCredit: creditNum,
          workedWorkDayCredit: workedNum,
          note: holidayNote.trim() || undefined,
        });
        showToast(`Đã lưu ${created.length} ngày nghỉ lễ "${holidayName.trim()}"`);
      }
      setHolidayModalOpen(false);
      await loadHolidays(holidayYear);
      onScheduleDataChanged();
    } catch (err: any) {
      showToast(err?.message || 'Không thể lưu ngày lễ');
    } finally {
      setHolidaySaving(false);
    }
  };

  const handleDeleteHoliday = async (item: WorkHoliday) => {
    if (!canUpdate) return;
    if (!window.confirm(`Xóa ngày lễ "${item.name}" (${formatDateVi(item.holidayDate)})?`)) {
      return;
    }
    try {
      await deleteWorkHoliday(item.id);
      showToast(`Đã xóa ngày lễ "${item.name}"`);
      await loadHolidays(holidayYear);
      onScheduleDataChanged();
    } catch (err: any) {
      showToast(err?.message || 'Không thể xóa ngày lễ');
    }
  };

  const handleQuickAddStandardHolidays = async () => {
    if (!canUpdate) return;
    const presets = [
      { date: `${holidayYear}-01-01`, name: 'Tết Dương lịch' },
      { date: `${holidayYear}-04-30`, name: 'Ngày Giải phóng miền Nam 30/4' },
      { date: `${holidayYear}-05-01`, name: 'Ngày Quốc tế Lao động 1/5' },
      { date: `${holidayYear}-09-02`, name: 'Ngày Quốc khánh 2/9' },
    ];
    const existingDates = new Set(holidays.map((h) => h.holidayDate));
    const missing = presets.filter((p) => !existingDates.has(p.date));
    if (missing.length === 0) {
      showToast(`Các ngày lễ cố định năm ${holidayYear} đã có đủ trong danh sách.`);
      return;
    }
    setHolidaySaving(true);
    try {
      for (const preset of missing) {
        await createWorkHolidays({
          fromDate: preset.date,
          toDate: preset.date,
          name: preset.name,
          workDayCredit: 1.0,
          workedWorkDayCredit: 2.0,
          note: 'Ngày lễ theo quy định',
        });
      }
      showToast(`Đã thêm ${missing.length} ngày lễ cố định cho năm ${holidayYear} (mặc định 1 công).`);
      await loadHolidays(holidayYear);
      onScheduleDataChanged();
    } catch (err: any) {
      showToast(err?.message || 'Không thể thêm nhanh ngày lễ');
    } finally {
      setHolidaySaving(false);
    }
  };

  // === 3. Custom Employee Shifts State ===
  const [shiftYear, setShiftYear] = useState<number>(currentYear);
  const [shiftMonth, setShiftMonth] = useState<number>(currentMonth);
  const [shiftEmployeeFilter, setShiftEmployeeFilter] = useState<string>('');
  const [customSchedules, setCustomSchedules] = useState<EmployeeWorkSchedule[]>([]);
  const [shiftsLoading, setShiftsLoading] = useState(false);

  const [shiftModalOpen, setShiftModalOpen] = useState(false);
  const [shiftEmployeeIds, setShiftEmployeeIds] = useState<string[]>([]);
  const [shiftFromDate, setShiftFromDate] = useState('');
  const [shiftToDate, setShiftToDate] = useState('');
  const [shiftSkipSundays, setShiftSkipSundays] = useState(true);
  const [shiftStart, setShiftStart] = useState(scheduleConfig.morningStart);
  const [shiftEnd, setShiftEnd] = useState(scheduleConfig.afternoonEnd);
  const [useCustomBreakAndOt, setUseCustomBreakAndOt] = useState(false);
  const [customMorningEnd, setCustomMorningEnd] = useState(scheduleConfig.morningEnd);
  const [customAfternoonStart, setCustomAfternoonStart] = useState(scheduleConfig.afternoonStart);
  const [customOtStart, setCustomOtStart] = useState(scheduleConfig.overtimeStart);
  const [customOtMinCheckout, setCustomOtMinCheckout] = useState(scheduleConfig.overtimeMinCheckout);
  const [shiftNote, setShiftNote] = useState('');
  const [shiftSaving, setShiftSaving] = useState(false);

  const shiftDialogRef = useRef<HTMLDivElement>(null);
  useDialogA11y(shiftModalOpen, () => setShiftModalOpen(false), shiftDialogRef);

  const loadCustomSchedules = useCallback(async () => {
    setShiftsLoading(true);
    try {
      const range = monthRange(shiftYear, shiftMonth);
      const list = await fetchEmployeeSchedules({
        from: range.from,
        to: range.to,
        employeeId: shiftEmployeeFilter || undefined,
      });
      setCustomSchedules(list);
    } catch (err: any) {
      showToast(err?.message || 'Không thể tải lịch ca làm việc riêng');
    } finally {
      setShiftsLoading(false);
    }
  }, [shiftYear, shiftMonth, shiftEmployeeFilter, showToast]);

  useEffect(() => {
    void loadCustomSchedules();
  }, [loadCustomSchedules]);

  const openCreateShiftModal = () => {
    const todayStr = new Date().toLocaleDateString('sv-SE');
    const range = monthRange(shiftYear, shiftMonth);
    const defaultDate = todayStr >= range.from && todayStr <= range.to ? todayStr : range.from;
    setShiftEmployeeIds(shiftEmployeeFilter ? [shiftEmployeeFilter] : []);
    setShiftFromDate(defaultDate);
    setShiftToDate(defaultDate);
    setShiftSkipSundays(true);
    setShiftStart(scheduleConfig.morningStart);
    setShiftEnd(scheduleConfig.afternoonEnd);
    setUseCustomBreakAndOt(false);
    setCustomMorningEnd(scheduleConfig.morningEnd);
    setCustomAfternoonStart(scheduleConfig.afternoonStart);
    setCustomOtStart(scheduleConfig.overtimeStart);
    setCustomOtMinCheckout(scheduleConfig.overtimeMinCheckout);
    setShiftNote('');
    setShiftModalOpen(true);
  };

  const openEditShiftModal = (item: EmployeeWorkSchedule) => {
    setShiftEmployeeIds([item.employeeId]);
    setShiftFromDate(item.workDate);
    setShiftToDate(item.workDate);
    setShiftSkipSundays(false);
    setShiftStart(item.shiftStart);
    setShiftEnd(item.shiftEnd);
    const hasCustom = Boolean(
      item.morningEnd || item.afternoonStart || item.overtimeStart || item.overtimeMinCheckout
    );
    setUseCustomBreakAndOt(hasCustom);
    setCustomMorningEnd(item.morningEnd || scheduleConfig.morningEnd);
    setCustomAfternoonStart(item.afternoonStart || scheduleConfig.afternoonStart);
    setCustomOtStart(item.overtimeStart || scheduleConfig.overtimeStart);
    setCustomOtMinCheckout(item.overtimeMinCheckout || scheduleConfig.overtimeMinCheckout);
    setShiftNote(item.note || '');
    setShiftModalOpen(true);
  };

  const toggleShiftEmployee = (id: string) => {
    setShiftEmployeeIds((prev) =>
      prev.includes(id) ? prev.filter((item) => item !== id) : [...prev, id]
    );
  };

  const handleSaveCustomShift = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canUpdate) return;
    if (shiftEmployeeIds.length === 0) {
      showToast('Vui lòng chọn ít nhất một nhân viên');
      return;
    }
    setShiftSaving(true);
    try {
      const saved = await batchUpsertEmployeeSchedules({
        employeeIds: shiftEmployeeIds,
        fromDate: shiftFromDate,
        toDate: shiftToDate || shiftFromDate,
        skipSundays: shiftSkipSundays,
        shiftStart,
        shiftEnd,
        morningEnd: useCustomBreakAndOt ? customMorningEnd : null,
        afternoonStart: useCustomBreakAndOt ? customAfternoonStart : null,
        overtimeStart: useCustomBreakAndOt ? customOtStart : null,
        overtimeMinCheckout: useCustomBreakAndOt ? customOtMinCheckout : null,
        note: shiftNote.trim() || undefined,
      });
      showToast(`Đã cập nhật ${saved.length} lịch ca làm việc riêng`);
      setShiftModalOpen(false);
      await loadCustomSchedules();
      onScheduleDataChanged();
    } catch (err: any) {
      showToast(err?.message || 'Không thể lưu lịch ca làm việc riêng');
    } finally {
      setShiftSaving(false);
    }
  };

  const handleDeleteCustomShift = async (item: EmployeeWorkSchedule) => {
    if (!canUpdate) return;
    if (
      !window.confirm(
        `Xóa lịch ca riêng của ${item.employeeName} ngày ${formatDateVi(item.workDate)}? Ngày này sẽ quay về giờ hành chính mặc định.`
      )
    ) {
      return;
    }
    try {
      await deleteEmployeeSchedule(item.id);
      showToast('Đã xóa lịch ca làm việc riêng');
      await loadCustomSchedules();
      onScheduleDataChanged();
    } catch (err: any) {
      showToast(err?.message || 'Không thể xóa lịch ca làm việc riêng');
    }
  };

  const prevShiftMonth = () => {
    if (shiftMonth === 1) {
      setShiftMonth(12);
      setShiftYear((y) => y - 1);
    } else {
      setShiftMonth((m) => m - 1);
    }
  };

  const nextShiftMonth = () => {
    if (shiftMonth === 12) {
      setShiftMonth(1);
      setShiftYear((y) => y + 1);
    } else {
      setShiftMonth((m) => m + 1);
    }
  };

  return (
    <div className="schedule-tab">
      {!canUpdate && (
        <div className="schedule-readonly-banner">
          Bạn đang xem ở chế độ chỉ đọc. Cần quyền "Tạo hoặc sửa lịch làm việc" (SCHEDULE_UPDATE) để thay đổi cấu hình.
        </div>
      )}

      {/* Navigation Subtabs */}
      <div className="schedule-subtabs" role="tablist" aria-label="Phân mục lịch làm việc">
        <button
          type="button"
          role="tab"
          aria-selected={subTab === 'config'}
          className={`schedule-subtab-btn ${subTab === 'config' ? 'active' : ''}`}
          onClick={() => setSubTab('config')}
        >
          <Clock size={16} />
          <span>Giờ hành chính &amp; Tăng ca (OT)</span>
        </button>

        <button
          type="button"
          role="tab"
          aria-selected={subTab === 'holidays'}
          className={`schedule-subtab-btn ${subTab === 'holidays' ? 'active' : ''}`}
          onClick={() => setSubTab('holidays')}
        >
          <CalendarDays size={16} />
          <span>Ngày lễ &amp; Ngày công lễ</span>
          <span className="schedule-subtab-count">{holidays.length}</span>
        </button>

        <button
          type="button"
          role="tab"
          aria-selected={subTab === 'shifts'}
          className={`schedule-subtab-btn ${subTab === 'shifts' ? 'active' : ''}`}
          onClick={() => setSubTab('shifts')}
        >
          <Users size={16} />
          <span>Ca làm việc theo nhân viên</span>
          <span className="schedule-subtab-count">{customSchedules.length}</span>
        </button>
      </div>

      {/* === SUBTAB 1: GLOBAL CONFIG === */}
      {subTab === 'config' && (
        <form onSubmit={handleSaveConfig} className="schedule-tab">
          <div className="schedule-config-grid">
            {/* Card 1: Giờ hành chính & bắt đầu ca */}
            <section className="schedule-card">
              <div className="schedule-card-header">
                <div className="schedule-card-title-wrap">
                  <div className="schedule-card-icon blue">
                    <Clock size={18} />
                  </div>
                  <div>
                    <h2 className="schedule-card-title">Thời gian hành chính &amp; Bắt đầu ca</h2>
                    <p className="schedule-card-subtitle">
                      Áp dụng mặc định cho toàn bộ nhân viên khi tính công, đi muộn và giờ thực làm.
                    </p>
                  </div>
                </div>
              </div>

              <div className="schedule-form-grid">
                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ bắt đầu ca sáng</span>
                    <span className="schedule-field-hint">Bắt đầu ca hành chính</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.morningStart}
                    onChange={(val) => setFormConfig((prev) => ({ ...prev, morningStart: val }))}
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ kết thúc ca sáng</span>
                    <span className="schedule-field-hint">Bắt đầu nghỉ trưa</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.morningEnd}
                    onChange={(val) => setFormConfig((prev) => ({ ...prev, morningEnd: val }))}
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ bắt đầu ca chiều</span>
                    <span className="schedule-field-hint">Kết thúc nghỉ trưa</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.afternoonStart}
                    onChange={(val) => setFormConfig((prev) => ({ ...prev, afternoonStart: val }))}
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ kết thúc ca chiều</span>
                    <span className="schedule-field-hint">Kết thúc hành chính</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.afternoonEnd}
                    onChange={(val) => setFormConfig((prev) => ({ ...prev, afternoonEnd: val }))}
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="schedule-late-grace">
                    <span>Ân hạn đi muộn (phút)</span>
                  </label>
                  <input
                    id="schedule-late-grace"
                    type="number"
                    min={0}
                    max={180}
                    step={1}
                    className="schedule-input"
                    value={formConfig.lateGraceMinutes}
                    onChange={(e) =>
                      setFormConfig((prev) => ({
                        ...prev,
                        lateGraceMinutes: Math.max(0, Math.min(180, Number(e.target.value) || 0)),
                      }))
                    }
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="schedule-standard-days">
                    <span>Ngày công chuẩn / tháng</span>
                  </label>
                  <input
                    id="schedule-standard-days"
                    type="number"
                    min={1}
                    max={31}
                    step={0.5}
                    className="schedule-input"
                    value={formConfig.standardWorkDays}
                    onChange={(e) =>
                      setFormConfig((prev) => ({
                        ...prev,
                        standardWorkDays: Number(e.target.value) || 26,
                      }))
                    }
                    disabled={!canUpdate}
                  />
                </div>
              </div>
            </section>

            {/* Card 2: Thời gian OT & Chủ Nhật */}
            <section className="schedule-card">
              <div className="schedule-card-header">
                <div className="schedule-card-title-wrap">
                  <div className="schedule-card-icon purple">
                    <Zap size={18} />
                  </div>
                  <div>
                    <h2 className="schedule-card-title">Thời gian Tăng ca (OT) &amp; Cuối tuần</h2>
                    <p className="schedule-card-subtitle">
                      Điều chỉnh mốc giờ bắt đầu tính OT, giờ ra tối thiểu để ghi nhận tăng ca và hệ số công.
                    </p>
                  </div>
                </div>
              </div>

              <div className="schedule-form-grid">
                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ bắt đầu tính OT</span>
                    <span className="schedule-field-hint">Mốc tính giờ OT</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.overtimeStart}
                    onChange={(val) => setFormConfig((prev) => ({ ...prev, overtimeStart: val }))}
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label">
                    <span>Giờ ra tối thiểu tính OT</span>
                    <span className="schedule-field-hint">Đủ điều kiện tăng ca</span>
                  </label>
                  <TimePicker24h
                    value={formConfig.overtimeMinCheckout}
                    onChange={(val) =>
                      setFormConfig((prev) => ({ ...prev, overtimeMinCheckout: val }))
                    }
                    disabled={!canUpdate}
                  />
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="schedule-ot-credit">
                    <span>Ngày công khi đạt OT</span>
                  </label>
                  <input
                    id="schedule-ot-credit"
                    type="number"
                    min={0}
                    max={5}
                    step={0.1}
                    className="schedule-input"
                    value={formConfig.overtimeWorkDayCredit}
                    onChange={(e) =>
                      setFormConfig((prev) => ({
                        ...prev,
                        overtimeWorkDayCredit: Number(e.target.value),
                      }))
                    }
                    disabled={!canUpdate}
                  />
                  <div className="schedule-preset-chips">
                    {[1.25, 1.5, 2].map((val) => (
                      <button
                        key={val}
                        type="button"
                        className={`schedule-chip-btn ${formConfig.overtimeWorkDayCredit === val ? 'active' : ''}`}
                        onClick={() =>
                          setFormConfig((prev) => ({ ...prev, overtimeWorkDayCredit: val }))
                        }
                        disabled={!canUpdate}
                      >
                        {val} công
                      </button>
                    ))}
                  </div>
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="schedule-sunday-credit">
                    <span>Ngày công đi làm Chủ Nhật</span>
                  </label>
                  <input
                    id="schedule-sunday-credit"
                    type="number"
                    min={0}
                    max={5}
                    step={0.1}
                    className="schedule-input"
                    value={formConfig.sundayWorkDayCredit}
                    onChange={(e) =>
                      setFormConfig((prev) => ({
                        ...prev,
                        sundayWorkDayCredit: Number(e.target.value),
                      }))
                    }
                    disabled={!canUpdate}
                  />
                  <div className="schedule-preset-chips">
                    {[1.5, 2].map((val) => (
                      <button
                        key={val}
                        type="button"
                        className={`schedule-chip-btn ${formConfig.sundayWorkDayCredit === val ? 'active' : ''}`}
                        onClick={() =>
                          setFormConfig((prev) => ({ ...prev, sundayWorkDayCredit: val }))
                        }
                        disabled={!canUpdate}
                      >
                        {val} công
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            </section>
          </div>

          {/* Live preview summary */}
          <div className="schedule-summary-banner">
            <div className="schedule-summary-item">
              <span className="schedule-summary-label">Khung giờ hành chính</span>
              <span className="schedule-summary-value">
                {formConfig.morningStart}–{formConfig.morningEnd} &amp; {formConfig.afternoonStart}–
                {formConfig.afternoonEnd}
              </span>
            </div>
            <div className="schedule-summary-item">
              <span className="schedule-summary-label">Nghỉ trưa / Giờ chuẩn</span>
              <span className="schedule-summary-value">
                {configSummaryStats.lunchMins} phút · {configSummaryStats.standardHours}h/ngày
              </span>
            </div>
            <div className="schedule-summary-item">
              <span className="schedule-summary-label">Mốc tính đi muộn</span>
              <span className="schedule-summary-value">
                Sau {configSummaryStats.lateAfter} (+{formConfig.lateGraceMinutes}p)
              </span>
            </div>
            <div className="schedule-summary-item">
              <span className="schedule-summary-label">Điều kiện OT</span>
              <span className="schedule-summary-value">
                Ra ≥ {formConfig.overtimeMinCheckout} (tính từ {formConfig.overtimeStart}) →{' '}
                {formatWorkDayNumber(formConfig.overtimeWorkDayCredit)} công
              </span>
            </div>
          </div>

          {canUpdate && (
            <div className="schedule-config-footer">
              <div className="schedule-footer-note">
                <Info size={16} />
                <span>
                  Thay đổi cấu hình sẽ áp dụng ngay cho bảng công tháng, bảng công ngày và xuất Excel.
                </span>
              </div>
              <div className="schedule-footer-actions">
                <button
                  type="button"
                  className="action-btn-outline"
                  onClick={handleResetDefaultForm}
                  disabled={savingConfig}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                >
                  <RotateCcw size={15} />
                  <span>Khôi phục mặc định</span>
                </button>
                <button
                  type="submit"
                  className="action-btn-primary"
                  disabled={savingConfig}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                >
                  <Save size={15} />
                  <span>{savingConfig ? 'Đang lưu...' : 'Lưu cấu hình lịch làm việc'}</span>
                </button>
              </div>
            </div>
          )}
        </form>
      )}

      {/* === SUBTAB 2: HOLIDAYS === */}
      {subTab === 'holidays' && (
        <section className="schedule-card">
          <div className="schedule-toolbar">
            <div className="schedule-toolbar-left">
              <div className="schedule-year-picker">
                <button
                  type="button"
                  className="nav-btn"
                  onClick={() => setHolidayYear((y) => y - 1)}
                  aria-label="Năm trước"
                >
                  <ChevronLeft size={16} />
                </button>
                <span>Năm {holidayYear}</span>
                <button
                  type="button"
                  className="nav-btn"
                  onClick={() => setHolidayYear((y) => y + 1)}
                  aria-label="Năm sau"
                >
                  <ChevronRight size={16} />
                </button>
              </div>
              <span className="schedule-card-subtitle">
                Quản lý ngày lễ/nghỉ lễ và tùy chỉnh số ngày công cho từng ngày lễ.
              </span>
            </div>

            {canUpdate && (
              <div className="schedule-toolbar-right">
                <button
                  type="button"
                  className="action-btn-outline"
                  onClick={handleQuickAddStandardHolidays}
                  disabled={holidaySaving}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                >
                  <Sparkles size={15} />
                  <span>Thêm nhanh lễ cố định {holidayYear}</span>
                </button>
                <button
                  type="button"
                  className="action-btn-primary"
                  onClick={openCreateHolidayModal}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                >
                  <Plus size={16} />
                  <span>Thêm ngày lễ</span>
                </button>
              </div>
            )}
          </div>

          {holidaysLoading ? (
            <div className="loading-overlay">Đang tải danh sách ngày lễ...</div>
          ) : holidays.length === 0 ? (
            <div className="schedule-empty-state">
              <CalendarDays size={36} />
              <div>
                <strong>Chưa có ngày lễ nào được thiết lập cho năm {holidayYear}</strong>
              </div>
              <span>
                Thêm ngày lễ để hệ thống tự động miễn chấm vắng và cộng ngày công ngày lễ theo cấu hình.
              </span>
            </div>
          ) : (
            <div className="schedule-table-wrap">
              <table className="schedule-table schedule-holidays-table">
                <thead>
                  <tr>
                    <th className="schedule-col-date">Ngày lễ</th>
                    <th className="schedule-col-weekday">Thứ</th>
                    <th className="schedule-col-name">Tên ngày lễ / Nghỉ lễ</th>
                    <th className="schedule-col-credit">Ngày công nghỉ lễ</th>
                    <th className="schedule-col-credit-worked">Ngày công đi làm lễ</th>
                    <th className="schedule-col-note">Ghi chú</th>
                    {canUpdate && <th className="schedule-col-actions">Hành động</th>}
                  </tr>
                </thead>
                <tbody>
                  {holidays.map((item) => (
                    <tr key={item.id} className="schedule-table-row">
                      <td className="schedule-col-date number-cell">
                        <strong>{formatDateVi(item.holidayDate)}</strong>
                      </td>
                      <td className="schedule-col-weekday">{getWeekdayVi(item.holidayDate)}</td>
                      <td className="schedule-col-name">
                        <strong>{item.name}</strong>
                      </td>
                      <td className="schedule-col-credit">
                        <span
                          className={`schedule-credit-pill ${item.workDayCredit > 0 ? 'paid' : 'unpaid'}`}
                        >
                          {formatWorkDayNumber(item.workDayCredit)} công
                        </span>
                      </td>
                      <td className="schedule-col-credit-worked">
                        <span className="schedule-credit-pill worked">
                          {formatWorkDayNumber(item.workedWorkDayCredit)} công
                        </span>
                      </td>
                      <td className="schedule-col-note">{item.note || '-'}</td>
                      {canUpdate && (
                        <td className="schedule-col-actions">
                          <div className="schedule-row-actions">
                            <button
                              type="button"
                              className="schedule-icon-btn"
                              onClick={() => openEditHolidayModal(item)}
                            >
                              <Edit3 size={13} />
                              <span>Sửa công</span>
                            </button>
                            <button
                              type="button"
                              className="schedule-icon-btn danger"
                              onClick={() => handleDeleteHoliday(item)}
                              aria-label={`Xóa ${item.name}`}
                            >
                              <Trash2 size={13} />
                            </button>
                          </div>
                        </td>
                      )}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      {/* === SUBTAB 3: CUSTOM EMPLOYEE SHIFTS === */}
      {subTab === 'shifts' && (
        <section className="schedule-card">
          <div className="schedule-toolbar">
            <div className="schedule-toolbar-left">
              <div className="schedule-year-picker">
                <button
                  type="button"
                  className="nav-btn"
                  onClick={prevShiftMonth}
                  aria-label="Tháng trước"
                >
                  <ChevronLeft size={16} />
                </button>
                <span>
                  T{String(shiftMonth).padStart(2, '0')}/{shiftYear}
                </span>
                <button
                  type="button"
                  className="nav-btn"
                  onClick={nextShiftMonth}
                  aria-label="Tháng sau"
                >
                  <ChevronRight size={16} />
                </button>
              </div>

              <select
                className="schedule-input"
                style={{ width: 'auto', minWidth: 210 }}
                value={shiftEmployeeFilter}
                onChange={(e) => setShiftEmployeeFilter(e.target.value)}
                aria-label="Lọc theo nhân viên"
              >
                <option value="">Tất cả nhân viên</option>
                {employees.map((emp) => (
                  <option key={emp.id} value={emp.id}>
                    {emp.name} ({emp.employeeCode})
                  </option>
                ))}
              </select>
            </div>

            {canUpdate && (
              <div className="schedule-toolbar-right">
                <button
                  type="button"
                  className="action-btn-primary"
                  onClick={openCreateShiftModal}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                >
                  <Plus size={16} />
                  <span>Thiết lập ca làm việc riêng</span>
                </button>
              </div>
            )}
          </div>

          {shiftsLoading ? (
            <div className="loading-overlay">Đang tải danh sách lịch ca riêng...</div>
          ) : customSchedules.length === 0 ? (
            <div className="schedule-empty-state">
              <Users size={36} />
              <div>
                <strong>
                  Chưa có ca làm việc riêng trong tháng {shiftMonth}/{shiftYear}
                </strong>
              </div>
              <span>
                Tất cả nhân viên đang áp dụng khung giờ hành chính chung ({scheduleConfig.morningStart}{' '}
                – {scheduleConfig.afternoonEnd}).
              </span>
            </div>
          ) : (
            <div className="schedule-table-wrap">
              <table className="schedule-table schedule-shifts-table">
                <thead>
                  <tr>
                    <th className="schedule-col-employee">Nhân viên</th>
                    <th className="schedule-col-date-wide">Ngày áp dụng</th>
                    <th className="schedule-col-shift-time">Giờ bắt đầu – Kết thúc ca</th>
                    <th className="schedule-col-shift-custom">Tùy chỉnh nghỉ trưa / OT</th>
                    <th className="schedule-col-note">Ghi chú</th>
                    {canUpdate && <th className="schedule-col-actions-compact">Hành động</th>}
                  </tr>
                </thead>
                <tbody>
                  {customSchedules.map((item) => (
                    <tr key={item.id} className="schedule-table-row">
                      <td className="schedule-col-employee">
                        <div className="emp-info">
                          <span className="emp-name">{item.employeeName}</span>
                          {item.employeeCode && (
                            <span className="emp-code">{item.employeeCode}</span>
                          )}
                        </div>
                      </td>
                      <td className="schedule-col-date-wide number-cell">
                        <strong>{formatDateVi(item.workDate)}</strong> ({getWeekdayVi(item.workDate)})
                      </td>
                      <td className="schedule-col-shift-time">
                        <span className="shift-badge">
                          {item.shiftStart} – {item.shiftEnd}
                        </span>
                      </td>
                      <td className="schedule-col-shift-custom">
                        {item.morningEnd || item.afternoonStart || item.overtimeStart || item.overtimeMinCheckout ? (
                          <div style={{ fontSize: 12.5 }}>
                            {(item.morningEnd || item.afternoonStart) && (
                              <div>
                                Trưa: {item.morningEnd || scheduleConfig.morningEnd} –{' '}
                                {item.afternoonStart || scheduleConfig.afternoonStart}
                              </div>
                            )}
                            {(item.overtimeStart || item.overtimeMinCheckout) && (
                              <div>
                                OT: từ {item.overtimeStart || scheduleConfig.overtimeStart} (ra ≥{' '}
                                {item.overtimeMinCheckout || scheduleConfig.overtimeMinCheckout})
                              </div>
                            )}
                          </div>
                        ) : (
                          <span className="schedule-field-hint">Theo cấu hình chung</span>
                        )}
                      </td>
                      <td className="schedule-col-note">{item.note || '-'}</td>
                      {canUpdate && (
                        <td className="schedule-col-actions-compact">
                          <div className="schedule-row-actions">
                            <button
                              type="button"
                              className="schedule-icon-btn"
                              onClick={() => openEditShiftModal(item)}
                            >
                              <Edit3 size={13} />
                              <span>Sửa</span>
                            </button>
                            <button
                              type="button"
                              className="schedule-icon-btn danger"
                              onClick={() => handleDeleteCustomShift(item)}
                              aria-label="Xóa ca riêng"
                            >
                              <Trash2 size={13} />
                            </button>
                          </div>
                        </td>
                      )}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}

      {/* === MODAL: ADD / EDIT HOLIDAY === */}
      {holidayModalOpen && (
        <div className="modal-overlay" onClick={() => setHolidayModalOpen(false)}>
          <div
            ref={holidayDialogRef}
            className="modal-content modal-content--narrow"
            role="dialog"
            aria-modal="true"
            aria-label={editingHoliday ? 'Chỉnh sửa ngày lễ' : 'Thêm ngày lễ / nghỉ lễ'}
            tabIndex={-1}
            onClick={(e) => e.stopPropagation()}
          >
            <div className="modal-header">
              <h3 className="modal-title">
                {editingHoliday ? 'Chỉnh sửa ngày lễ & ngày công' : 'Thêm ngày lễ / nghỉ lễ'}
              </h3>
              <button
                type="button"
                className="modal-close"
                onClick={() => setHolidayModalOpen(false)}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveHoliday}>
              <div className="modal-body modal-body--gap">
                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="holiday-name-input">
                    <span>Tên ngày lễ / đợt nghỉ lễ *</span>
                  </label>
                  <input
                    id="holiday-name-input"
                    type="text"
                    className="schedule-input"
                    placeholder="Ví dụ: Quốc khánh 2/9, Tết Nguyên Đán, Giỗ Tổ Hùng Vương..."
                    value={holidayName}
                    onChange={(e) => setHolidayName(e.target.value)}
                    required
                  />
                </div>

                <div className="schedule-form-grid">
                  <div className="schedule-field">
                    <label className="schedule-field-label" htmlFor="holiday-from-date">
                      <span>{editingHoliday ? 'Ngày lễ *' : 'Từ ngày *'}</span>
                    </label>
                    <input
                      id="holiday-from-date"
                      type="date"
                      className="schedule-input"
                      value={holidayFromDate}
                      onChange={(e) => {
                        setHolidayFromDate(e.target.value);
                        if (!editingHoliday && (!holidayToDate || holidayToDate < e.target.value)) {
                          setHolidayToDate(e.target.value);
                        }
                      }}
                      required
                    />
                  </div>

                  {!editingHoliday && (
                    <div className="schedule-field">
                      <label className="schedule-field-label" htmlFor="holiday-to-date">
                        <span>Đến ngày</span>
                      </label>
                      <input
                        id="holiday-to-date"
                        type="date"
                        className="schedule-input"
                        value={holidayToDate}
                        min={holidayFromDate}
                        onChange={(e) => setHolidayToDate(e.target.value)}
                      />
                    </div>
                  )}
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="holiday-workday-credit">
                    <span>Ngày công của ngày lễ (khi nghỉ lễ) *</span>
                    <span className="schedule-field-hint">Tùy chỉnh 0 – 5 công</span>
                  </label>
                  <input
                    id="holiday-workday-credit"
                    type="number"
                    min={0}
                    max={5}
                    step={0.25}
                    className="schedule-input"
                    value={holidayWorkDayCredit}
                    onChange={(e) => setHolidayWorkDayCredit(e.target.value)}
                    required
                  />
                  <div className="schedule-preset-chips">
                    {[0, 0.5, 1, 1.5, 2, 3].map((val) => (
                      <button
                        key={val}
                        type="button"
                        className={`schedule-chip-btn ${Number(holidayWorkDayCredit) === val ? 'active' : ''}`}
                        onClick={() => setHolidayWorkDayCredit(String(val))}
                      >
                        {val} công
                      </button>
                    ))}
                  </div>
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="holiday-worked-credit">
                    <span>Ngày công khi nhân viên đi làm ngày lễ *</span>
                    <span className="schedule-field-hint">Nếu có chấm công</span>
                  </label>
                  <input
                    id="holiday-worked-credit"
                    type="number"
                    min={0}
                    max={5}
                    step={0.25}
                    className="schedule-input"
                    value={holidayWorkedCredit}
                    onChange={(e) => setHolidayWorkedCredit(e.target.value)}
                    required
                  />
                  <div className="schedule-preset-chips">
                    {[1.5, 2, 2.5, 3].map((val) => (
                      <button
                        key={val}
                        type="button"
                        className={`schedule-chip-btn ${Number(holidayWorkedCredit) === val ? 'active' : ''}`}
                        onClick={() => setHolidayWorkedCredit(String(val))}
                      >
                        {val} công
                      </button>
                    ))}
                  </div>
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="holiday-note-input">
                    <span>Ghi chú</span>
                  </label>
                  <textarea
                    id="holiday-note-input"
                    className="edit-note-textarea"
                    rows={2}
                    placeholder="Ghi chú chính sách nghỉ lễ (tùy chọn)..."
                    value={holidayNote}
                    onChange={(e) => setHolidayNote(e.target.value)}
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button
                  type="button"
                  className="action-btn-outline"
                  onClick={() => setHolidayModalOpen(false)}
                  disabled={holidaySaving}
                >
                  Hủy
                </button>
                <button type="submit" className="action-btn-primary" disabled={holidaySaving}>
                  {holidaySaving ? 'Đang lưu...' : 'Lưu ngày lễ'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* === MODAL: ADD / EDIT CUSTOM EMPLOYEE SHIFT === */}
      {shiftModalOpen && (
        <div className="modal-overlay" onClick={() => setShiftModalOpen(false)}>
          <div
            ref={shiftDialogRef}
            className="modal-content schedule-modal-wide"
            role="dialog"
            aria-modal="true"
            aria-label="Thiết lập ca làm việc riêng"
            tabIndex={-1}
            onClick={(e) => e.stopPropagation()}
          >
            <div className="modal-header">
              <h3 className="modal-title">Thiết lập ca làm việc riêng cho nhân viên</h3>
              <button
                type="button"
                className="modal-close"
                onClick={() => setShiftModalOpen(false)}
              >
                <X size={20} />
              </button>
            </div>

            <form onSubmit={handleSaveCustomShift}>
              <div className="modal-body modal-body--gap">
                <div className="schedule-field">
                  <div className="schedule-field-label">
                    <span>Chọn nhân viên ({shiftEmployeeIds.length} đã chọn) *</span>
                    <div style={{ display: 'flex', gap: 8 }}>
                      <button
                        type="button"
                        className="schedule-chip-btn"
                        onClick={() => setShiftEmployeeIds(employees.map((e) => e.id))}
                      >
                        Chọn tất cả
                      </button>
                      <button
                        type="button"
                        className="schedule-chip-btn"
                        onClick={() => setShiftEmployeeIds([])}
                      >
                        Bỏ chọn
                      </button>
                    </div>
                  </div>
                  <div className="schedule-emp-picker">
                    {employees.map((emp) => {
                      const selected = shiftEmployeeIds.includes(emp.id);
                      return (
                        <label
                          key={emp.id}
                          className={`schedule-emp-option ${selected ? 'selected' : ''}`}
                        >
                          <input
                            type="checkbox"
                            checked={selected}
                            onChange={() => toggleShiftEmployee(emp.id)}
                          />
                          <span>
                            {emp.name} <small>({emp.employeeCode})</small>
                          </span>
                        </label>
                      );
                    })}
                  </div>
                </div>

                <div className="schedule-form-grid">
                  <div className="schedule-field">
                    <label className="schedule-field-label" htmlFor="shift-from-date">
                      <span>Từ ngày *</span>
                    </label>
                    <input
                      id="shift-from-date"
                      type="date"
                      className="schedule-input"
                      value={shiftFromDate}
                      onChange={(e) => {
                        setShiftFromDate(e.target.value);
                        if (!shiftToDate || shiftToDate < e.target.value) {
                          setShiftToDate(e.target.value);
                        }
                      }}
                      required
                    />
                  </div>
                  <div className="schedule-field">
                    <label className="schedule-field-label" htmlFor="shift-to-date">
                      <span>Đến ngày *</span>
                    </label>
                    <input
                      id="shift-to-date"
                      type="date"
                      className="schedule-input"
                      value={shiftToDate}
                      min={shiftFromDate}
                      onChange={(e) => setShiftToDate(e.target.value)}
                      required
                    />
                  </div>
                </div>

                <label className="schedule-checkbox-row">
                  <input
                    type="checkbox"
                    checked={shiftSkipSundays}
                    onChange={(e) => setShiftSkipSundays(e.target.checked)}
                  />
                  <span>Tự động bỏ qua Chủ Nhật trong khoảng ngày đã chọn</span>
                </label>

                <div className="schedule-form-grid">
                  <div className="schedule-field">
                    <label className="schedule-field-label">
                      <span>Giờ bắt đầu ca làm việc *</span>
                    </label>
                    <TimePicker24h value={shiftStart} onChange={setShiftStart} />
                  </div>
                  <div className="schedule-field">
                    <label className="schedule-field-label">
                      <span>Giờ kết thúc ca làm việc *</span>
                    </label>
                    <TimePicker24h value={shiftEnd} onChange={setShiftEnd} />
                  </div>
                </div>

                <div>
                  <button
                    type="button"
                    className="schedule-advanced-toggle"
                    onClick={() => setUseCustomBreakAndOt((prev) => !prev)}
                  >
                    {useCustomBreakAndOt ? <ChevronUp size={15} /> : <ChevronDown size={15} />}
                    <span>
                      {useCustomBreakAndOt
                        ? 'Ẩn tùy chỉnh nghỉ trưa & giờ OT riêng'
                        : 'Tùy chỉnh nghỉ trưa & thời gian OT riêng cho ca này'}
                    </span>
                  </button>

                  {useCustomBreakAndOt && (
                    <div className="schedule-form-grid" style={{ marginTop: 10 }}>
                      <div className="schedule-field">
                        <label className="schedule-field-label">
                          <span>Kết thúc ca sáng</span>
                        </label>
                        <TimePicker24h value={customMorningEnd} onChange={setCustomMorningEnd} />
                      </div>
                      <div className="schedule-field">
                        <label className="schedule-field-label">
                          <span>Bắt đầu ca chiều</span>
                        </label>
                        <TimePicker24h
                          value={customAfternoonStart}
                          onChange={setCustomAfternoonStart}
                        />
                      </div>
                      <div className="schedule-field">
                        <label className="schedule-field-label">
                          <span>Giờ bắt đầu tính OT</span>
                        </label>
                        <TimePicker24h value={customOtStart} onChange={setCustomOtStart} />
                      </div>
                      <div className="schedule-field">
                        <label className="schedule-field-label">
                          <span>Mốc giờ ra tối thiểu tính OT</span>
                        </label>
                        <TimePicker24h
                          value={customOtMinCheckout}
                          onChange={setCustomOtMinCheckout}
                        />
                      </div>
                    </div>
                  )}
                </div>

                <div className="schedule-field">
                  <label className="schedule-field-label" htmlFor="shift-note-input">
                    <span>Ghi chú ca làm việc</span>
                  </label>
                  <textarea
                    id="shift-note-input"
                    className="edit-note-textarea"
                    rows={2}
                    placeholder="Ví dụ: Ca sớm hỗ trợ công trình, điều chỉnh giờ hành chính..."
                    value={shiftNote}
                    onChange={(e) => setShiftNote(e.target.value)}
                  />
                </div>
              </div>

              <div className="modal-footer">
                <button
                  type="button"
                  className="action-btn-outline"
                  onClick={() => setShiftModalOpen(false)}
                  disabled={shiftSaving}
                >
                  Hủy
                </button>
                <button type="submit" className="action-btn-primary" disabled={shiftSaving}>
                  {shiftSaving ? 'Đang lưu...' : 'Lưu ca làm việc'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
