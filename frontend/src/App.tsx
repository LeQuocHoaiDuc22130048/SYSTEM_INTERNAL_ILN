import { useState, useEffect, useCallback, useMemo, useRef } from 'react';
import type { EmployeeMonthlyStats, UserInfo } from './mockData';
import { canAccessTab } from './utils/tabPermissions';
import { PermissionUserContext } from './utils/permissionContext';
import { applyThemeMode, getStoredThemeMode, resolveTheme, type ResolvedTheme } from './utils/theme';
import './App.css';
import { normalizeMonthlyResponse } from './utils/employee';

import { LoginScreen } from './components/LoginScreen';
import { Header } from './components/Header';
import { MonthlyStatsGrid } from './components/MonthlyStatsGrid';
import { DailyStatsGrid } from './components/DailyStatsGrid';
import { MonthlyTab } from './components/MonthlyTab';
import { DailyTab } from './components/DailyTab';
import { ScheduleTab } from './components/ScheduleTab';
import { HistoryModal } from './components/HistoryModal';
import { EditModal } from './components/EditModal';
import { ManualModal } from './components/ManualModal';
import { DeviceTab } from './components/DeviceTab';
import { UpdateTab } from './components/UpdateTab';
import { BannerTab } from './components/BannerTab';
import { ServiceCatalogTab } from './components/ServiceCatalogTab';
import { AboutUsTab } from './components/AboutUsTab';
import { Sidebar } from './components/Sidebar';
import { OrdersTab } from './components/OrdersTab';
import { QuotationsTab } from './components/QuotationsTab';
import { CustomersTab } from './components/CustomersTab';
import { CustomerServiceHubTab } from './components/CustomerServiceHubTab';
import { WarehouseTab } from './components/WarehouseTab';
import { AccountsTab } from './components/AccountsTab';
import { DashboardTab } from './components/DashboardTab';
import type { TimeRangePreset } from './components/dashboardUtils';
import { TerminalTab } from './components/TerminalTab';
import { MediaCleanupTab } from './components/MediaCleanupTab';
import { NotificationManagementTab } from './components/NotificationManagementTab';
import { CustomerPortalApp } from './components/portal/CustomerPortalApp';
import { PublicInverterView } from './components/portal/PublicInverterView';
import { WebUpdateBanner } from './components/WebUpdateBanner';

import { getAuthHeaders, getJsonAuthHeaders, createTimeoutController } from './utils/auth';
import { getDailyStatusFromPattern } from './utils/employee';
import { exportAttendanceExcel } from './utils/excel';
import {
  DEFAULT_WORK_SCHEDULE_CONFIG,
  type WorkHoliday,
  type WorkScheduleConfig,
} from './types/workSchedule';
import { fetchWorkScheduleConfig, normalizeConfig } from './utils/workScheduleApi';


/** Trạng thái nguồn dữ liệu kết nối */
type DataSource = 'api' | 'error' | 'loading';

/** Tab đang hiển thị */
type ActiveTab = 'dashboard' | 'monthly' | 'daily' | 'schedule' | 'devices' | 'updates' | 'banners' | 'services' | 'about-us' | 'orders' | 'quotations' | 'customers' | 'customer-requests' | 'warehouse' | 'locations' | 'accounts' | 'notifications' | 'terminal' | 'media-cleanup';

const ALL_VALID_TABS: ActiveTab[] = [
  'dashboard', 'orders', 'quotations', 'customers', 'customer-requests',
  'warehouse', 'locations', 'monthly', 'daily', 'schedule',
  'devices', 'updates', 'banners', 'services', 'about-us',
  'accounts', 'notifications', 'terminal', 'media-cleanup',
];

/** Dữ liệu target để mở EditModal */
interface EditModalTarget {
  employee: any;
  date: string;
  dayLog: any;
}

function App() {
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(() => {
    return !!localStorage.getItem('accessToken');
  });
  const [currentUser, setCurrentUser] = useState<UserInfo | null>(() => {
    const userStr = localStorage.getItem('currentUser');
    try {
      return userStr ? JSON.parse(userStr) : null;
    } catch {
      return null;
    }
  });

  const parsePublicInverterSnFromHash = (): string | null => {
    const hash = window.location.hash || '';
    const m = hash.match(/^#\/?inverter\/([^?#]+)/i);
    if (m && m[1]) {
      try {
        return decodeURIComponent(m[1]).trim();
      } catch {
        return m[1].trim();
      }
    }
    return null;
  };

  const [publicInverterSn, setPublicInverterSn] = useState<string | null>(() =>
    parsePublicInverterSnFromHash()
  );

  const [isPortalMode, setIsPortalMode] = useState<boolean>(() => {
    return window.location.hash === '#portal' || window.location.hash === '#track';
  });

  useEffect(() => {
    const handleHash = () => {
      setPublicInverterSn(parsePublicInverterSnFromHash());
      setIsPortalMode(window.location.hash === '#portal' || window.location.hash === '#track');
    };
    window.addEventListener('hashchange', handleHash);
    return () => window.removeEventListener('hashchange', handleHash);
  }, []);

  useEffect(() => {
    if (!isAuthenticated) return;
    let disposed = false;
    let loadingUser = false;
    const refreshPermissions = async () => {
      if (document.visibilityState === 'hidden' || loadingUser) return;
      loadingUser = true;
      try {
        const response = await fetch('/api/v1/auth/me', { headers: getAuthHeaders() });
        const result = await response.json();
        if (!disposed && response.ok && result.data) {
          const prevUserStr = localStorage.getItem('currentUser');
          const newUserStr = JSON.stringify(result.data);
          if (prevUserStr !== newUserStr) {
            localStorage.setItem('currentUser', newUserStr);
            setCurrentUser(result.data);
          }
        }
      } catch {
        // Keep the last authenticated snapshot while offline; API checks remain authoritative.
      } finally { loadingUser = false; }
    };
    void refreshPermissions();
    const timer = window.setInterval(() => void refreshPermissions(), 60000);
    window.addEventListener('focus', refreshPermissions);
    window.addEventListener('permissions-updated', refreshPermissions);
    document.addEventListener('visibilitychange', refreshPermissions);
    return () => {
      disposed = true;
      clearInterval(timer);
      window.removeEventListener('focus', refreshPermissions);
      window.removeEventListener('permissions-updated', refreshPermissions);
      document.removeEventListener('visibilitychange', refreshPermissions);
    };
  }, [isAuthenticated]);

  const [currentYear, setCurrentYear] = useState<number>(() => new Date().getFullYear());
  const [currentMonth, setCurrentMonth] = useState<number>(() => new Date().getMonth() + 1);
  const [dashboardRangeType, setDashboardRangeType] = useState<TimeRangePreset>('7days');

  const [employees, setEmployees] = useState<EmployeeMonthlyStats[]>([]);
  const [scheduleConfig, setScheduleConfig] = useState<WorkScheduleConfig>(DEFAULT_WORK_SCHEDULE_CONFIG);
  const [monthHolidays, setMonthHolidays] = useState<Record<string | number, WorkHoliday>>({});
  const [loading, setLoading] = useState<boolean>(true);

  const [dataSource, setDataSource] = useState<DataSource>('loading');
  const [connectionError, setConnectionError] = useState<string | null>(null);
  const [retryCount, setRetryCount] = useState<number>(0);

  const [searchTerm, setSearchTerm] = useState<string>('');

  const [activeTab, setActiveTab] = useState<ActiveTab>(() => {
    const hash = window.location.hash.replace('#', '') as ActiveTab;
    if (ALL_VALID_TABS.includes(hash)) return hash;

    const saved = localStorage.getItem('activeTab') as ActiveTab;
    if (ALL_VALID_TABS.includes(saved)) return saved;

    return 'dashboard';
  });

  // Tự động chuyển về tab hợp lệ đầu tiên nếu quyền của user bị thu hồi hoặc đổi tài khoản
  useEffect(() => {
    if (!isAuthenticated || !currentUser || currentUser.role === 'CUSTOMER') return;
    if (!canAccessTab(currentUser, activeTab)) {
      const firstAllowed = ALL_VALID_TABS.find(tab => canAccessTab(currentUser, tab));
      if (firstAllowed && firstAllowed !== activeTab) {
        setActiveTab(firstAllowed);
      }
    }
  }, [isAuthenticated, currentUser, activeTab]);

  // Tự động lưu tab đang chọn vào localStorage & cập nhật hash URL khi chuyển tab
  useEffect(() => {
    localStorage.setItem('activeTab', activeTab);
    if (window.location.hash !== `#${activeTab}`) {
      window.location.hash = activeTab;
    }
  }, [activeTab]);

  // Lắng nghe sự kiện hashchange khi người dùng bấm nút Back/Forward trên trình duyệt
  useEffect(() => {
    const handleHashChange = () => {
      const hash = window.location.hash.replace('#', '') as ActiveTab;
      if (ALL_VALID_TABS.includes(hash)) {
        setActiveTab(hash);
      }
    };
    window.addEventListener('hashchange', handleHashChange);
    return () => window.removeEventListener('hashchange', handleHashChange);
  }, []);

  const [selectedDate, setSelectedDate] = useState<string>(() => {
    const today = new Date();
    const y = today.getFullYear();
    const m = String(today.getMonth() + 1).padStart(2, '0');
    const d = String(today.getDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
  });
  const [dailyReports, setDailyReports] = useState<any[]>([]);
  const [dailyLoading, setDailyLoading] = useState<boolean>(false);

  const [historyEmployee, setHistoryEmployee] = useState<{ id: string; name: string; dept: string } | null>(null);
  const [manualModalEmployee, setManualModalEmployee] = useState<EmployeeMonthlyStats | null>(null);
  const [editModalTarget, setEditModalTarget] = useState<EditModalTarget | null>(null);

  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const toastTimerRef = useRef<number | null>(null);
  const refreshTimerRef = useRef<number | null>(null);
  const [resolvedTheme, setResolvedTheme] = useState<ResolvedTheme>(() => resolveTheme(getStoredThemeMode()));
  const [isSidebarOpen, setIsSidebarOpen] = useState<boolean>(false);
  const [isSidebarCollapsed, setIsSidebarCollapsed] = useState<boolean>(() => {
    try {
      return localStorage.getItem('system_sidebar_collapsed') === 'true';
    } catch {
      return false;
    }
  });

  const handleToggleTheme = useCallback(() => {
    setResolvedTheme((prev) => {
      const next = prev === 'dark' ? 'light' : 'dark';
      return applyThemeMode(next);
    });
  }, []);

  const handleToggleCollapse = useCallback(() => {
    setIsSidebarCollapsed(prev => {
      const next = !prev;
      try {
        localStorage.setItem('system_sidebar_collapsed', String(next));
      } catch {
        // Ignore localStorage error if disabled
      }
      return next;
    });
  }, []);

  const showToast = useCallback((message: string) => {
    if (toastTimerRef.current !== null) {
      window.clearTimeout(toastTimerRef.current);
    }
    setToastMessage(message);
    toastTimerRef.current = window.setTimeout(() => {
      setToastMessage(null);
      toastTimerRef.current = null;
    }, 3000);
  }, []);

  useEffect(() => {
    return () => {
      if (toastTimerRef.current !== null) {
        window.clearTimeout(toastTimerRef.current);
      }
      if (refreshTimerRef.current !== null) {
        window.clearTimeout(refreshTimerRef.current);
      }
    };
  }, []);

  const [isRefreshing, setIsRefreshing] = useState<boolean>(false);
  const [refreshTrigger, setRefreshTrigger] = useState<number>(0);

  const handleGlobalRefresh = useCallback(() => {
    if (refreshTimerRef.current !== null) {
      window.clearTimeout(refreshTimerRef.current);
    }
    setIsRefreshing(true);
    setRefreshTrigger(prev => prev + 1);
    setRetryCount(prev => prev + 1);
    showToast('Đang làm mới dữ liệu...');
    refreshTimerRef.current = window.setTimeout(() => {
      setIsRefreshing(false);
      refreshTimerRef.current = null;
    }, 600);
  }, [showToast]);

  // Tự động đóng sidebar drawer khi chuyển sang màn hình lớn (> 1024px)
  useEffect(() => {
    const handleResize = () => {
      if (window.innerWidth > 1024) {
        setIsSidebarOpen(false);
      }
    };
    window.addEventListener('resize', handleResize);
    return () => window.removeEventListener('resize', handleResize);
  }, []);

  // Đóng sidebar khi nhấn phím Escape
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && isSidebarOpen) {
        setIsSidebarOpen(false);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [isSidebarOpen]);

  // Phím tắt Ctrl+B hoặc Cmd+B để thu gọn / mở rộng sidebar
  useEffect(() => {
    const handleShortcut = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'b') {
        e.preventDefault();
        if (window.innerWidth <= 1024) {
          setIsSidebarOpen(prev => !prev);
        } else {
          handleToggleCollapse();
        }
      }
    };
    window.addEventListener('keydown', handleShortcut);
    return () => window.removeEventListener('keydown', handleShortcut);
  }, [handleToggleCollapse]);

  // Khóa cuộn trang khi mở sidebar trên màn hình nhỏ
  useEffect(() => {
    if (isSidebarOpen) {
      document.body.style.overflow = 'hidden';
    } else {
      document.body.style.overflow = '';
    }
    return () => {
      document.body.style.overflow = '';
    };
  }, [isSidebarOpen]);

  // Lắng nghe sự kiện hết hạn phiên đăng nhập từ fetch interceptor
  useEffect(() => {
    const handleAuthExpired = () => {
      setIsAuthenticated(false);
      setCurrentUser(null);
      showToast('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    };
    window.addEventListener('auth:expired', handleAuthExpired);
    return () => window.removeEventListener('auth:expired', handleAuthExpired);
  }, [showToast]);

  const handleLogout = useCallback(async () => {
    const refreshToken = localStorage.getItem('refreshToken');
    try {
      if (refreshToken) {
        await fetch('/api/v1/auth/logout', {
          method: 'POST',
          headers: {
            ...getJsonAuthHeaders(),
          },
          body: JSON.stringify({ refreshToken }),
        });
      }
    } catch (e) {
      console.error('Lỗi khi gọi API logout:', e);
    }
    localStorage.removeItem('accessToken');
    localStorage.removeItem('refreshToken');
    localStorage.removeItem('currentUser');
    localStorage.removeItem('activeTab');
    if (window.location.hash && window.location.hash !== '#portal' && window.location.hash !== '#track') {
      window.location.hash = '';
    }
    setIsAuthenticated(false);
    setCurrentUser(null);
    setActiveTab('dashboard');
    showToast('Đăng xuất thành công.');
  }, [showToast]);

  const fetchMonthlyData = useCallback(async () => {
    if (!isAuthenticated || currentUser?.role === 'CUSTOMER') return;
    setLoading(true);
    setDataSource('loading');
    setConnectionError(null);
    const { signal, clear } = createTimeoutController();
    try {
      const response = await fetch(
        `/api/attendance/monthly?year=${currentYear}&month=${currentMonth}`,
        { signal, headers: getAuthHeaders() }
      );
      clear();
      if (!response.ok) {
        if (response.status === 401) {
          handleLogout();
          throw new Error('Phiên đăng nhập đã hết hạn.');
        }
        if (response.status === 403) {
          setDataSource('api');
          setConnectionError(null);
          setEmployees([]);
          return;
        }
        throw new Error(`Server trả về lỗi: ${response.status}`);
      }
      const apiData = await response.json();
      if (apiData?.data?.employees) {
        setEmployees(normalizeMonthlyResponse(apiData.data.employees));
        if (apiData.data.scheduleConfig) {
          setScheduleConfig(normalizeConfig(apiData.data.scheduleConfig));
        }
        setMonthHolidays(apiData.data.holidays ?? {});
        setDataSource('api');
        setConnectionError(null);
      } else {
        throw new Error('Dữ liệu không đúng cấu trúc');
      }
    } catch (err: any) {
      const errorMsg = err.name === 'AbortError'
        ? 'Timeout: Backend không phản hồi trong 8 giây'
        : err.message || 'Không thể kết nối đến server';
      console.warn('Lỗi kết nối API:', errorMsg);
      setConnectionError(errorMsg);
      setDataSource('error');
      setEmployees([]);
    } finally {
      setLoading(false);
    }
  }, [currentYear, currentMonth, isAuthenticated, handleLogout]);

  useEffect(() => {
    fetchMonthlyData();
  }, [fetchMonthlyData, retryCount]);

  useEffect(() => {
    if (!isAuthenticated || currentUser?.role === 'CUSTOMER') return;
    fetchWorkScheduleConfig()
      .then((cfg) => setScheduleConfig(cfg))
      .catch(() => {
        // Keep defaults or monthly-provided config if endpoint is unavailable
      });
  }, [isAuthenticated, currentUser?.role, retryCount]);

  const fetchDailyReport = useCallback(async (dateStr: string) => {
    if (!isAuthenticated || currentUser?.role === 'CUSTOMER') return;
    setDailyLoading(true);
    try {
      const response = await fetch(`/api/v1/attendance/report?date=${dateStr}`, {
        headers: getAuthHeaders(),
      });
      if (response.ok) {
        const result = await response.json();
        if (result?.data) {
          const normalized = result.data.map((report: any) => ({
            ...report,
            records: report.records.map((r: any) => ({
              ...r,
              type: r.type === 'IN' ? 'CHECK_IN' : r.type === 'OUT' ? 'CHECK_OUT' : r.type,
            })),
          }));
          setDailyReports(normalized);
        }
      }
    } catch (e) {
      console.error('Lỗi khi tải báo cáo chấm công ngày:', e);
    } finally {
      setDailyLoading(false);
    }
  }, [isAuthenticated]);

  useEffect(() => {
    if (activeTab === 'daily') {
      fetchDailyReport(selectedDate);
    }
  }, [activeTab, selectedDate, fetchDailyReport, retryCount]);

  const handleRetryConnection = () => {
    setRetryCount(prev => prev + 1);
    showToast('Đang thử kết nối lại đến server...');
  };

  const prevMonth = () => {
    if (currentMonth === 1) {
      setCurrentMonth(12);
      setCurrentYear(prev => prev - 1);
    } else {
      setCurrentMonth(prev => prev - 1);
    }
  };

  const nextMonth = () => {
    if (currentMonth === 12) {
      setCurrentMonth(1);
      setCurrentYear(prev => prev + 1);
    } else {
      setCurrentMonth(prev => prev + 1);
    }
  };

  const handleDateChange = (dateStr: string) => {
    setSelectedDate(dateStr);
    const parts = dateStr.split('-');
    if (parts.length === 3) {
      setCurrentYear(parseInt(parts[0], 10));
      setCurrentMonth(parseInt(parts[1], 10));
    }
  };

  const handleOpenEditModal = (dayLog: any, employee: any) => {
    setEditModalTarget({ employee, date: dayLog.date, dayLog });
  };

  const handleExportExcel = async () => {
    showToast('Đang kết xuất dữ liệu chấm công tháng...');
    try {
      await exportAttendanceExcel(filteredEmployees, currentMonth, currentYear, monthHolidays);
      showToast('Xuất Excel chấm công thành công!');
    } catch (err) {
      console.error(err);
      showToast('Có lỗi xảy ra khi xuất file Excel!');
    }
  };

  const selectedHoliday = useMemo(() => {
    const parts = selectedDate.split('-');
    if (parts.length !== 3) return null;
    const y = parseInt(parts[0], 10);
    const m = parseInt(parts[1], 10);
    const d = parseInt(parts[2], 10);
    if (y === currentYear && m === currentMonth) {
      return monthHolidays[d] || monthHolidays[String(d)] || null;
    }
    return null;
  }, [selectedDate, currentYear, currentMonth, monthHolidays]);

  const dailyReportMap = useMemo(() => {
    const map: Record<string, any> = {};
    dailyReports.forEach(report => {
      const empId = report.employeeId || (report.records?.length > 0 ? report.records[0].employeeId : null);
      if (empId) map[empId] = report;
    });
    return map;
  }, [dailyReports]);

  const activeEmployees = useMemo(() => {
    return employees.filter(emp => {
      const nameLower = emp.name.toLowerCase();
      const codeLower = emp.employeeCode.toLowerCase();
      const deptLower = emp.dept.toLowerCase();
      return !(
        nameLower.includes('admin') ||
        codeLower.includes('admin') ||
        deptLower.includes('admin') ||
        deptLower.includes('quản trị')
      );
    });
  }, [employees]);

  const filteredEmployees = useMemo(() => {
    const term = searchTerm.toLowerCase();
    return activeEmployees.filter(emp =>
      emp.name.toLowerCase().includes(term) ||
      emp.employeeCode.toLowerCase().includes(term)
    );
  }, [activeEmployees, searchTerm]);

  const dailyStats = useMemo(() => {
    const total = activeEmployees.length;
    let onTime = 0;
    let lateEarly = 0;
    let absent = 0;

    const todayStr = new Date().toLocaleDateString('sv-SE');
    const isToday = selectedDate === todayStr;
    const isPast = selectedDate < todayStr;
    const isFuture = selectedDate > todayStr;

    const isPastShiftEnd = (shiftEndStr: string) => {
      const now = new Date();
      const currentHours = now.getHours();
      const currentMinutes = now.getMinutes();
      const [endHours, endMinutes] = shiftEndStr.split(':').map(Number);
      return (currentHours > endHours) || (currentHours === endHours && currentMinutes > endMinutes);
    };

    activeEmployees.forEach(emp => {
      const report = dailyReportMap[emp.id];
      const statusChar = getDailyStatusFromPattern(emp, selectedDate);

      if (report) {
        const isFieldWorkApproved = report.fieldWork?.status === 'APPROVED';
        const isFieldWorkPending = report.fieldWork?.status === 'PENDING';
        if (isFieldWorkApproved || isFieldWorkPending) {
          onTime++;
        } else {
          const hasIn = !!report.checkIn;
          const hasOut = !!report.checkOut;

        if (!hasIn && !hasOut) {
          if (!isFuture && !selectedHoliday && statusChar !== 'f' && statusChar !== 'h') {
            if (statusChar === 'a' || statusChar === 'v' || statusChar === '') {
              absent++;
            } else {
              onTime++;
            }
          }
        } else if (!hasIn && hasOut) {
          lateEarly++;
        } else if (hasIn && !hasOut) {
          const shiftEnd = report.shiftEnd ?? scheduleConfig.afternoonEnd;
          if (isPast || (isToday && isPastShiftEnd(shiftEnd))) {
            lateEarly++;
          } else {
            onTime++;
          }
        } else if (hasIn && hasOut) {
          if (report.isLate || report.isEarlyLeave) {
            lateEarly++;
          } else {
            onTime++;
          }
        }
      }
      } else {
        if (!isFuture && !selectedHoliday && statusChar !== 'f' && statusChar !== 'h') {
          if (statusChar === 'a' || statusChar === 'v' || statusChar === '') {
            absent++;
          } else {
            onTime++;
          }
        }
      }
    });

    return { total, onTime, lateEarly, absent };
  }, [activeEmployees, dailyReportMap, selectedDate, selectedHoliday, scheduleConfig.afternoonEnd]);

  const monthlyStats = useMemo(() => {
    const count = activeEmployees.length;
    const totalPresent = activeEmployees.reduce((sum, emp) => sum + emp.workDays, 0);
    return {
      averagePresent: count > 0 ? Math.round((totalPresent / count) * 10) / 10 : 0,
      totalLateCount: activeEmployees.reduce((sum, emp) => sum + emp.lateCount, 0),
      totalAbsentDays: activeEmployees.reduce((sum, emp) => sum + emp.absentDays, 0),
    };
  }, [activeEmployees]);

  if (publicInverterSn) {
    return (
      <PublicInverterView
        initialSerial={publicInverterSn}
        onNavigatePortal={() => {
          setPublicInverterSn(null);
          setIsPortalMode(true);
          window.location.hash = '#portal';
        }}
        onNavigateLogin={
          !isAuthenticated
            ? () => {
                setPublicInverterSn(null);
                setIsPortalMode(false);
                window.location.hash = '';
              }
            : undefined
        }
      />
    );
  }

  if (currentUser?.role === 'CUSTOMER' || (!isAuthenticated && isPortalMode)) {
    return (
      <CustomerPortalApp
        currentUser={currentUser}
        onLogout={handleLogout}
        onNavigateLogin={() => {
          setIsPortalMode(false);
          window.location.hash = '';
        }}
      />
    );
  }

  if (!isAuthenticated) {
    return (
      <LoginScreen
        onLoginSuccess={(userInfo) => {
          setIsAuthenticated(true);
          setCurrentUser(userInfo);
          if (userInfo?.role === 'CUSTOMER') {
            setIsPortalMode(true);
          } else {
            const firstAllowed = ALL_VALID_TABS.find(tab => canAccessTab(userInfo, tab)) ?? 'dashboard';
            if (!canAccessTab(userInfo, activeTab)) {
              setActiveTab(firstAllowed);
            }
          }
        }}
        showToast={showToast}
        onNavigatePortal={() => {
          setIsPortalMode(true);
          window.location.hash = '#track';
        }}
      />
    );
  }

  if (loading && dataSource === 'loading') {
    return (
      <div className="loading-screen" role="status" aria-live="polite" aria-label="Đang kết nối hệ thống">
        <div className="loading-shell">
          <div className="crm-skeleton-grid">
            <div className="crm-skeleton-card">
              <div className="crm-skeleton crm-skeleton-line" />
              <div className="crm-skeleton crm-skeleton-value" />
            </div>
            <div className="crm-skeleton-card">
              <div className="crm-skeleton crm-skeleton-line" />
              <div className="crm-skeleton crm-skeleton-value" />
            </div>
            <div className="crm-skeleton-card">
              <div className="crm-skeleton crm-skeleton-line" />
              <div className="crm-skeleton crm-skeleton-value" />
            </div>
            <div className="crm-skeleton-card">
              <div className="crm-skeleton crm-skeleton-line" />
              <div className="crm-skeleton crm-skeleton-value" />
            </div>
          </div>
          <div className="crm-skeleton-panel">
            <div className="crm-skeleton crm-skeleton-line" />
            <div className="crm-skeleton crm-skeleton-chart" />
          </div>
          <span className="loading-screen-label">Đang kết nối hệ thống...</span>
        </div>
      </div>
    );
  }

  return (
    <PermissionUserContext.Provider value={currentUser}>
    <div className="app-layout">
      {toastMessage && (
        <div key={toastMessage} className="toast-msg" role="status" aria-live="polite">
          {toastMessage}
        </div>
      )}

      {/* Lớp phủ làm tối màn hình bên phải khi mở Sidebar trên màn hình nhỏ */}
      <div
        className={`sidebar-overlay ${isSidebarOpen ? 'active' : ''}`}
        onClick={() => setIsSidebarOpen(false)}
        aria-hidden="true"
      />

      <Sidebar
        activeTab={activeTab}
        setActiveTab={setActiveTab}
        currentUser={currentUser}
        handleLogout={handleLogout}
        isOpen={isSidebarOpen}
        onClose={() => setIsSidebarOpen(false)}
        isCollapsed={isSidebarCollapsed}
        onToggleCollapse={handleToggleCollapse}
        dataSource={dataSource}
      />

      <div className={`main-container ${isSidebarCollapsed ? 'sidebar-collapsed' : ''}`}>
        <Header
          activeTab={activeTab}
          currentMonth={currentMonth}
          currentYear={currentYear}
          prevMonth={prevMonth}
          nextMonth={nextMonth}
          selectedDate={selectedDate}
          handleDateChange={handleDateChange}
          dataSource={dataSource}
          connectionError={connectionError}
          handleRetryConnection={handleRetryConnection}
          onToggleSidebar={() => setIsSidebarOpen(prev => !prev)}
          isSidebarOpen={isSidebarOpen}
          onRefreshData={handleGlobalRefresh}
          isRefreshing={isRefreshing}
          currentUser={currentUser}
          showToast={showToast}
          onNavigateToTab={(tab) => setActiveTab(tab as ActiveTab)}
          theme={resolvedTheme}
          onToggleTheme={handleToggleTheme}
          dashboardRangeType={dashboardRangeType}
          onDashboardRangeChange={setDashboardRangeType}
        />

        <div className="main-content-inner">
          <div key={activeTab} className="crm-tab-panel">
          {!canAccessTab(currentUser, activeTab) ? (
            <div role="alert">Bạn chưa được cấp quyền sử dụng chức năng này. Chọn một mục được cấp quyền trong menu.</div>
          ) : activeTab === 'dashboard' ? (
            <DashboardTab
              setActiveTab={setActiveTab}
              showToast={showToast}
              currentUser={currentUser}
              onViewPersonalAttendance={setHistoryEmployee}
              currentMonth={currentMonth}
              currentYear={currentYear}
              refreshTrigger={refreshTrigger}
              rangeType={dashboardRangeType}
            />
          ) : activeTab === 'monthly' ? (
            <>
              <MonthlyStatsGrid
                totalStandardDays={scheduleConfig.standardWorkDays || 26}
                averagePresent={monthlyStats.averagePresent}
                totalLateCount={monthlyStats.totalLateCount}
                totalAbsentDays={monthlyStats.totalAbsentDays}
              />
              <MonthlyTab
                key={`${currentMonth}-${currentYear}`}
                filteredEmployees={filteredEmployees}
                searchTerm={searchTerm}
                setSearchTerm={setSearchTerm}
                currentMonth={currentMonth}
                currentYear={currentYear}
                loading={loading}
                handleExportExcel={handleExportExcel}
                setHistoryEmployee={setHistoryEmployee}
                showToast={showToast}
                scheduleConfig={scheduleConfig}
                monthHolidays={monthHolidays}
                onOpenScheduleTab={() => setActiveTab('schedule')}
              />
            </>
          ) : activeTab === 'daily' ? (
            <>
              <DailyStatsGrid
                total={dailyStats.total}
                onTime={dailyStats.onTime}
                lateEarly={dailyStats.lateEarly}
                absent={dailyStats.absent}
              />
              <DailyTab
                filteredDailyEmployees={filteredEmployees}
                dailyReportMap={dailyReportMap}
                searchTerm={searchTerm}
                setSearchTerm={setSearchTerm}
                selectedDate={selectedDate}
                dailyLoading={dailyLoading}
                setManualEmployee={setManualModalEmployee}
                setShowManualModal={(show) => { if (!show) setManualModalEmployee(null); }}
                scheduleConfig={scheduleConfig}
                selectedHoliday={selectedHoliday}
                onOpenScheduleTab={() => setActiveTab('schedule')}
              />
            </>
          ) : activeTab === 'schedule' ? (
            <ScheduleTab
              scheduleConfig={scheduleConfig}
              onConfigUpdated={setScheduleConfig}
              onScheduleDataChanged={() => {
                fetchMonthlyData();
                fetchDailyReport(selectedDate);
              }}
              employees={activeEmployees}
              currentMonth={currentMonth}
              currentYear={currentYear}
              showToast={showToast}
            />
          ) : activeTab === 'devices' ? (
            <DeviceTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'updates' ? (
            <UpdateTab
              showToast={showToast}
              refreshTrigger={refreshTrigger}
            />
          ) : activeTab === 'banners' ? (
            <BannerTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'services' ? (
            <ServiceCatalogTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'about-us' ? (
            <AboutUsTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'orders' ? (
            <OrdersTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'quotations' ? (
            <QuotationsTab
              showToast={showToast}
              currentUser={currentUser}
              refreshTrigger={refreshTrigger}
            />
          ) : activeTab === 'customers' ? (
            <CustomersTab
              showToast={showToast}
              currentUser={currentUser}
              onOpenCustomerHub={() => setActiveTab('customer-requests')}
            />
          ) : activeTab === 'customer-requests' ? (
            <CustomerServiceHubTab
              showToast={showToast}
              currentUser={currentUser}
              refreshTrigger={refreshTrigger}
              onNavigateToTab={(tab) => setActiveTab(tab as ActiveTab)}
            />
          ) : activeTab === 'accounts' ? (
            <AccountsTab
              showToast={showToast}
              currentUser={currentUser}
            />
          ) : activeTab === 'notifications' ? (
            <NotificationManagementTab
              showToast={showToast}
              refreshTrigger={refreshTrigger}
            />
          ) : activeTab === 'terminal' ? (
            <TerminalTab
              currentUser={currentUser}
              showToast={showToast}
            />
          ) : activeTab === 'media-cleanup' ? (
            <MediaCleanupTab
              showToast={showToast}
              refreshTrigger={refreshTrigger}
            />
          ) : activeTab === 'locations' ? (
            <WarehouseTab
              initialMode="LOCATIONS"
              currentUser={currentUser}
              showToast={showToast}
            />
          ) : (
            <WarehouseTab
              initialMode="ALL"
              currentUser={currentUser}
              showToast={showToast}
            />
          )}
          </div>
        </div>
      </div>

      {historyEmployee && (
        <HistoryModal
          employee={historyEmployee}
          currentMonth={currentMonth}
          currentYear={currentYear}
          onClose={() => setHistoryEmployee(null)}
          onOpenEditModal={handleOpenEditModal}
          showToast={showToast}
          scheduleConfig={scheduleConfig}
        />
      )}

      {manualModalEmployee && (
        <ManualModal
          employee={manualModalEmployee}
          selectedDate={selectedDate}
          onClose={() => setManualModalEmployee(null)}
          showToast={showToast}
          defaultTime={scheduleConfig.morningStart}
          onSaveSuccess={() => {
            fetchDailyReport(selectedDate);
            fetchMonthlyData();
          }}
        />
      )}

      {editModalTarget && (
        <EditModal
          employee={editModalTarget.employee}
          date={editModalTarget.date}
          dayLog={editModalTarget.dayLog}
          onClose={() => setEditModalTarget(null)}
          showToast={showToast}
          defaultShiftStart={scheduleConfig.morningStart}
          defaultShiftEnd={scheduleConfig.afternoonEnd}
          onSaveSuccess={() => {
            if (historyEmployee) {
              const emp = { ...historyEmployee };
              setHistoryEmployee(null);
              setTimeout(() => setHistoryEmployee(emp), 50);
            }
            fetchMonthlyData();
          }}
        />
      )}
      <WebUpdateBanner />
    </div>
    </PermissionUserContext.Provider>
  );
}

export default App;
