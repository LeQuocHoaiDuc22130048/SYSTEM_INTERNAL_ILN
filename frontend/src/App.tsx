import { useState, useEffect, useCallback, useMemo, useRef, lazy, Suspense } from 'react';
import type { EmployeeMonthlyStats, UserInfo } from './mockData';
import { canAccessTab } from './utils/tabPermissions';
import { hasPermission } from './utils/permissions';
import { PermissionUserContext } from './utils/permissionContext';
import { applyThemeMode, getStoredThemeMode, resolveTheme, type ResolvedTheme } from './utils/theme';
import './App.css';
import { normalizeMonthlyResponse } from './utils/employee';

import { Header } from './components/Header';
import { Sidebar } from './components/Sidebar';
import { WebUpdateBanner } from './components/WebUpdateBanner';
import type { TimeRangePreset } from './components/dashboardUtils';

const LoginScreen = lazy(() => import('./components/LoginScreen').then(m => ({ default: m.LoginScreen })));
const MonthlyStatsGrid = lazy(() => import('./components/MonthlyStatsGrid').then(m => ({ default: m.MonthlyStatsGrid })));
const DailyStatsGrid = lazy(() => import('./components/DailyStatsGrid').then(m => ({ default: m.DailyStatsGrid })));
const MonthlyTab = lazy(() => import('./components/MonthlyTab').then(m => ({ default: m.MonthlyTab })));
const DailyTab = lazy(() => import('./components/DailyTab').then(m => ({ default: m.DailyTab })));
const ScheduleTab = lazy(() => import('./components/ScheduleTab').then(m => ({ default: m.ScheduleTab })));
const HistoryModal = lazy(() => import('./components/HistoryModal').then(m => ({ default: m.HistoryModal })));
const EditModal = lazy(() => import('./components/EditModal').then(m => ({ default: m.EditModal })));
const ManualModal = lazy(() => import('./components/ManualModal').then(m => ({ default: m.ManualModal })));
const DeviceTab = lazy(() => import('./components/DeviceTab').then(m => ({ default: m.DeviceTab })));
const UpdateTab = lazy(() => import('./components/UpdateTab').then(m => ({ default: m.UpdateTab })));
const BannerTab = lazy(() => import('./components/BannerTab').then(m => ({ default: m.BannerTab })));
const ServiceCatalogTab = lazy(() => import('./components/ServiceCatalogTab').then(m => ({ default: m.ServiceCatalogTab })));
const ServiceRequestsTab = lazy(() => import('./components/ServiceRequestsTab').then(m => ({ default: m.ServiceRequestsTab })));
const AboutUsTab = lazy(() => import('./components/AboutUsTab').then(m => ({ default: m.AboutUsTab })));
const OrdersTab = lazy(() => import('./components/OrdersTab').then(m => ({ default: m.OrdersTab })));
const QuotationsTab = lazy(() => import('./components/QuotationsTab').then(m => ({ default: m.QuotationsTab })));
const CustomersTab = lazy(() => import('./components/CustomersTab').then(m => ({ default: m.CustomersTab })));
const CustomerServiceHubTab = lazy(() => import('./components/CustomerServiceHubTab').then(m => ({ default: m.CustomerServiceHubTab })));
const WarehouseTab = lazy(() => import('./components/WarehouseTab').then(m => ({ default: m.WarehouseTab })));
const AccountsTab = lazy(() => import('./components/AccountsTab').then(m => ({ default: m.AccountsTab })));
const DashboardTab = lazy(() => import('./components/DashboardTab').then(m => ({ default: m.DashboardTab })));
const TerminalTab = lazy(() => import('./components/TerminalTab').then(m => ({ default: m.TerminalTab })));
const MediaCleanupTab = lazy(() => import('./components/MediaCleanupTab').then(m => ({ default: m.MediaCleanupTab })));
const NotificationManagementTab = lazy(() => import('./components/NotificationManagementTab').then(m => ({ default: m.NotificationManagementTab })));
const CustomerPortalApp = lazy(() => import('./components/portal/CustomerPortalApp').then(m => ({ default: m.CustomerPortalApp })));
const PublicInverterView = lazy(() => import('./components/portal/PublicInverterView').then(m => ({ default: m.PublicInverterView })));

const ATTENDANCE_TABS: ReadonlySet<ActiveTab> = new Set(['monthly', 'daily', 'schedule']);

function TabLoadingFallback() {
  return (
    <div className="loading-shell" role="status" aria-live="polite" style={{ padding: '24px' }}>
      <div className="crm-skeleton-panel">
        <div className="crm-skeleton crm-skeleton-line" />
        <div className="crm-skeleton crm-skeleton-chart" />
      </div>
    </div>
  );
}

import { getAuthHeaders, getJsonAuthHeaders, createTimeoutController } from './utils/auth';
import { getDailyStatusFromPattern } from './utils/employee';
import { getAdminSupportUnreadCount } from './utils/supportChatApi';
import { getServiceRequestSummary } from './utils/serviceRequestApi';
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
type ActiveTab = 'dashboard' | 'monthly' | 'daily' | 'schedule' | 'devices' | 'updates' | 'banners' | 'services' | 'service-requests' | 'about-us' | 'orders' | 'quotations' | 'customers' | 'customer-requests' | 'warehouse' | 'locations' | 'accounts' | 'notifications' | 'terminal' | 'media-cleanup';

const ALL_VALID_TABS: ActiveTab[] = [
  'dashboard', 'orders', 'quotations', 'service-requests', 'services',
  'customers', 'customer-requests',
  'warehouse', 'locations', 'monthly', 'daily', 'schedule',
  'devices', 'updates', 'banners', 'about-us',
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
  const [loading, setLoading] = useState<boolean>(false);

  const [dataSource, setDataSource] = useState<DataSource>('api');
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

  // Giữ cache nhẹ các tab đã mở để không phải fetch lại mỗi lần chuyển tab
  const [visitedTabs, setVisitedTabs] = useState<ActiveTab[]>(() => [activeTab]);
  useEffect(() => {
    if (activeTab === 'terminal') return;
    setVisitedTabs((prev) => (prev.includes(activeTab) ? prev : [...prev, activeTab]));
  }, [activeTab]);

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
  const [unreadSupportChatCount, setUnreadSupportChatCount] = useState<number>(0);
  const [pendingServiceRequestsCount, setPendingServiceRequestsCount] = useState<number>(0);

  const canViewServiceRequests = useMemo(
    () => !!currentUser && currentUser.role !== 'CUSTOMER' && canAccessTab(currentUser, 'service-requests'),
    [currentUser]
  );

  const fetchPendingServiceRequestsCount = useCallback(async () => {
    if (!canViewServiceRequests) {
      setPendingServiceRequestsCount(0);
      return;
    }
    const res = await getServiceRequestSummary();
    if (res.success && res.data) {
      setPendingServiceRequestsCount(Number(res.data.pending || 0));
    }
  }, [canViewServiceRequests]);

  useEffect(() => {
    if (!canViewServiceRequests) {
      setPendingServiceRequestsCount(0);
      return;
    }
    void fetchPendingServiceRequestsCount();
    const timer = window.setInterval(() => {
      if (!document.hidden) {
        void fetchPendingServiceRequestsCount();
      }
    }, 30000);
    return () => window.clearInterval(timer);
  }, [canViewServiceRequests, fetchPendingServiceRequestsCount, refreshTrigger]);

  const canViewSupportChat = useMemo(
    () => !!currentUser && currentUser.role !== 'CUSTOMER' && hasPermission(currentUser, 'CUSTOMER_REQUEST_REVIEW'),
    [currentUser]
  );

  const fetchAdminSupportUnreadCount = useCallback(async () => {
    if (!canViewSupportChat) {
      setUnreadSupportChatCount(0);
      return;
    }
    const res = await getAdminSupportUnreadCount();
    if (res.success && res.data) {
      setUnreadSupportChatCount(res.data.unreadCount);
    }
  }, [canViewSupportChat]);

  useEffect(() => {
    if (!canViewSupportChat) {
      setUnreadSupportChatCount(0);
      return;
    }
    void fetchAdminSupportUnreadCount();
    const timer = window.setInterval(() => {
      if (!document.hidden) {
        void fetchAdminSupportUnreadCount();
      }
    }, 15000);
    return () => window.clearInterval(timer);
  }, [canViewSupportChat, fetchAdminSupportUnreadCount, refreshTrigger]);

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
    setVisitedTabs(['dashboard']);
    setEmployees([]);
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

  const isAttendanceTabActive = ATTENDANCE_TABS.has(activeTab);

  // Chỉ tải dữ liệu chấm công tháng khi người dùng thực sự mở tab chấm công/lịch (không chặn startup toàn app)
  useEffect(() => {
    if (!isAttendanceTabActive) return;
    fetchMonthlyData();
  }, [isAttendanceTabActive, fetchMonthlyData, retryCount]);

  useEffect(() => {
    if (!isAuthenticated || currentUser?.role === 'CUSTOMER' || !isAttendanceTabActive) return;
    fetchWorkScheduleConfig()
      .then((cfg) => setScheduleConfig(cfg))
      .catch(() => {
        // Keep defaults or monthly-provided config if endpoint is unavailable
      });
  }, [isAuthenticated, currentUser?.role, isAttendanceTabActive, retryCount]);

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
      <Suspense fallback={<TabLoadingFallback />}>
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
      </Suspense>
    );
  }

  if (currentUser?.role === 'CUSTOMER' || (!isAuthenticated && isPortalMode)) {
    return (
      <Suspense fallback={<TabLoadingFallback />}>
        <CustomerPortalApp
          currentUser={currentUser}
          onLogout={handleLogout}
          onNavigateLogin={() => {
            setIsPortalMode(false);
            window.location.hash = '';
          }}
        />
      </Suspense>
    );
  }

  if (!isAuthenticated) {
    return (
      <Suspense fallback={<TabLoadingFallback />}>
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
                setVisitedTabs([firstAllowed]);
              }
            }
          }}
          showToast={showToast}
          onNavigatePortal={() => {
            setIsPortalMode(true);
            window.location.hash = '#track';
          }}
        />
      </Suspense>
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
        unreadSupportChatCount={unreadSupportChatCount}
        pendingServiceRequestsCount={pendingServiceRequestsCount}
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
          <Suspense fallback={<TabLoadingFallback />}>
            {!canAccessTab(currentUser, activeTab) && (
              <div className="crm-tab-panel" role="alert">
                Bạn chưa được cấp quyền sử dụng chức năng này. Chọn một mục được cấp quyền trong menu.
              </div>
            )}

            {visitedTabs.map((tab) => {
              if (tab === 'terminal' || !canAccessTab(currentUser, tab)) return null;
              const isVisible = activeTab === tab;
              return (
                <div
                  key={tab}
                  className="crm-tab-panel"
                  style={{ display: isVisible ? undefined : 'none' }}
                >
                  {tab === 'dashboard' ? (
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
                  ) : tab === 'monthly' ? (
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
                  ) : tab === 'daily' ? (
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
                  ) : tab === 'schedule' ? (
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
                  ) : tab === 'devices' ? (
                    <DeviceTab
                      showToast={showToast}
                      currentUser={currentUser}
                    />
                  ) : tab === 'updates' ? (
                    <UpdateTab
                      showToast={showToast}
                      refreshTrigger={refreshTrigger}
                    />
                  ) : tab === 'banners' ? (
                    <BannerTab
                      showToast={showToast}
                      currentUser={currentUser}
                    />
                  ) : tab === 'services' ? (
                    <ServiceCatalogTab
                      showToast={showToast}
                      currentUser={currentUser}
                      onOpenServiceRequests={
                        canAccessTab(currentUser, 'service-requests')
                          ? () => setActiveTab('service-requests')
                          : undefined
                      }
                      pendingServiceRequestsCount={pendingServiceRequestsCount}
                    />
                  ) : tab === 'service-requests' ? (
                    <ServiceRequestsTab
                      showToast={showToast}
                      currentUser={currentUser}
                      refreshTrigger={refreshTrigger}
                      onOpenServiceCatalog={() => setActiveTab('services')}
                      onPendingCountChange={setPendingServiceRequestsCount}
                    />
                  ) : tab === 'about-us' ? (
                    <AboutUsTab
                      showToast={showToast}
                      currentUser={currentUser}
                    />
                  ) : tab === 'orders' ? (
                    <OrdersTab
                      showToast={showToast}
                      currentUser={currentUser}
                    />
                  ) : tab === 'quotations' ? (
                    <QuotationsTab
                      showToast={showToast}
                      currentUser={currentUser}
                      refreshTrigger={refreshTrigger}
                    />
                  ) : tab === 'customers' ? (
                    <CustomersTab
                      showToast={showToast}
                      currentUser={currentUser}
                      onOpenCustomerHub={() => setActiveTab('customer-requests')}
                    />
                  ) : tab === 'customer-requests' ? (
                    <CustomerServiceHubTab
                      showToast={showToast}
                      currentUser={currentUser}
                      refreshTrigger={refreshTrigger}
                      onNavigateToTab={(t) => setActiveTab(t as ActiveTab)}
                      unreadSupportChatCount={unreadSupportChatCount}
                      onSupportChatUnreadChange={setUnreadSupportChatCount}
                    />
                  ) : tab === 'accounts' ? (
                    <AccountsTab
                      showToast={showToast}
                      currentUser={currentUser}
                    />
                  ) : tab === 'notifications' ? (
                    <NotificationManagementTab
                      showToast={showToast}
                      refreshTrigger={refreshTrigger}
                    />
                  ) : tab === 'media-cleanup' ? (
                    <MediaCleanupTab
                      showToast={showToast}
                      refreshTrigger={refreshTrigger}
                    />
                  ) : tab === 'locations' ? (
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
              );
            })}

            {activeTab === 'terminal' && canAccessTab(currentUser, 'terminal') && (
              <div className="crm-tab-panel">
                <TerminalTab
                  currentUser={currentUser}
                  showToast={showToast}
                />
              </div>
            )}
          </Suspense>
        </div>
      </div>

      <Suspense fallback={null}>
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
      </Suspense>
      <WebUpdateBanner />
    </div>
    </PermissionUserContext.Provider>
  );
}

export default App;
