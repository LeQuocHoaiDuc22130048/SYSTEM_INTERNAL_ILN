import { getAuthHeaders, getJsonAuthHeaders } from './auth';

export type SystemAnnouncementAudience = 'ALL' | 'CUSTOMERS' | 'STAFF' | 'ROLES';

export interface AdminNotificationItem {
  id: string;
  recipientId: string;
  recipientName: string;
  recipientUsername: string;
  recipientRole: string;
  type: string;
  typeDisplayName: string;
  title: string;
  body: string;
  refType: string | null;
  refId: string | null;
  isRead: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface PageResult<T> {
  content: T[];
  totalElements: number;
  totalPages: number;
  number: number;
  size: number;
}

export interface SystemAnnouncementItem {
  id: string;
  title: string;
  body: string;
  audience: SystemAnnouncementAudience;
  targetRoles: string[];
  pushEnabled: boolean;
  status: 'DRAFT' | 'SENT' | string;
  sentCount: number;
  deliveredCount: number;
  readCount: number;
  sentAt: string | null;
  createdByName: string | null;
  updatedByName: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface UpsertSystemAnnouncementPayload {
  title: string;
  body: string;
  audience: SystemAnnouncementAudience;
  targetRoles?: string[];
  pushEnabled: boolean;
  sendNow: boolean;
}

export interface NotificationTemplateItem {
  id: string;
  type: string;
  category: 'CUSTOMER' | 'REPAIR' | 'WAREHOUSE' | 'ATTENDANCE' | 'SYSTEM' | string;
  displayName: string;
  description: string | null;
  sampleTitle: string;
  sampleBody: string;
  defaultTitleTemplate: string;
  defaultBodyTemplate: string;
  titleTemplate: string;
  bodyTemplate: string;
  enabled: boolean;
  pushEnabled: boolean;
  customized: boolean;
  totalSentCount: number;
  updatedAt: string | null;
}

export interface UpdateNotificationTemplatePayload {
  displayName?: string;
  description?: string;
  titleTemplate: string;
  bodyTemplate: string;
  enabled: boolean;
  pushEnabled: boolean;
}

const BASE = '/api/v1/admin/notifications';

async function parseJson<T>(res: Response, fallbackMessage: string): Promise<T> {
  const payload = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(payload?.message || fallbackMessage);
  }
  return (payload?.data ?? payload) as T;
}

export async function fetchAllSystemNotifications(params?: {
  keyword?: string;
  type?: string;
  isRead?: boolean | null;
  page?: number;
  size?: number;
}): Promise<PageResult<AdminNotificationItem>> {
  const qs = new URLSearchParams();
  if (params?.keyword?.trim()) qs.set('keyword', params.keyword.trim());
  if (params?.type && params.type !== 'ALL') qs.set('type', params.type);
  if (params?.isRead !== undefined && params?.isRead !== null) {
    qs.set('isRead', String(params.isRead));
  }
  qs.set('page', String(params?.page ?? 0));
  qs.set('size', String(params?.size ?? 25));

  const res = await fetch(`${BASE}/all?${qs.toString()}`, {
    headers: getAuthHeaders(),
  });
  return parseJson<PageResult<AdminNotificationItem>>(
    res,
    'Không thể tải danh sách toàn bộ thông báo hệ thống'
  );
}

export async function updateSystemNotificationItem(
  id: string,
  body: { title: string; body: string }
): Promise<AdminNotificationItem> {
  const res = await fetch(`${BASE}/items/${encodeURIComponent(id)}`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(body),
  });
  return parseJson<AdminNotificationItem>(res, 'Không thể cập nhật nội dung thông báo');
}

export async function deleteSystemNotificationItem(id: string): Promise<void> {
  const res = await fetch(`${BASE}/items/${encodeURIComponent(id)}`, {
    method: 'DELETE',
    headers: getAuthHeaders(),
  });
  await parseJson<unknown>(res, 'Không thể xóa thông báo');
}

export async function fetchSystemAnnouncements(params?: {
  keyword?: string;
  audience?: string;
  status?: string;
}): Promise<SystemAnnouncementItem[]> {
  const qs = new URLSearchParams();
  if (params?.keyword?.trim()) qs.set('keyword', params.keyword.trim());
  if (params?.audience && params.audience !== 'ALL_FILTER') qs.set('audience', params.audience);
  if (params?.status && params.status !== 'ALL') qs.set('status', params.status);
  const suffix = qs.toString() ? `?${qs.toString()}` : '';
  const res = await fetch(`${BASE}/announcements${suffix}`, {
    headers: getAuthHeaders(),
  });
  return parseJson<SystemAnnouncementItem[]>(res, 'Không thể tải danh sách thông báo chung');
}

export async function createSystemAnnouncement(
  body: UpsertSystemAnnouncementPayload
): Promise<SystemAnnouncementItem> {
  const res = await fetch(`${BASE}/announcements`, {
    method: 'POST',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(body),
  });
  return parseJson<SystemAnnouncementItem>(res, 'Không thể tạo thông báo hệ thống');
}

export async function updateSystemAnnouncement(
  id: string,
  body: UpsertSystemAnnouncementPayload
): Promise<SystemAnnouncementItem> {
  const res = await fetch(`${BASE}/announcements/${encodeURIComponent(id)}`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(body),
  });
  return parseJson<SystemAnnouncementItem>(res, 'Không thể cập nhật thông báo hệ thống');
}

export async function resendSystemAnnouncement(id: string): Promise<SystemAnnouncementItem> {
  const res = await fetch(`${BASE}/announcements/${encodeURIComponent(id)}/resend`, {
    method: 'POST',
    headers: getAuthHeaders(),
  });
  return parseJson<SystemAnnouncementItem>(res, 'Không thể gửi lại thông báo hệ thống');
}

export async function deleteSystemAnnouncement(id: string): Promise<void> {
  const res = await fetch(`${BASE}/announcements/${encodeURIComponent(id)}`, {
    method: 'DELETE',
    headers: getAuthHeaders(),
  });
  await parseJson<unknown>(res, 'Không thể thu hồi/xóa thông báo hệ thống');
}

export async function fetchNotificationTemplates(): Promise<NotificationTemplateItem[]> {
  const res = await fetch(`${BASE}/templates`, {
    headers: getAuthHeaders(),
  });
  return parseJson<NotificationTemplateItem[]>(res, 'Không thể tải cấu hình mẫu thông báo');
}

export async function updateNotificationTemplate(
  type: string,
  body: UpdateNotificationTemplatePayload
): Promise<NotificationTemplateItem> {
  const res = await fetch(`${BASE}/templates/${encodeURIComponent(type)}`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(body),
  });
  return parseJson<NotificationTemplateItem>(res, 'Không thể lưu mẫu thông báo');
}

export async function resetNotificationTemplate(type: string): Promise<NotificationTemplateItem> {
  const res = await fetch(`${BASE}/templates/${encodeURIComponent(type)}/reset`, {
    method: 'POST',
    headers: getAuthHeaders(),
  });
  return parseJson<NotificationTemplateItem>(res, 'Không thể khôi phục mẫu mặc định');
}
