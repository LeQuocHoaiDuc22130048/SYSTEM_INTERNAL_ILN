import { usePermissionCheck } from '../utils/permissionContext';
import React from 'react';
import { Search, Plus, CalendarCog, CalendarDays } from '@/components/icons';
import type { EmployeeMonthlyStats } from '../mockData';
import type { WorkHoliday, WorkScheduleConfig } from '../types/workSchedule';
import {
  DEFAULT_WORK_SCHEDULE_CONFIG,
  formatWorkDayNumber,
  isOvertimeTimePair,
  normalizeHHmm,
} from '../types/workSchedule';
import { getAvatarLetters, getDailyStatusFromPattern } from '../utils/employee';

interface DailyTabProps {
  filteredDailyEmployees: EmployeeMonthlyStats[];
  dailyReportMap: Record<string, any>;
  searchTerm: string;
  setSearchTerm: (term: string) => void;
  selectedDate: string;
  dailyLoading: boolean;
  setManualEmployee: (emp: EmployeeMonthlyStats | null) => void;
  setShowManualModal: (show: boolean) => void;
  scheduleConfig?: WorkScheduleConfig;
  selectedHoliday?: WorkHoliday | null;
  onOpenScheduleTab?: () => void;
}

function formatTime(isoString: string | null): string {
  if (!isoString) return '-';
  try {
    return new Date(isoString).toLocaleTimeString('vi-VN', {
      hour: '2-digit',
      minute: '2-digit',
      hour12: false,
    });
  } catch {
    return '-';
  }
}

export const DailyTab: React.FC<DailyTabProps> = ({
  filteredDailyEmployees,
  dailyReportMap,
  searchTerm,
  setSearchTerm,
  selectedDate,
  dailyLoading,
  setManualEmployee,
  setShowManualModal,
  scheduleConfig = DEFAULT_WORK_SCHEDULE_CONFIG,
  selectedHoliday = null,
  onOpenScheduleTab,
}) => {
  const canAction = usePermissionCheck();
  const getTodayStr = () => {
    const d = new Date();
    const y = d.getFullYear();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${y}-${m}-${day}`;
  };

  const isPastDate = (dateStr: string, todayStr: string) => {
    return dateStr < todayStr;
  };

  const isFutureDate = (dateStr: string, todayStr: string) => {
    return dateStr > todayStr;
  };

  const isPastShiftEnd = (shiftEndStr: string) => {
    const now = new Date();
    const currentHours = now.getHours();
    const currentMinutes = now.getMinutes();
    const [endHours, endMinutes] = shiftEndStr.split(':').map(Number);
    return (currentHours > endHours) || (currentHours === endHours && currentMinutes > endMinutes);
  };

  const isOvertimeCheckout = (
    checkOutIso: string | null,
    checkInIso?: string | null,
    customOtMinCheckout?: string | null
  ): boolean => {
    if (!checkOutIso || !checkInIso) return false;
    const checkInTime = formatTime(checkInIso);
    const checkOutTime = formatTime(checkOutIso);
    if (!checkInTime || checkInTime === '-' || !checkOutTime || checkOutTime === '-') return false;
    return isOvertimeTimePair(checkOutTime, checkInTime, scheduleConfig, customOtMinCheckout);
  };

  const getStatusPill = (report: any, statusChar: string) => {
    const todayStr = getTodayStr();
    const isToday = selectedDate === todayStr;
    const isPast = isPastDate(selectedDate, todayStr);
    const isFuture = isFutureDate(selectedDate, todayStr);

    if (isFuture || statusChar === 'f') {
      return <span className="pill-badge holiday">Chưa diễn ra</span>;
    }

    const isFieldWorkApproved = report?.fieldWork?.status === 'APPROVED';
    if (isFieldWorkApproved) {
      return (
        <span
          className="pill-badge field-work"
          style={{ backgroundColor: '#fef3c7', color: '#92400e', borderColor: '#f59e0b' }}
        >
          Đi công trình
        </span>
      );
    }

    if (report?.fieldWork && report.fieldWork.status === 'PENDING') {
      return (
        <span
          className="pill-badge present"
          title={`Chờ duyệt: ${report.fieldWork.note || 'Đi công trình'}`}
        >
          Đang làm
        </span>
      );
    }

    if (report) {
      const hasIn = !!report.checkIn;
      const hasOut = !!report.checkOut;

      if (!hasIn && hasOut) {
        return <span className="pill-badge late">Thiếu check-in</span>;
      }
      if (hasIn && !hasOut) {
        const shiftEnd = report.shiftEnd ?? scheduleConfig.afternoonEnd;
        if (isPast || (isToday && isPastShiftEnd(shiftEnd))) {
          return <span className="pill-badge late">Thiếu check-out</span>;
        }
        return <span className="pill-badge present">Đang làm</span>;
      }
      if (hasIn && hasOut) {
        if (report.isLate && report.isEarlyLeave) {
          return <span className="pill-badge late">Đi muộn & Về sớm</span>;
        }
        if (report.isLate) {
          return <span className="pill-badge late">Đi muộn</span>;
        }
        if (report.isEarlyLeave) {
          return <span className="pill-badge late">Về sớm</span>;
        }
        const isOT = isOvertimeCheckout(report.checkOut, report.checkIn, report.overtimeMinCheckout);
        if (isOT) {
          return <span className="pill-badge ot">Tăng ca</span>;
        }
        if (!report.checkOut && statusChar === 'o') {
          return <span className="pill-badge ot">Tăng ca</span>;
        }
        if (statusChar === 'm') {
          return <span className="pill-badge present" style={{ backgroundColor: '#e0f2fe', color: '#0369a1', borderColor: '#0284c7' }}>Nửa công (Sáng)</span>;
        }
        if (statusChar === 'c') {
          return <span className="pill-badge present" style={{ backgroundColor: '#e0f2fe', color: '#0369a1', borderColor: '#0284c7' }}>Nửa công (Chiều)</span>;
        }
        if (statusChar === 'h') {
          return <span className="pill-badge holiday">Nghỉ lễ/CN</span>;
        }
        return <span className="pill-badge present">Đủ công</span>;
      }
    }

    if (isFuture || statusChar === 'f') {
      return <span className="pill-badge holiday">Chưa diễn ra</span>;
    }
    if (statusChar === 'w') {
      return <span className="pill-badge present">Đang làm</span>;
    }
    if (statusChar === 'p') {
      if (isToday) {
        return <span className="pill-badge present">Đang làm</span>;
      }
      return <span className="pill-badge present">Đủ công</span>;
    }
    if (statusChar === 'o') {
      return <span className="pill-badge ot">Tăng ca</span>;
    }
    if (statusChar === 'v') {
      return <span className="pill-badge leave">Nghỉ phép</span>;
    }
    if (statusChar === 'h' || selectedHoliday) {
      return (
        <span className="pill-badge holiday">
          {selectedHoliday
            ? `Nghỉ lễ (${formatWorkDayNumber(selectedHoliday.workDayCredit)}c)`
            : 'Cuối tuần / Lễ'}
        </span>
      );
    }
    if (statusChar === 'a') {
      if (isToday) {
        return <span className="pill-badge absent">Chưa check-in</span>;
      }
      return <span className="pill-badge absent">Vắng không phép</span>;
    }

    if (isToday) {
      return <span className="pill-badge absent">Chưa check-in</span>;
    }
    return <span className="pill-badge absent">Vắng không phép</span>;
  };

  return (
    <>
      <section className="toolbar">
        <div className="search-box">
          <div className="search-wrapper">
            <Search className="search-icon" size={18} />
            <input
              id="daily-search-input"
              type="text"
              className="search-input"
              placeholder="Tìm theo tên, mã NV..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>
        </div>
        {onOpenScheduleTab && (canAction('SCHEDULE_UPDATE') || canAction('SCHEDULE_VIEW')) && (
          <button
            type="button"
            className="action-btn-outline"
            onClick={onOpenScheduleTab}
            style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
          >
            <CalendarCog size={16} />
            <span>Cập nhật lịch làm việc</span>
          </button>
        )}
      </section>

      {selectedHoliday && (
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: 10,
            padding: '12px 16px',
            marginBottom: 14,
            borderRadius: 10,
            background: 'var(--color-leave-light)',
            border: '1px solid var(--color-border)',
            color: 'var(--color-text-dark)',
            fontSize: 13.5,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <CalendarDays size={17} color="var(--color-leave)" />
            <span>
              <strong>Ngày nghỉ lễ: {selectedHoliday.name}</strong> — Nghỉ lễ tính{' '}
              <strong>{formatWorkDayNumber(selectedHoliday.workDayCredit)} công</strong> · Đi làm lễ tính{' '}
              <strong>{formatWorkDayNumber(selectedHoliday.workedWorkDayCredit)} công</strong>
            </span>
          </div>
          {onOpenScheduleTab && canAction('SCHEDULE_UPDATE') && (
            <button
              type="button"
              className="action-btn-outline action-btn-sm"
              onClick={onOpenScheduleTab}
            >
              Chỉnh ngày công lễ
            </button>
          )}
        </div>
      )}

      <main className="table-card daily-table-card">
        {dailyLoading ? (
          <div className="loading-overlay">Đang tải dữ liệu chấm công ngày...</div>
        ) : filteredDailyEmployees.length === 0 ? (
          <div className="loading-overlay">Không tìm thấy nhân viên phù hợp</div>
        ) : (
          <>
            {/* Desktop Table with Horizontal Scroll & Sticky First Column */}
            <div className="table-scroll-container daily-desktop-view">
              <table className="attendance-table daily-table">
                <thead>
                  <tr>
                    <th>Nhân viên</th>
                    <th>Ca làm việc</th>
                    <th>Giờ vào (In)</th>
                    <th>Giờ ra (Out)</th>
                    <th>Thời gian làm</th>
                    <th>Trạng thái</th>
                    <th>Hành động</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredDailyEmployees.map((emp) => {
                    const report = dailyReportMap[emp.id];
                    const statusChar = getDailyStatusFromPattern(emp, selectedDate);

                    const isOT = isOvertimeCheckout(report?.checkOut, report?.checkIn, report?.overtimeMinCheckout);
                    const checkInText = report?.checkIn ? `In: ${formatTime(report.checkIn)}` : '-';
                    const checkInClass = report?.checkIn ? (report.isLate ? 'warning' : 'success') : '';
                    const checkOutText = report?.checkOut ? `Out: ${formatTime(report.checkOut)}` : '-';
                    const checkOutClass = report?.checkOut ? (report.isEarlyLeave ? 'warning' : isOT ? 'ot' : 'success') : '';
                    const workingHours = report?.totalMinutes
                      ? `${(report.totalMinutes / 60).toFixed(1)}h`
                      : '-';

                    const repStart = report?.shiftStart ? normalizeHHmm(report.shiftStart) : scheduleConfig.morningStart;
                    const repEnd = report?.shiftEnd ? normalizeHHmm(report.shiftEnd) : scheduleConfig.afternoonEnd;
                    const isStandardShift = repStart === scheduleConfig.morningStart && repEnd === scheduleConfig.afternoonEnd;
                    const shiftShortName = isStandardShift
                      ? `Hành chính (${repStart} - ${repEnd})`
                      : `Ca riêng (${repStart} - ${repEnd})`;
                    const shiftDetailTooltip = isStandardShift
                      ? scheduleConfig.shiftSummary
                      : `Ca làm việc riêng: ${repStart} - ${repEnd}`;

                    return (
                      <tr key={emp.id} className="table-row">
                        <td>
                          <div className="employee-cell">
                            <div className="avatar-badge">{getAvatarLetters(emp.name)}</div>
                            <div className="emp-info">
                              <span className="emp-name" title={emp.name}>{emp.name}</span>
                              <span className="emp-code">{emp.employeeCode}</span>
                            </div>
                          </div>
                        </td>
                        <td>
                          <span className="shift-badge" title={shiftDetailTooltip}>
                            {shiftShortName}
                          </span>
                        </td>
                        <td className={`number-cell ${checkInClass}`}>{checkInText}</td>
                        <td className={`number-cell ${checkOutClass}`}>{checkOutText}</td>
                        <td className="number-cell">{workingHours}</td>
                        <td>{getStatusPill(report, statusChar)}</td>
                        <td>
                          {canAction('ATTENDANCE_RECORD_CREATE') && (<button
                            className="action-btn-outline action-btn-sm"
                            onClick={(e) => {
                              e.stopPropagation();
                              setManualEmployee(emp);
                              setShowManualModal(true);
                            }}
                          >
                            <Plus size={12} />
                            Ghi công tay
                          </button>) }
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile Card List View (< 768px) */}
            <div className="daily-mobile-card-view">
              {filteredDailyEmployees.map((emp) => {
                const report = dailyReportMap[emp.id];
                const statusChar = getDailyStatusFromPattern(emp, selectedDate);

                const isOT = isOvertimeCheckout(report?.checkOut, report?.checkIn, report?.overtimeMinCheckout);
                const checkInTime = report?.checkIn ? formatTime(report.checkIn) : null;
                const checkOutTime = report?.checkOut ? formatTime(report.checkOut) : null;

                const checkInClass = report?.checkIn ? (report.isLate ? 'warning' : 'success') : '';
                const checkOutClass = report?.checkOut ? (report.isEarlyLeave ? 'warning' : isOT ? 'ot' : 'success') : '';

                const repStart = report?.shiftStart ? normalizeHHmm(report.shiftStart) : scheduleConfig.morningStart;
                const repEnd = report?.shiftEnd ? normalizeHHmm(report.shiftEnd) : scheduleConfig.afternoonEnd;
                const isStandardShift = repStart === scheduleConfig.morningStart && repEnd === scheduleConfig.afternoonEnd;
                const shiftShortName = isStandardShift
                  ? `Hành chính (${repStart} - ${repEnd})`
                  : `Ca riêng (${repStart} - ${repEnd})`;
                const shiftDetailTooltip = isStandardShift
                  ? scheduleConfig.shiftSummary
                  : `Ca làm việc riêng: ${repStart} - ${repEnd}`;

                return (
                  <div key={emp.id} className="daily-employee-card">
                    {/* Header thẻ: Avatar + Tên + Mã NV + Badge Trạng thái */}
                    <div className="daily-card-header">
                      <div className="employee-cell">
                        <div className="avatar-badge">{getAvatarLetters(emp.name)}</div>
                        <div className="emp-info">
                          <span className="emp-name" title={emp.name}>{emp.name}</span>
                          <span className="emp-code">
                            {emp.employeeCode} {emp.dept ? `• ${emp.dept}` : ''}
                          </span>
                        </div>
                      </div>
                      <div className="daily-card-status">
                        {getStatusPill(report, statusChar)}
                      </div>
                    </div>

                    {/* Body thẻ: Giờ vào — Giờ ra — Thời gian làm & Ca làm việc */}
                    <div className="daily-card-body">
                      <div className="daily-times-grid">
                        <div className="daily-time-box">
                          <span className="daily-time-lbl">Giờ vào</span>
                          <span className={`daily-time-val ${checkInClass}`}>
                            {checkInTime || '--:--'}
                          </span>
                        </div>
                        <div className="daily-time-box">
                          <span className="daily-time-lbl">Giờ ra</span>
                          <span className={`daily-time-val ${checkOutClass}`}>
                            {checkOutTime || '--:--'}
                          </span>
                        </div>
                        <div className="daily-time-box">
                          <span className="daily-time-lbl">Thời gian làm</span>
                          <span className="daily-time-val duration">
                            {report?.totalMinutes ? `${(report.totalMinutes / 60).toFixed(1)}h` : '--'}
                          </span>
                        </div>
                      </div>

                      <div className="daily-shift-row">
                        <span className="daily-shift-lbl">Ca làm việc:</span>
                        <span className="shift-badge" title={shiftDetailTooltip}>
                          {shiftShortName}
                        </span>
                      </div>
                    </div>

                    {/* Footer thẻ: Nút bấm [Ghi công tay] trải dài toàn bộ bề ngang dưới cùng */}
                    <div className="daily-card-footer">
                      {canAction('ATTENDANCE_RECORD_CREATE') && (<button
                        type="button"
                        className="daily-card-manual-btn"
                        onClick={(e) => {
                          e.stopPropagation();
                          setManualEmployee(emp);
                          setShowManualModal(true);
                        }}
                      >
                        <Plus size={16} />
                        Ghi công tay
                      </button>) }
                    </div>
                  </div>
                );
              })}
            </div>
          </>
        )}
      </main>
    </>
  );
};
