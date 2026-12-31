import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';

export interface SupportChatConversation {
  id: string;
  type: string;
  name?: string | null;
  lastMessageContent?: string | null;
  lastMessageAt?: string | null;
  unreadCount: number;
  updatedAt?: string | null;
}

export interface SupportChatUnreadSummary {
  unreadCount: number;
  unreadConversations: number;
  conversationId?: string | null;
}

export interface SupportChatMessage {
  id: string;
  conversationId: string;
  senderId: string;
  senderName?: string | null;
  senderAvatar?: string | null;
  content?: string | null;
  mediaUrl?: string | null;
  messageType: string;
  createdAt: string;
}

function mapConversation(raw: any): SupportChatConversation {
  return {
    id: raw.id || '',
    type: raw.type || 'GROUP',
    name: raw.name || 'Hỗ trợ khách hàng',
    lastMessageContent: raw.lastMessageContent || raw.lastMessage?.content || null,
    lastMessageAt: raw.lastMessageAt || raw.lastMessage?.sentAt || raw.lastMessage?.createdAt || raw.updatedAt || null,
    unreadCount: typeof raw.unreadCount === 'number' ? raw.unreadCount : 0,
    updatedAt: raw.updatedAt || null,
  };
}

function mapMessage(raw: any): SupportChatMessage {
  return {
    id: raw.id || '',
    conversationId: raw.conversationId || '',
    senderId: raw.sender?.id || raw.senderId || '',
    senderName: raw.sender?.fullName || raw.senderName || raw.senderFullName || 'Người dùng',
    senderAvatar: raw.sender?.avatarUrl || raw.senderAvatar || raw.senderAvatarUrl || null,
    content: raw.content || '',
    mediaUrl: raw.mediaUrl || null,
    messageType: raw.messageType || 'TEXT',
    createdAt: raw.sentAt || raw.createdAt || '',
  };
}

// ── Customer Portal Support Chat APIs ────────────────────────────────────────

export async function getCustomerSupportConversation(): Promise<ApiResult<SupportChatConversation>> {
  try {
    const res = await fetch('/api/v1/customer/support-chat', { headers: getAuthHeaders() });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapConversation(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể mở cuộc trò chuyện hỗ trợ', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getCustomerSupportMessages(size = 40): Promise<ApiResult<SupportChatMessage[]>> {
  try {
    const res = await fetch(`/api/v1/customer/support-chat/messages?size=${size}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      const list = Array.isArray(json.data.content) ? json.data.content : [];
      return { success: true, data: list.map(mapMessage).reverse(), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tải tin nhắn', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function sendCustomerSupportMessage(content: string): Promise<ApiResult<SupportChatMessage>> {
  try {
    const res = await fetch('/api/v1/customer/support-chat/messages', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ content, messageType: 'TEXT' }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapMessage(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể gửi tin nhắn', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function sendCustomerSupportMedia(
  file: File,
  content?: string,
  messageType: 'IMAGE' | 'FILE' = 'IMAGE'
): Promise<ApiResult<SupportChatMessage>> {
  try {
    const form = new FormData();
    form.append('file', file);
    if (content?.trim()) form.append('content', content.trim());
    form.append('messageType', messageType);
    const res = await fetch('/api/v1/customer/support-chat/messages/media', {
      method: 'POST',
      headers: getAuthHeaders(),
      body: form,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapMessage(json.data), statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || (messageType === 'FILE' ? 'Không thể gửi tệp đính kèm' : 'Không thể gửi hình ảnh'),
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getCustomerSupportUnreadCount(): Promise<ApiResult<SupportChatUnreadSummary>> {
  try {
    const res = await fetch('/api/v1/customer/support-chat/unread-count', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: {
          unreadCount: Number(json.data.unreadCount) || 0,
          unreadConversations: Number(json.data.unreadConversations) || 0,
          conversationId: json.data.conversationId || null,
        },
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể kiểm tra tin nhắn chưa đọc',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function markCustomerSupportRead(): Promise<void> {
  try {
    await fetch('/api/v1/customer/support-chat/read', {
      method: 'PUT',
      headers: getAuthHeaders(),
    });
  } catch {
    // ignore
  }
}

// ── Admin / CSKH Support Chat APIs ───────────────────────────────────────────

export async function getAdminSupportUnreadCount(): Promise<ApiResult<SupportChatUnreadSummary>> {
  try {
    const res = await fetch('/api/v1/customers/support-chats/unread-count', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: {
          unreadCount: Number(json.data.unreadCount) || 0,
          unreadConversations: Number(json.data.unreadConversations) || 0,
          conversationId: json.data.conversationId || null,
        },
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể kiểm tra tin nhắn chưa đọc',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function listAdminSupportChats(keyword?: string): Promise<ApiResult<SupportChatConversation[]>> {
  const qs = keyword?.trim() ? `?keyword=${encodeURIComponent(keyword.trim())}` : '';
  try {
    const res = await fetch(`/api/v1/customers/support-chats${qs}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data.map(mapConversation), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tải danh sách chat khách hàng', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function openAdminSupportChatByCustomer(customerId: string): Promise<ApiResult<SupportChatConversation>> {
  try {
    const res = await fetch(`/api/v1/customers/support-chats/by-customer/${encodeURIComponent(customerId)}`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapConversation(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể mở chat với khách hàng này', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getAdminSupportMessages(conversationId: string, size = 50): Promise<ApiResult<SupportChatMessage[]>> {
  try {
    const res = await fetch(`/api/v1/customers/support-chats/${encodeURIComponent(conversationId)}/messages?size=${size}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      const list = Array.isArray(json.data.content) ? json.data.content : [];
      return { success: true, data: list.map(mapMessage).reverse(), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tải tin nhắn', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function sendAdminSupportMessage(conversationId: string, content: string): Promise<ApiResult<SupportChatMessage>> {
  try {
    const res = await fetch(`/api/v1/customers/support-chats/${encodeURIComponent(conversationId)}/messages`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ content, messageType: 'TEXT' }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapMessage(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể gửi tin nhắn', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function sendAdminSupportMedia(
  conversationId: string,
  file: File,
  content?: string
): Promise<ApiResult<SupportChatMessage>> {
  try {
    const form = new FormData();
    form.append('file', file);
    if (content?.trim()) form.append('content', content.trim());
    form.append('messageType', 'IMAGE');
    const res = await fetch(`/api/v1/customers/support-chats/${encodeURIComponent(conversationId)}/messages/media`, {
      method: 'POST',
      headers: getAuthHeaders(),
      body: form,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapMessage(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể gửi hình ảnh', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function markAdminSupportRead(conversationId: string): Promise<void> {
  try {
    await fetch(`/api/v1/customers/support-chats/${encodeURIComponent(conversationId)}/read`, {
      method: 'PUT',
      headers: getAuthHeaders(),
    });
  } catch {
    // ignore
  }
}

// ── Support Chat Preset FAQs & Auto-Reply APIs ───────────────────────────────

export type SupportChatFaqCategory = 'GENERAL' | 'WARRANTY' | 'ORDER' | 'BILLING' | 'TECHNICAL';

export interface SupportChatFaqItem {
  id: string;
  question: string;
  shortLabel?: string | null;
  answer: string;
  category: SupportChatFaqCategory;
  displayOrder: number;
  showAsQuickChip: boolean;
  isActive: boolean;
  createdAt?: string | null;
  updatedAt?: string | null;
}

export interface UpsertSupportChatFaqPayload {
  question: string;
  shortLabel?: string;
  answer: string;
  category?: SupportChatFaqCategory;
  displayOrder?: number;
  showAsQuickChip?: boolean;
  isActive?: boolean;
}

export interface AskSupportFaqResult {
  faq: SupportChatFaqItem;
  customerMessage: SupportChatMessage;
  autoReplyMessage?: SupportChatMessage | null;
}

function mapFaq(raw: any): SupportChatFaqItem {
  const cat = String(raw?.category || 'GENERAL').toUpperCase();
  const allowed: SupportChatFaqCategory[] = ['GENERAL', 'WARRANTY', 'ORDER', 'BILLING', 'TECHNICAL'];
  return {
    id: raw?.id || '',
    question: raw?.question || '',
    shortLabel: raw?.shortLabel || null,
    answer: raw?.answer || '',
    category: allowed.includes(cat as SupportChatFaqCategory) ? (cat as SupportChatFaqCategory) : 'GENERAL',
    displayOrder: typeof raw?.displayOrder === 'number' ? raw.displayOrder : 0,
    showAsQuickChip: Boolean(raw?.showAsQuickChip),
    isActive: raw?.isActive !== false,
    createdAt: raw?.createdAt || null,
    updatedAt: raw?.updatedAt || null,
  };
}

export async function getPublicSupportChatFaqs(): Promise<ApiResult<SupportChatFaqItem[]>> {
  try {
    const res = await fetch('/api/v1/portal/support-chat/faqs');
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data.map(mapFaq), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tải danh sách câu hỏi thường gặp', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function askCustomerSupportFaq(
  faqId: string,
  orderCode?: string | null
): Promise<ApiResult<AskSupportFaqResult>> {
  try {
    const res = await fetch(`/api/v1/customer/support-chat/faqs/${encodeURIComponent(faqId)}/ask`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(orderCode ? { orderCode } : {}),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: {
          faq: mapFaq(json.data.faq),
          customerMessage: mapMessage(json.data.customerMessage),
          autoReplyMessage: json.data.autoReplyMessage ? mapMessage(json.data.autoReplyMessage) : null,
        },
        statusCode: res.status,
      };
    }
    return { success: false, message: json?.message || 'Không thể gửi câu hỏi có sẵn', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function listAdminSupportChatFaqs(): Promise<ApiResult<SupportChatFaqItem[]>> {
  try {
    const res = await fetch('/api/v1/customers/support-chats/faqs', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data.map(mapFaq), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tải danh sách câu hỏi', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function createAdminSupportChatFaq(
  payload: UpsertSupportChatFaqPayload
): Promise<ApiResult<SupportChatFaqItem>> {
  try {
    const res = await fetch('/api/v1/customers/support-chats/faqs', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapFaq(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể tạo câu hỏi mới', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function updateAdminSupportChatFaq(
  id: string,
  payload: UpsertSupportChatFaqPayload
): Promise<ApiResult<SupportChatFaqItem>> {
  try {
    const res = await fetch(`/api/v1/customers/support-chats/faqs/${encodeURIComponent(id)}`, {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: mapFaq(json.data), statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể cập nhật câu hỏi', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function deleteAdminSupportChatFaq(id: string): Promise<ApiResult<null>> {
  try {
    const res = await fetch(`/api/v1/customers/support-chats/faqs/${encodeURIComponent(id)}`, {
      method: 'DELETE',
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return { success: true, data: null, statusCode: res.status };
    }
    return { success: false, message: json?.message || 'Không thể xóa câu hỏi', statusCode: res.status };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}
