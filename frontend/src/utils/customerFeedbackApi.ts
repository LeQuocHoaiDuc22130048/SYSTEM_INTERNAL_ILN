import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type {
  CustomerFeedback,
  CustomerFeedbackReply,
  FeedbackChannel,
  FeedbackChannelStatus,
  ReplyFeedbackPayload,
  FeedbackStatus,
} from '../types/customerFeedback';

export interface FeedbackFilterParams {
  keyword?: string;
  status?: string;
  type?: string;
  isUrgent?: boolean;
  customerId?: string;
  page?: number;
  size?: number;
}

/**
 * Kiểm tra trạng thái sẵn sàng các kênh phản hồi (Email SMTP, Zalo, Chat trực tiếp)
 */
export async function getFeedbackChannelStatus(): Promise<FeedbackChannelStatus | null> {
  try {
    const res = await fetch('/api/v1/customers/feedbacks/channel-status', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return json.data as FeedbackChannelStatus;
    }
    return null;
  } catch {
    return null;
  }
}

/**
 * Lấy danh sách phản hồi từ Backend Database (không dùng dữ liệu mẫu)
 */
export async function getCustomerFeedbacks(params: FeedbackFilterParams = {}): Promise<CustomerFeedback[]> {
  const query = new URLSearchParams();
  if (params.keyword?.trim()) query.append('keyword', params.keyword.trim());
  if (params.status && params.status !== 'ALL') query.append('status', params.status);
  if (params.type && params.type !== 'ALL') query.append('type', params.type);
  if (params.isUrgent !== undefined) query.append('isUrgent', String(params.isUrgent));
  if (params.customerId) query.append('customerId', params.customerId);
  query.append('page', String(params.page ?? 0));
  query.append('size', String(params.size ?? 50));

  try {
    const res = await fetch(`/api/v1/customers/feedbacks?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data?.content) {
      return (json.data.content as any[]).map(mapBackendFeedback);
    }
    return [];
  } catch (e) {
    console.warn('Không thể kết nối máy chủ để lấy phản hồi:', e);
    return [];
  }
}

/**
 * Admin / Kỹ sư trả lời phản hồi đa kênh và cập nhật tiến độ vào CSDL
 */
export async function updateFeedbackReply(payload: ReplyFeedbackPayload): Promise<CustomerFeedback> {
  const res = await fetch(`/api/v1/customers/feedbacks/${payload.feedbackId}/reply`, {
    method: 'PUT',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify({
      status: payload.status,
      reply: payload.reply,
      repliedBy: payload.repliedBy,
      channels: payload.channels,
      overrideEmail: payload.overrideEmail?.trim() || undefined,
      overridePhone: payload.overridePhone?.trim() || undefined,
    }),
  });
  const json = await res.json().catch(() => null);
  if (res.ok && json?.data) {
    return mapBackendFeedback(json.data);
  }
  throw new Error(json?.message || 'Không thể lưu phản hồi vào máy chủ');
}

/**
 * Gửi lại Email cho một lượt phản hồi trước đó bị lỗi
 */
export async function retryFeedbackReplyEmail(
  feedbackId: string,
  replyId: string,
  overrideEmail?: string
): Promise<CustomerFeedback> {
  const res = await fetch(`/api/v1/customers/feedbacks/${feedbackId}/replies/${replyId}/retry-email`, {
    method: 'POST',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify(overrideEmail?.trim() ? { overrideEmail: overrideEmail.trim() } : {}),
  });
  const json = await res.json().catch(() => null);
  if (res.ok && json?.data) {
    return mapBackendFeedback(json.data);
  }
  throw new Error(json?.message || 'Không thể gửi lại email phản hồi');
}

/**
 * Cập nhật trạng thái xử lý phản hồi trực tiếp vào CSDL
 */
export async function updateFeedbackStatusOnly(feedbackId: string, status: FeedbackStatus): Promise<CustomerFeedback> {
  const res = await fetch(`/api/v1/customers/feedbacks/${feedbackId}/status`, {
    method: 'PATCH',
    headers: getJsonAuthHeaders(),
    body: JSON.stringify({ status }),
  });
  const json = await res.json().catch(() => null);
  if (res.ok && json?.data) {
    return mapBackendFeedback(json.data);
  }
  throw new Error(json?.message || 'Không thể cập nhật trạng thái vào máy chủ');
}

function formatDateTimeString(raw?: string | null): string {
  if (!raw) return '';
  if (raw.includes('T')) {
    const d = new Date(raw);
    if (!isNaN(d.getTime())) {
      return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')} ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
    }
  }
  return raw;
}

export function mapBackendFeedbackReply(raw: any): CustomerFeedbackReply {
  return {
    id: raw.id || '',
    feedbackId: raw.feedbackId || '',
    senderType: raw.senderType || 'STAFF',
    senderUserId: raw.senderUserId || null,
    senderName: raw.senderName || 'CSKH LikeNew',
    message: raw.message || '',
    channels: Array.isArray(raw.channels) ? (raw.channels as FeedbackChannel[]) : ['PORTAL'],
    emailRecipient: raw.emailRecipient || null,
    emailStatus: raw.emailStatus || 'NOT_SENT',
    emailError: raw.emailError || null,
    zaloPhone: raw.zaloPhone || null,
    zaloStatus: raw.zaloStatus || 'NOT_SENT',
    zaloDeepLink: raw.zaloDeepLink || null,
    chatConversationId: raw.chatConversationId || null,
    chatMessageId: raw.chatMessageId || null,
    chatStatus: raw.chatStatus || 'NOT_SENT',
    createdAt: formatDateTimeString(raw.createdAt),
  };
}

export function mapBackendFeedback(raw: any): CustomerFeedback {
  return {
    id: raw.id || '',
    orderCode: raw.orderCode || 'Ý kiến chung',
    customerId: raw.customerId || null,
    customerName: raw.customerName || 'Khách hàng',
    customerPhone: raw.customerPhone || undefined,
    customerEmail: raw.customerEmail || undefined,
    customerCode: raw.customerCode || undefined,
    deviceModel: raw.deviceModel || undefined,
    rating: typeof raw.rating === 'number' ? raw.rating : 5,
    type: raw.type || 'SERVICE_QUALITY',
    typeName: raw.typeName || 'Đánh giá chất lượng',
    tags: Array.isArray(raw.tags) ? raw.tags : [],
    content: raw.content || '',
    images: Array.isArray(raw.images) ? raw.images : [],
    status: raw.status || 'PENDING',
    statusName: raw.statusName || 'Chờ tiếp nhận',
    createdAt: formatDateTimeString(raw.createdAt),
    reply: raw.reply || null,
    replyAt: formatDateTimeString(raw.replyAt) || null,
    repliedBy: raw.repliedBy || null,
    preferredChannel: (raw.preferredChannel || 'IN_APP_CHAT') as FeedbackChannel,
    lastReplyChannels: Array.isArray(raw.lastReplyChannels)
      ? (raw.lastReplyChannels as FeedbackChannel[])
      : [],
    replies: Array.isArray(raw.replies) ? raw.replies.map(mapBackendFeedbackReply) : [],
    latestZaloDeepLink: raw.latestZaloDeepLink || null,
    latestZaloMessage: raw.latestZaloMessage || null,
    isUrgent: raw.isUrgent === true || raw.urgent === true,
  };
}
