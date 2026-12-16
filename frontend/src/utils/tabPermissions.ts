import type { UserInfo } from '../mockData';
import { hasPermission } from './permissions';

export function canAccessTab(user: UserInfo | null, tab: string): boolean {
  const permissions: Record<string, string[]> = {
    dashboard: ['DASHBOARD_VIEW'], monthly: ['ATTENDANCE_REPORT_VIEW'], daily: ['ATTENDANCE_REPORT_VIEW'],
    schedule: ['SCHEDULE_VIEW', 'SCHEDULE_UPDATE', 'ATTENDANCE_REPORT_VIEW'],
    orders: ['REPAIR_VIEW'], quotations: ['REPAIR_VIEW'], customers: ['CUSTOMER_VIEW'], 'customer-requests': ['CUSTOMER_VIEW', 'REPAIR_VIEW'], warehouse: ['WAREHOUSE_VIEW'], locations: ['WAREHOUSE_VIEW'],
    devices: ['DEVICE_VIEW'], banners: ['BANNER_VIEW'], services: ['BANNER_VIEW'], updates: ['APP_UPDATE_VIEW'],
    accounts: ['PERMISSION_VIEW', 'EMPLOYEE_STATUS_UPDATE'],
    notifications: ['NOTIFICATION_MANAGE', 'PERMISSION_VIEW', 'BANNER_MANAGE'],
    terminal: ['SYSTEM_TERMINAL'],
    'media-cleanup': ['PERMISSION_VIEW', 'SYSTEM_TERMINAL'],
  };
  return (permissions[tab] ?? []).some(permission => hasPermission(user, permission));
}
