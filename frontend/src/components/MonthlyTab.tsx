import { usePermissionCheck } from '../utils/permissionContext';
import React, { useState, useEffect, useLayoutEffect, useRef, useCallback } from 'react';
import { createPortal } from 'react-dom';
import {
  Search, Download, ExternalLink, Edit3, ChevronRight, X, Calendar,
  Clock, Zap, CalendarCheck, AlertTriangle, LayoutGrid, CalendarDays,
  CalendarRange, ChevronUp, CalendarCog
} from '@/components/icons';
import type { EmployeeMonthlyStats, EmployeeHistoryResponse } from '../mockData';
import type { WorkHoliday, WorkScheduleConfig } from '../types/workSchedule';
import {
  DEFAULT_WORK_SCHEDULE_CONFIG,
  formatWorkDayNumber,
  getScheduleTimingRules,
  isOvertimeTimePair,
  parseTimeToMinutes,
} from '../types/workSchedule';
import { getAvatarLetters, normalizeHistoryResponse, DAILY_STATUS_LABEL_MAP } from '../utils/employee';
import { getAuthHeaders } from '../utils/auth';
import { useDialogA11y } from '../hooks/useMotion';
import { computeFloatingTooltipPosition, type TooltipAnchorRect } from './monthlyTooltipUtils';
import './MonthlyTab.css';

interface MonthlyTabProps {
  filteredEmployees: EmployeeMonthlyStats[];
  searchTerm: string;
  setSearchTerm: (term: string) => void;
  currentMonth: number;
  currentYear: number;
  loading: boolean;
  handleExportExcel: () => void;
  setHistoryEmployee: (emp: { id: string; name: string; dept: string } | null) => void;
  showToast: (message: string) => void;
  scheduleConfig?: WorkScheduleConfig;
  monthHolidays?: Record<string | number, WorkHoliday>;
  onOpenScheduleTab?: () => void;
}

interface HoveredDayTooltip {
  dateLabel: string;
  statusChar: string;
  statusLabel: string;
  dayTimes: string | null;
  workHours: number | string | undefined;
  updateReason: string | undefined;
  anchorRect: TooltipAnchorRect;
}

export const MonthlyTab: React.FC<MonthlyTabProps> = ({
  filteredEmployees,
  searchTerm,
  setSearchTerm,
  currentMonth,
  currentYear,
  loading,
  handleExportExcel,
  setHistoryEmployee,
  showToast,
  scheduleConfig = DEFAULT_WORK_SCHEDULE_CONFIG,
  monthHolidays,
  onOpenScheduleTab,
}) => {
  const canAction = usePermissionCheck();
  const standardDays = scheduleConfig.standardWorkDays || 26;
  const [expandedEmployeeId, setExpandedEmployeeId] = useState<string | null>(null);
  const [expandedLogs, setExpandedLogs] = useState<Record<string, EmployeeHistoryResponse>>({});
  const [expandedLogsLoading, setExpandedLogsLoading] = useState<Record<string, boolean>>({});

  // Chế độ hiển thị trên di động: 'overview' (thu gọn tổng quan) hoặc 'daily' (xem chi tiết theo ngày 1-31)
  const [mobileViewMode, setMobileViewMode] = useState<'overview' | 'daily'>('overview');
  // Xem chi tiết 31 ngày riêng cho từng thẻ nhân viên khi ở chế độ tổng quan
  const [individualExpandedDays, setIndividualExpandedDays] = useState<Record<string, boolean>>({});

  const toggleIndividualDays = (empId: string, e: React.MouseEvent) => {
    e.stopPropagation();
    setIndividualExpandedDays(prev => ({
      ...prev,
      [empId]: !prev[empId],
    }));
  };

  const daysInMonth = new Date(currentYear, currentMonth, 0).getDate();
  const drawerRef = useRef<HTMLElement>(null);
  const tooltipRef = useRef<HTMLDivElement>(null);
  const [hoveredDayTooltip, setHoveredDayTooltip] = useState<HoveredDayTooltip | null>(null);
  const [tooltipPos, setTooltipPos] = useState<{
    top: number;
    left: number;
    placement: 'top' | 'bottom';
    arrowLeft: number;
  }>({ top: -9999, left: -9999, placement: 'top', arrowLeft: 85 });

  const showDayTooltip = useCallback(
    (el: HTMLElement, payload: Omit<HoveredDayTooltip, 'anchorRect'>) => {
      const rect = el.getBoundingClientRect();
      setHoveredDayTooltip({
        ...payload,
        anchorRect: { top: rect.top, bottom: rect.bottom, left: rect.left, width: rect.width },
      });
    },
    []
  );

  const hideDayTooltip = useCallback(() => {
    setHoveredDayTooltip(null);
  }, []);

  useEffect(() => {
    if (!hoveredDayTooltip) return;
    const clear = () => setHoveredDayTooltip(null);
    window.addEventListener('scroll', clear, true);
    window.addEventListener('resize', clear);
    return () => {
      window.removeEventListener('scroll', clear, true);
      window.removeEventListener('resize', clear);
    };
  }, [hoveredDayTooltip]);

  useEffect(() => {
    if (expandedEmployeeId) {
      setHoveredDayTooltip(null);
    }
  }, [expandedEmployeeId]);

  useLayoutEffect(() => {
    if (!hoveredDayTooltip || !tooltipRef.current) return;
    const tipRect = tooltipRef.current.getBoundingClientRect();
    setTooltipPos(
      computeFloatingTooltipPosition(
        hoveredDayTooltip.anchorRect,
        { width: tipRect.width, height: tipRect.height },
        { width: window.innerWidth, height: window.innerHeight }
      )
    );
  }, [hoveredDayTooltip]);

  // Đóng Drawer khi nhấn Escape, giữ focus bên trong và khôi phục focus khi đóng
  useDialogA11y(Boolean(expandedEmployeeId), () => setExpandedEmployeeId(null), drawerRef);

  // Tải chi tiết lịch sử chấm công của nhân viên được chọn
  useEffect(() => {
    if (!expandedEmployeeId) return;
    if (expandedLogs[expandedEmployeeId] || expandedLogsLoading[expandedEmployeeId]) return;

    const fetchExpandedLog = async () => {
      setExpandedLogsLoading(prev => ({ ...prev, [expandedEmployeeId]: true }));
      try {
        const response = await fetch(
          `/api/attendance/${expandedEmployeeId}/logs?year=${currentYear}&month=${currentMonth}`,
          { headers: getAuthHeaders() }
        );
        if (!response.ok) throw new Error('Không thể tải lịch sử chi tiết từ server');
        const apiData = await response.json();
        if (apiData?.data) {
          setExpandedLogs(prev => ({
            ...prev,
            [expandedEmployeeId]: normalizeHistoryResponse(apiData.data),
          }));
        }
      } catch (err) {
        console.error('Lỗi tải lịch sử chi tiết cho:', expandedEmployeeId, err);
        setExpandedLogs(prev => ({
          ...prev,
          [expandedEmployeeId]: {
            employee: { id: expandedEmployeeId, name: '', dept: '', shiftName: '', shiftStart: '', shiftEnd: '' },
            summary: { workDays: 0, totalHours: 0, lateCount: 0, absentDays: 0, overtimeHours: 0 },
            days: [],
          },
        }));
      } finally {
        setExpandedLogsLoading(prev => ({ ...prev, [expandedEmployeeId]: false }));
      }
    };

    fetchExpandedLog();
  }, [expandedEmployeeId, currentYear, currentMonth, expandedLogs, expandedLogsLoading]);

  const now = new Date();
  const isCurrentYear = now.getFullYear() === currentYear;
  const isCurrentMonth = (now.getMonth() + 1) === currentMonth;
  const todayDate = now.getDate();

  const getDayTimesDisplay = (
    emp: EmployeeMonthlyStats,
    dayNum: number,
    char: string,
    isToday: boolean
  ): string | null => {
    // 1. Dữ liệu thời gian chính xác từ API backend (dailyTimes map)
    let dt = emp.dailyTimes?.[dayNum] || emp.dailyTimes?.[String(dayNum)];

    // 2. Fallback sang log chi tiết đã tải nếu có
    if (!dt) {
      const empLog = expandedLogs[emp.id];
      if (empLog?.days) {
        const dateStr = `${currentYear}-${currentMonth.toString().padStart(2, '0')}-${dayNum.toString().padStart(2, '0')}`;
        const dayLog = empLog.days.find(d => d.date === dateStr);
        if (dayLog?.events && dayLog.events.length > 0) {
          const inEvt = dayLog.events.find(e => e.type === 'CHECK_IN');
          const outEvt = dayLog.events.find(e => e.type === 'CHECK_OUT');
          if (inEvt && outEvt) {
            dt = `Vào: ${inEvt.logTime} | Ra: ${outEvt.logTime}`;
          } else if (inEvt) {
            dt = isToday ? `Vào: ${inEvt.logTime} (Đang làm)` : `Vào: ${inEvt.logTime}`;
          } else if (outEvt) {
            dt = `Ra: ${outEvt.logTime}`;
          }
        }
      }
    }

    // 3. Fallback sang ghi chú chỉnh sửa nếu có chứa khung giờ [HH:mm - HH:mm]
    if (!dt) {
      const note = emp.updateNotes?.[dayNum] || emp.updateNotes?.[String(dayNum)];
      if (note) {
        const match = note.match(/\[(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})\]/);
        if (match) {
          dt = `Vào: ${match[1]} | Ra: ${match[2]}`;
        }
      }
    }

    // 4. Fallback giả lập trực quan khi chưa có log DB chi tiết cho các ngày làm việc
    if (!dt) {
      if (isToday) {
        if (char === 'p' || char === 'l') {
          dt = `Vào: ${scheduleConfig.morningStart} (Đang làm)`;
        }
      } else {
        if (char === 'p') {
          dt = `Vào: ${scheduleConfig.morningStart} | Ra: ${scheduleConfig.afternoonEnd}`;
        } else if (char === 'l') {
          dt = `Vào muộn | Ra: ${scheduleConfig.afternoonEnd}`;
        } else if (char === 'o') {
          dt = `Vào: ${scheduleConfig.morningStart} | Ra: ${scheduleConfig.overtimeMinCheckout}`;
        } else if (char === 'm') {
          dt = `Vào: ${scheduleConfig.morningStart} | Ra: ${scheduleConfig.morningEnd}`;
        } else if (char === 'c') {
          dt = `Vào: ${scheduleConfig.afternoonStart} | Ra: ${scheduleConfig.afternoonEnd}`;
        }
      }
    }

    return dt || null;
  };

  const buildCalendarDays = (emp: EmployeeMonthlyStats) => {
    const numDays = new Date(currentYear, currentMonth, 0).getDate();
    const firstDayOfWeek = new Date(currentYear, currentMonth - 1, 1).getDay();
    const spacerCount = firstDayOfWeek === 0 ? 6 : firstDayOfWeek - 1;

    const days: { day: number; state: string }[] = [];
    for (let s = 0; s < spacerCount; s++) days.push({ day: -1, state: 'empty' });
    for (let d = 1; d <= numDays; d++) {
      const char = emp.dailyPattern[d - 1] || 'a';
      days.push({ day: d, state: char });
    }
    return days;
  };

  const selectedEmployee = filteredEmployees.find(emp => emp.id === expandedEmployeeId) || null;

  // Render Side Drawer (Panel trượt từ phải sang)
  const renderDrawer = (emp: EmployeeMonthlyStats) => {

    return (
      <div
        className="monthly-drawer-backdrop"
        onClick={() => setExpandedEmployeeId(null)}
      >
        <aside
          ref={drawerRef}
          className="monthly-drawer-panel"
          onClick={(e) => e.stopPropagation()}
          role="dialog"
          aria-modal="true"
          aria-label={`Chi tiết chấm công của ${emp.name}`}
          tabIndex={-1}
        >
          <header className="monthly-drawer-header">
            <div className="drawer-header-left">
              <div className="avatar-badge large">
                {getAvatarLetters(emp.name)}
              </div>
              <div className="drawer-emp-info">
                <div className="drawer-emp-name-row">
                  <h3 className="drawer-emp-name" title={emp.name}>{emp.name}</h3>
                  <span className="drawer-month-badge">
                    Tháng {currentMonth}/{currentYear}
                  </span>
                </div>
                <div className="drawer-emp-meta">
                  <span className="drawer-emp-code">{emp.employeeCode}</span>
                  {emp.dept && (
                    <>
                      <span className="dot-divider">•</span>
                      <span className="drawer-emp-dept">{emp.dept}</span>
                    </>
                  )}
                </div>
              </div>
            </div>

            <button
              className="drawer-close-btn"
              onClick={() => setExpandedEmployeeId(null)}
              title="Đóng chi tiết (ESC)"
              aria-label="Đóng"
            >
              <X size={20} />
            </button>
          </header>

          <div className="monthly-drawer-body">
            {/* 5 Thẻ tóm tắt chỉ số đầu Drawer với icon rõ ràng */}
            <div className="drawer-stats-section">
              <div className="drawer-stat-card">
                <div className="drawer-stat-icon-wrap blue">
                  <Clock size={14} />
                </div>
                <span className="drawer-stat-val text-blue">{emp.totalHours}h</span>
                <span className="drawer-stat-lbl">Tổng giờ</span>
              </div>
              <div className="drawer-stat-card">
                <div className="drawer-stat-icon-wrap purple">
                  <Zap size={14} />
                </div>
                <span className="drawer-stat-val text-purple">{emp.overtimeHours}h</span>
                <span className="drawer-stat-lbl">Tăng ca</span>
              </div>
              <div className="drawer-stat-card">
                <div className="drawer-stat-icon-wrap green">
                  <CalendarCheck size={14} />
                </div>
                <span className="drawer-stat-val text-green">{emp.workDays}</span>
                <span className="drawer-stat-lbl">Ngày làm</span>
              </div>
              <div className="drawer-stat-card">
                <div className="drawer-stat-icon-wrap amber">
                  <Clock size={14} />
                </div>
                <span className={`drawer-stat-val ${emp.lateCount > 0 ? 'text-amber' : ''}`}>
                  {emp.lateCount}
                </span>
                <span className="drawer-stat-lbl">Đi muộn</span>
              </div>
              <div className="drawer-stat-card">
                <div className="drawer-stat-icon-wrap red">
                  <AlertTriangle size={14} />
                </div>
                <span className={`drawer-stat-val ${emp.absentDays > 0 ? 'text-red' : ''}`}>
                  {emp.absentDays}
                </span>
                <span className="drawer-stat-lbl">Vắng KP</span>
              </div>
            </div>

            {/* Lịch chi tiết chấm công trong tháng */}
            <div className="drawer-calendar-section">
              <div className="drawer-calendar-header">
                <div className="calendar-header-title">
                  <Calendar size={16} />
                  <span>Lịch chi tiết chấm công</span>
                </div>
                <span className="calendar-header-sub">
                  Tháng {currentMonth}/{currentYear}
                </span>
              </div>

              {expandedLogsLoading[emp.id] ? (
                <div className="calendar-loading-state">
                  <span>Đang tải lịch sử chấm công...</span>
                </div>
              ) : (
                <div className="drawer-calendar-box">
                  {/* Header các thứ trong tuần (Chia đều chính xác 7 cột) */}
                  <div className="calendar-weekdays-header">
                    {['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'].map((w) => (
                      <div key={w} className={`weekday-col ${w === 'CN' || w === 'T7' ? 'weekend' : ''}`}>
                        {w}
                      </div>
                    ))}
                  </div>

                  <div className="calendar-grid">
                    {buildCalendarDays(emp).map((dayObj, dIndex) => {
                      if (dayObj.day === -1) {
                        return <div key={`empty-${dIndex}`} className="calendar-cell empty" />;
                      }

                      const isToday = isCurrentYear && isCurrentMonth && dayObj.day === todayDate;
                      const d = new Date(currentYear, currentMonth - 1, dayObj.day);
                      const isSunday = d.getDay() === 0;
                      const isSaturday = d.getDay() === 6;
                      const isWeekendDay = isSunday || isSaturday;

                      const empLog = expandedLogs[emp.id];
                      const dateStr = `${currentYear}-${currentMonth.toString().padStart(2, '0')}-${dayObj.day.toString().padStart(2, '0')}`;
                      const dayLog = empLog?.days.find(item => item.date === dateStr);
                      const checkInEvent = dayLog?.events?.find(e => e.type === 'CHECK_IN');
                      const checkOutEvent = dayLog?.events?.find(e => e.type === 'CHECK_OUT');

                      const holidayInfo = monthHolidays?.[dayObj.day] || monthHolidays?.[String(dayObj.day)];
                      const effectiveConfig = empLog?.scheduleConfig || scheduleConfig;
                      const effectiveRules = getScheduleTimingRules(effectiveConfig);

                      const isOvertimeLogTime = (logTime?: string): boolean => {
                        return isOvertimeTimePair(logTime, checkInEvent?.logTime, effectiveConfig);
                      };

                      const getCellState = () => {
                        let state = dayObj.state;
                        if (dayLog) {
                          switch (dayLog.status as string) {
                            case 'PRESENT': state = 'p'; break;
                            case 'LATE': state = 'l'; break;
                            case 'ABSENT': state = 'a'; break;
                            case 'LEAVE': state = 'v'; break;
                            case 'HOLIDAY': state = 'h'; break;
                            case 'OVERTIME':
                            case 'OT': state = 'o'; break;
                            case 'HALF_DAY_MORNING': state = 'm'; break;
                            case 'HALF_DAY_AFTERNOON': state = 'c'; break;
                            case 'HALF_DAY': state = 'c'; break;
                            case 'FUTURE': state = 'f'; break;
                            default: state = dayObj.state;
                          }
                        }
                        if (checkOutEvent?.logTime) {
                          if (isOvertimeLogTime(checkOutEvent.logTime)) {
                            state = 'o';
                          } else if (state === 'o') {
                            if (dayLog?.status && (dayLog.status as string) !== 'OVERTIME') {
                              switch (dayLog.status as string) {
                                case 'HALF_DAY_AFTERNOON': state = 'c'; break;
                                case 'HALF_DAY_MORNING': state = 'm'; break;
                                case 'LATE': state = 'l'; break;
                                default: state = 'p';
                              }
                            } else {
                              const inMin = parseTimeToMinutes(checkInEvent?.logTime) ?? -1;
                              const isAfternoon = inMin >= effectiveRules.afternoonCheckInCutoffMin;
                              const shiftStartMin = parseTimeToMinutes(dayLog?.shiftStart) ?? effectiveRules.morningStartMin;
                              const isLate = isAfternoon
                                ? inMin > effectiveRules.afternoonStartMin + effectiveRules.lateGraceMinutes
                                : inMin > shiftStartMin + effectiveRules.lateGraceMinutes;
                              if (isLate) {
                                state = 'l';
                              } else if (isAfternoon) {
                                state = 'c';
                              } else {
                                state = 'p';
                              }
                            }
                          }
                        }
                        return state;
                      };
                      const cellState = getCellState();

                      // Việt hóa các trạng thái chấm công
                      const getStatusLabelVi = (state: string) => {
                        switch (state) {
                          case 'p': return 'Đi làm';
                          case 'l': return 'Đi muộn';
                          case 'a': return 'Vắng';
                          case 'v': return 'Nghỉ phép';
                          case 'h':
                            if (holidayInfo) {
                              return `Lễ (${formatWorkDayNumber(holidayInfo.workDayCredit)}c)`;
                            }
                            return isWeekendDay ? 'Cuối tuần' : 'Nghỉ lễ';
                          case 'o': return 'Tăng ca';
                          case 'm': return 'Ca sáng';
                          case 'c': return 'Ca chiều';
                          case 'f': return isToday ? 'Hôm nay' : '';
                          case 'WORKING': return 'Đang làm';
                          default: return state;
                        }
                      };

                      return (
                        <div
                          key={`day-${dayObj.day}`}
                          className={`calendar-cell ${cellState} ${isToday ? 'is-today' : ''} ${isSunday ? 'is-sunday' : isSaturday ? 'is-saturday' : ''}`}
                        >
                          <div className="calendar-cell-top">
                            <span className="calendar-date">{dayObj.day}</span>
                            {isToday && !checkOutEvent && checkInEvent ? (
                              <span className="calendar-status working-status" title="Đang trong ca làm việc">
                                Đang làm
                              </span>
                            ) : cellState !== 'f' ? (
                              <span className="calendar-status" title={getStatusLabelVi(cellState)}>
                                {getStatusLabelVi(cellState)}
                              </span>
                            ) : isToday ? (
                              <span className="calendar-status today-status">Hôm nay</span>
                            ) : null}
                          </div>

                          <div className="calendar-cell-times">
                            {checkInEvent && (
                              <div className="calendar-time-row in">
                                <span className="time-label">Vào:</span>
                                <span className="time-val">{checkInEvent.logTime}</span>
                              </div>
                            )}
                            {checkOutEvent ? (
                              <div className="calendar-time-row out">
                                <span className="time-label">Ra:</span>
                                <span className="time-val">{checkOutEvent.logTime}</span>
                              </div>
                            ) : isToday && checkInEvent ? (
                              <div className="calendar-time-row working" title="Đang trong ca làm việc">
                                <span className="working-pulse-dot" />
                                <span className="time-val">Đang làm</span>
                              </div>
                            ) : null}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>
          </div>

          {/* Cụm nút hành động cố định ở đáy Drawer (Sticky Bottom) */}
          <footer className="monthly-drawer-footer">
            <button
              type="button"
              className="btn-drawer-action primary"
              onClick={(e) => {
                e.stopPropagation();
                setHistoryEmployee({ id: emp.id, name: emp.name, dept: emp.dept });
              }}
            >
              <ExternalLink size={16} />
              <span>Xem log chi tiết</span>
            </button>
            <button
              type="button"
              className="btn-drawer-action outline"
              onClick={(e) => {
                e.stopPropagation();
                setHistoryEmployee({ id: emp.id, name: emp.name, dept: emp.dept });
                showToast(`Vui lòng chọn ngày cần chỉnh sửa trong lịch sử của ${emp.name}`);
              }}
            >
              <Edit3 size={16} />
              <span>Chỉnh sửa bảng công</span>
            </button>
          </footer>
        </aside>
      </div>
    );
  };

  return (
    <>
      <section className="toolbar">
        <div className="search-box">
          <div className="search-wrapper">
            <Search className="search-icon" size={18} />
            <input
              id="monthly-search-input"
              type="text"
              className="search-input"
              placeholder="Tìm theo tên, mã NV..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          {onOpenScheduleTab && (canAction('SCHEDULE_UPDATE') || canAction('SCHEDULE_VIEW')) && (
            <button
              type="button"
              className="action-btn-outline"
              onClick={onOpenScheduleTab}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
              title={`Giờ hành chính: ${scheduleConfig.morningStart} - ${scheduleConfig.afternoonEnd} · OT từ ${scheduleConfig.overtimeStart}`}
            >
              <CalendarCog size={16} />
              <span>Cập nhật lịch làm việc</span>
            </button>
          )}
          {canAction('ATTENDANCE_EXPORT') && (
            <button id="btn-export-excel" className="export-btn desktop-only-export-btn" onClick={handleExportExcel}>
              <Download size={18} />
              <span>Xuất Excel</span>
            </button>
          )}
        </div>
      </section>

      <main className="table-card">
        {loading ? (
          <div className="loading-overlay">Đang tải dữ liệu chấm công...</div>
        ) : filteredEmployees.length === 0 ? (
          <div className="loading-overlay">Không tìm thấy nhân viên phù hợp</div>
        ) : (
          <>
            {/* Desktop & Tablet Table with Horizontal Scroll */}
            <div className="table-scroll-container desktop-table-view">
              <table className="attendance-table">
                <thead>
                  <tr>
                    <th>Nhân viên</th>
                    <th>Số ngày làm</th>
                    <th>Đi muộn</th>
                    <th>Vắng KP</th>
                    <th>Tổng giờ</th>
                    <th className="mini-bar-col-header">
                      <div className="mini-bar-header-wrap">
                        <div className="mini-bar-title-row">
                          <span className="mini-bar-title">Biểu đồ cả tháng ({daysInMonth} ngày)</span>
                          <span className="mini-bar-badge-hint">Rê chuột xem chi tiết</span>
                        </div>
                        {/* Thước ngày căn chuẩn xác với từng cột ngày */}
                        <div className="mini-bar-ruler" aria-hidden="true">
                          {Array.from({ length: daysInMonth }, (_, i) => {
                            const day = i + 1;
                            const d = new Date(currentYear, currentMonth - 1, day);
                            const isSun = d.getDay() === 0;
                            const isSat = d.getDay() === 6;
                            const isKeyDay = day === 1 || day % 5 === 0 || day === daysInMonth;
                            return (
                              <div
                                key={day}
                                className={`ruler-day-slot ${isSun ? 'is-sunday' : isSat ? 'is-saturday' : ''}`}
                                title={`Ngày ${day}/${currentMonth} (${isSun ? 'Chủ Nhật' : isSat ? 'Thứ 7' : `Thứ ${d.getDay() + 1}`})`}
                              >
                                {isKeyDay ? (
                                  <span className="ruler-num">{day}</span>
                                ) : (
                                  <span className="ruler-dot" />
                                )}
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {filteredEmployees.map((emp) => {
                    const isSelected = expandedEmployeeId === emp.id;
                    return (
                      <tr
                        key={emp.id}
                        className={`table-row ${isSelected ? 'selected-row' : ''}`}
                        onClick={() => setExpandedEmployeeId(isSelected ? null : emp.id)}
                      >
                        <td>
                          <div className="employee-cell-wrap">
                            <div className="employee-cell">
                              <div className="avatar-badge">{getAvatarLetters(emp.name)}</div>
                              <div className="emp-info">
                                <span className="emp-name" title={emp.name}>{emp.name}</span>
                                <span className="emp-code">{emp.employeeCode}</span>
                              </div>
                            </div>
                            <button
                              type="button"
                              className="row-view-details-btn"
                              onClick={(e) => {
                                e.stopPropagation();
                                setExpandedEmployeeId(isSelected ? null : emp.id);
                              }}
                              title="Mở bảng chi tiết chấm công"
                            >
                              <span>Chi tiết</span>
                              <ChevronRight size={13} />
                            </button>
                          </div>
                        </td>
                        <td className="number-cell">{emp.workDays} ngày</td>
                        <td className={`number-cell ${emp.lateCount > 0 ? 'warning' : ''}`}>
                          {emp.lateCount} lần
                        </td>
                        <td className={`number-cell ${emp.absentDays > 0 ? 'danger' : ''}`}>
                          {emp.absentDays} ngày
                        </td>
                        <td className="number-cell">{emp.totalHours}h</td>
                        <td className="mini-bar-cell">
                          <div className="mini-bar">
                            {emp.dailyPattern.split('').slice(0, daysInMonth).map((char, index) => {
                              const dayNum = index + 1;
                              const d = new Date(currentYear, currentMonth - 1, dayNum);
                              const isSun = d.getDay() === 0;
                              const isSat = d.getDay() === 6;
                              const dayOfWeekVi = isSun ? 'Chủ Nhật' : isSat ? 'Thứ 7' : `Thứ ${d.getDay() + 1}`;
                              const holidayInfo = monthHolidays?.[dayNum] || monthHolidays?.[String(dayNum)];
                              const statusLabel = char === 'h' && holidayInfo
                                ? `Nghỉ lễ: ${holidayInfo.name}`
                                : (DAILY_STATUS_LABEL_MAP[char as keyof typeof DAILY_STATUS_LABEL_MAP] ?? 'Đủ công');
                              const updateReason = emp.updateNotes?.[dayNum] || emp.updateNotes?.[String(dayNum)];
                              const workHours = emp.dailyWorkDays?.[dayNum] ?? emp.dailyWorkDays?.[String(dayNum)];
                              const isDayToday = isCurrentYear && isCurrentMonth && dayNum === todayDate;
                              const dayTimes = getDayTimesDisplay(emp, dayNum, char, isDayToday);
                              const dateLabel = `${dayOfWeekVi}, ${dayNum.toString().padStart(2, '0')}/${currentMonth.toString().padStart(2, '0')}`;

                              return (
                                <div
                                  key={index}
                                  className={`mini-day ${char} ${isSun ? 'is-sunday' : isSat ? 'is-saturday' : ''}`}
                                  onMouseEnter={(e) =>
                                    showDayTooltip(e.currentTarget, {
                                      dateLabel,
                                      statusChar: char,
                                      statusLabel,
                                      dayTimes,
                                      workHours,
                                      updateReason,
                                    })
                                  }
                                  onMouseLeave={hideDayTooltip}
                                  onFocus={(e) =>
                                    showDayTooltip(e.currentTarget, {
                                      dateLabel,
                                      statusChar: char,
                                      statusLabel,
                                      dayTimes,
                                      workHours,
                                      updateReason,
                                    })
                                  }
                                  onBlur={hideDayTooltip}
                                  onClick={(e) => {
                                    e.stopPropagation();
                                    hideDayTooltip();
                                    setExpandedEmployeeId(emp.id);
                                  }}
                                  role="button"
                                  tabIndex={0}
                                >
                                  {/* Số ngày trực tiếp trên từng ô nhỏ */}
                                  <span className="mini-day-direct-label">{dayNum}</span>
                                </div>
                              );
                            })}
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile Card View (< 640px) */}
            <div className="mobile-card-view">
              {/* Cụm thanh thao tác nhanh trên di động: [Xuất Excel], [Xem tổng quan], [Xem chi tiết ngày] */}
              <div className="mobile-quick-actions-bar">
                <div className="mobile-quick-actions-grid" role="toolbar" aria-label="Thao tác nhanh trên di động">
                  {canAction('ATTENDANCE_EXPORT') && (
                    <button
                      type="button"
                      id="btn-mobile-export-excel"
                      className="mobile-action-btn mobile-export-btn"
                      onClick={handleExportExcel}
                      title="Xuất bảng công ra file Excel"
                    >
                      <Download size={16} />
                      <span>Xuất Excel</span>
                    </button>
                  )}

                  <button
                    type="button"
                    role="tab"
                    id="tab-mobile-overview"
                    aria-selected={mobileViewMode === 'overview'}
                    className={`mobile-action-btn ${mobileViewMode === 'overview' ? 'active' : ''}`}
                    onClick={() => setMobileViewMode('overview')}
                    title="Chế độ xem tổng quan gọn gàng"
                  >
                    <LayoutGrid size={16} />
                    <span>Xem tổng quan</span>
                  </button>

                  <button
                    type="button"
                    role="tab"
                    id="tab-mobile-daily"
                    aria-selected={mobileViewMode === 'daily'}
                    className={`mobile-action-btn ${mobileViewMode === 'daily' ? 'active' : ''}`}
                    onClick={() => setMobileViewMode('daily')}
                    title={`Xem chi tiết lịch công từ ngày 1 đến ${daysInMonth}`}
                  >
                    <CalendarDays size={16} />
                    <span>Xem chi tiết ngày</span>
                  </button>
                </div>
              </div>

              {filteredEmployees.map((emp) => {
                const isSelected = expandedEmployeeId === emp.id;
                const attendancePercent = emp.workDays > 0 ? Math.min(100, Math.round((emp.workDays / standardDays) * 100)) : 0;
                const isShowingDays = mobileViewMode === 'daily' || Boolean(individualExpandedDays[emp.id]);
                return (
                  <div
                    key={emp.id}
                    className={`employee-monthly-card ${isSelected ? 'selected' : ''}`}
                  >
                    <div
                      className="card-main-trigger"
                      onClick={() => setExpandedEmployeeId(isSelected ? null : emp.id)}
                      role="button"
                      tabIndex={0}
                      aria-expanded={isSelected}
                    >
                      {/* Dòng đầu: Avatar + Họ tên + Mã NV + Nút xem chi tiết */}
                      <div className="card-header-row">
                        <div className="employee-cell">
                          <div className="avatar-badge">{getAvatarLetters(emp.name)}</div>
                          <div className="emp-info">
                            <span className="emp-name" title={emp.name}>{emp.name}</span>
                            <span className="emp-code">
                              {emp.employeeCode} {emp.dept ? `• ${emp.dept}` : ''}
                            </span>
                          </div>
                        </div>
                        <div className="card-chevron">
                          <ChevronRight size={18} />
                        </div>
                      </div>

                      {/* Dòng giữa: 4 chỉ số tóm tắt (Ngày làm, Giờ làm, Muộn, Vắng) */}
                      <div className="card-stats-row">
                        <div className="card-stat-box">
                          <span className="card-stat-val">{emp.workDays}</span>
                          <span className="card-stat-lbl">Ngày làm</span>
                        </div>
                        <div className="card-stat-box">
                          <span className="card-stat-val">{emp.totalHours}h</span>
                          <span className="card-stat-lbl">Giờ làm</span>
                        </div>
                        <div className={`card-stat-box ${emp.lateCount > 0 ? 'warning' : ''}`}>
                          <span className="card-stat-val">{emp.lateCount}</span>
                          <span className="card-stat-lbl">Đi muộn</span>
                        </div>
                        <div className={`card-stat-box ${emp.absentDays > 0 ? 'danger' : ''}`}>
                          <span className="card-stat-val">{emp.absentDays}</span>
                          <span className="card-stat-lbl">Vắng KP</span>
                        </div>
                      </div>

                      {/* Dòng cuối: Thanh tiến độ (Progress bar) & Biểu đồ chấm công thu gọn */}
                      <div className="card-bottom-row">
                        <div className="card-progress-header">
                          <span className="card-progress-title">Tiến độ công ({emp.workDays}/26 ngày)</span>
                          <span className="card-progress-pct">{attendancePercent}%</span>
                        </div>
                        <div className="card-progress-bar">
                          <div
                            className="card-progress-fill"
                            style={{ width: `${attendancePercent}%` }}
                          />
                        </div>

                        {/* Nút bấm xem/thu gọn 31 ngày khi ở chế độ "Xem tổng quan" */}
                        {mobileViewMode === 'overview' && (
                          <button
                            type="button"
                            className="mobile-card-toggle-days-btn"
                            onClick={(e) => toggleIndividualDays(emp.id, e)}
                            aria-expanded={isShowingDays}
                          >
                            {isShowingDays ? (
                              <>
                                <ChevronUp size={15} />
                                <span>Thu gọn lịch 31 ngày</span>
                              </>
                            ) : (
                              <>
                                <CalendarRange size={15} />
                                <span>Xem chi tiết 31 ngày công</span>
                              </>
                            )}
                          </button>
                        )}

                        {/* Dãy ngày từ 1 đến 31 với cuộn ngang (horizontal scroll) mượt mà overflow-x: auto */}
                        {isShowingDays && (
                          <div className="mobile-daily-timeline-section" onClick={(e) => e.stopPropagation()}>
                            <div className="mobile-timeline-header">
                              <span className="mobile-timeline-title">
                                <CalendarRange size={13} />
                                Lịch công ngày 1 đến {daysInMonth}
                              </span>
                              <span className="mobile-timeline-hint">Cuộn ngang để xem ↔</span>
                            </div>

                            <div className="card-mini-bar-scroll mobile-timeline-scroll">
                              <div className="mini-bar mobile-timeline-grid">
                                {emp.dailyPattern.split('').slice(0, daysInMonth).map((char, index) => {
                                  const dayNum = index + 1;
                                  const d = new Date(currentYear, currentMonth - 1, dayNum);
                                  const isSun = d.getDay() === 0;
                                  const isSat = d.getDay() === 6;
                                  const dayOfWeekVi = isSun ? 'CN' : isSat ? 'T7' : `T${d.getDay() + 1}`;
                                  const statusLabel = DAILY_STATUS_LABEL_MAP[char as keyof typeof DAILY_STATUS_LABEL_MAP] ?? 'Đủ công';
                                  const updateReason = emp.updateNotes?.[dayNum] || emp.updateNotes?.[String(dayNum)];
                                  const workHours = emp.dailyWorkDays?.[dayNum] || emp.dailyWorkDays?.[String(dayNum)];
                                  const isDayToday = isCurrentYear && isCurrentMonth && dayNum === todayDate;
                                  const dayTimes = getDayTimesDisplay(emp, dayNum, char, isDayToday);
                                  const dateLabel = `${dayOfWeekVi}, ${dayNum.toString().padStart(2, '0')}/${currentMonth.toString().padStart(2, '0')}`;

                                  return (
                                    <div
                                      key={index}
                                      className={`mobile-day-slot mini-day ${char} ${isSun ? 'is-sunday' : isSat ? 'is-saturday' : ''} ${isDayToday ? 'is-today' : ''}`}
                                      onMouseEnter={(e) =>
                                        showDayTooltip(e.currentTarget, {
                                          dateLabel,
                                          statusChar: char,
                                          statusLabel,
                                          dayTimes,
                                          workHours,
                                          updateReason,
                                        })
                                      }
                                      onMouseLeave={hideDayTooltip}
                                      onFocus={(e) =>
                                        showDayTooltip(e.currentTarget, {
                                          dateLabel,
                                          statusChar: char,
                                          statusLabel,
                                          dayTimes,
                                          workHours,
                                          updateReason,
                                        })
                                      }
                                      onBlur={hideDayTooltip}
                                      onClick={(e) => {
                                        e.stopPropagation();
                                        hideDayTooltip();
                                        setExpandedEmployeeId(emp.id);
                                      }}
                                      role="button"
                                      tabIndex={0}
                                      title={`Ngày ${dayNum}/${currentMonth}: ${statusLabel}`}
                                    >
                                      <span className="mobile-slot-weekday">{dayOfWeekVi}</span>
                                      <span className="mobile-slot-num">{dayNum}</span>
                                      <span className="mobile-slot-status-dot" />
                                    </div>
                                  );
                                })}
                              </div>
                            </div>
                          </div>
                        )}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          </>
        )}
      </main>

      <footer className="legend-section">
        <span className="legend-title">Chú thích màu sắc:</span>
        <div className="legend-items">
          {[
            { key: 'p', label: 'Đủ công' },
            { key: 'l', label: 'Vào muộn' },
            { key: 'a', label: 'Vắng không phép' },
            { key: 'v', label: 'Nghỉ phép' },
            { key: 'h', label: 'Cuối tuần / Lễ' },
            { key: 'o', label: 'Tăng ca' },
          ].map(({ key, label }) => (
            <div key={key} className="legend-item">
              <div className={`legend-dot ${key}`} />
              <span>{label}</span>
            </div>
          ))}
        </div>
      </footer>

      {/* Side Drawer Chi tiết chấm công (Trượt từ phải sang) */}
      {selectedEmployee && renderDrawer(selectedEmployee)}

      {/* Floating Portal Tooltip: thoát khỏi overflow của bảng để không bị cắt mép */}
      {hoveredDayTooltip &&
        typeof document !== 'undefined' &&
        createPortal(
          <div
            ref={tooltipRef}
            role="tooltip"
            className={`mini-day-tooltip mini-day-tooltip--portal ${tooltipPos.placement === 'bottom' ? 'tip-bottom' : ''}`}
            style={{
              top: `${tooltipPos.top}px`,
              left: `${tooltipPos.left}px`,
              ['--tip-arrow-left' as string]: `${tooltipPos.arrowLeft}px`,
            }}
          >
            <div className="tooltip-header">
              <span className="tooltip-date">{hoveredDayTooltip.dateLabel}</span>
              <span className={`tooltip-status-tag ${hoveredDayTooltip.statusChar}`}>
                {hoveredDayTooltip.statusLabel}
              </span>
            </div>
            {hoveredDayTooltip.dayTimes && (
              <div className="tooltip-detail-row time-row">
                <span className="tooltip-label">Thời gian:</span>
                <strong className="tooltip-time-val">{hoveredDayTooltip.dayTimes}</strong>
              </div>
            )}
            {hoveredDayTooltip.workHours !== undefined && (
              <div className="tooltip-detail-row">
                <span>Giờ công:</span>
                <strong>{hoveredDayTooltip.workHours} công</strong>
              </div>
            )}
            {hoveredDayTooltip.updateReason && (
              <div className="tooltip-detail-row reason">
                <span>Ghi chú:</span>
                <em>{hoveredDayTooltip.updateReason}</em>
              </div>
            )}
            <div className="tooltip-footer-hint">Bấm để mở chi tiết tháng</div>
          </div>,
          document.body
        )}
    </>
  );
};
