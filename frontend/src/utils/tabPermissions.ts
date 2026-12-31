import type { UserInfo } from '../mockData';
import { hasPermission } from './permissions';

export function canAccessTab(user: UserInfo | null, tab: string): boolean {
  const permissions: Record<string, string[]> = {
    dashboard: ['DASHBOARD_VIEW'], monthly: ['ATTENDANCE_REPORT_VIEW'], daily: ['ATTENDANCE_REPORT_VIEW'],
    schedule: ['SCHEDULE_VIEW', 'SCHEDULE_UPDATE', 'ATTENDANCE_REPORT_VIEW'],
    orders: ['REPAIR_VIEW'], quotations: ['REPAIR_VIEW'], customers: ['CUSTOMER_VIEW'], 'customer-requests': ['CUSTOMER_VIEW', 'CUSTOMER_REQUEST_REVIEW'], warehouse: ['WAREHOUSE_VIEW'], locations: ['WAREHOUSE_VIEW'],
    devices: ['DEVICE_VIEW'], banners: ['BANNER_VIEW'], services: ['SERVICE_CATALOG_VIEW'], 'service-requests': ['SERVICE_CATALOG_VIEW', 'CUSTOMER_REQUEST_REVIEW'], 'about-us': ['SERVICE_CATALOG_VIEW', 'BANNER_VIEW', 'CUSTOMER_ACCOUNT_MANAGE'], updates: ['APP_UPDATE_VIEW'],
    accounts: ['PERMISSION_VIEW', 'EMPLOYEE_STATUS_UPDATE', 'ACCOUNT_CREATE'],
    notifications: ['NOTIFICATION_MANAGE'],
    terminal: ['SYSTEM_TERMINAL'],
    'media-cleanup': ['MEDIA_CLEANUP_MANAGE'],
  };
  return (permissions[tab] ?? []).some(permission => hasPermission(user, permission));
}
