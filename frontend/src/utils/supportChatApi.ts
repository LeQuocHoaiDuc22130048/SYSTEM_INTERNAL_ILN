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
    lastMessageAt: raw.lastMessageAt || raw.lastMessage?.createdAt || raw.updatedAt || null,
    unreadCount: typeof raw.unreadCount === 'number' ? raw.unreadCount : 0,
    updatedAt: raw.updatedAt || null,
  };
}

function mapMessage(raw: any): SupportChatMessage {
  return {
    id: raw.id || '',
    conversationId: raw.conversationId || '',
    senderId: raw.senderId || '',
    senderName: raw.senderName || raw.senderFullName || 'Người dùng',
    senderAvatar: raw.senderAvatar || raw.senderAvatarUrl || null,
    content: raw.content || '',
    mediaUrl: raw.mediaUrl || null,
    messageType: raw.messageType || 'TEXT',
    createdAt: raw.createdAt || '',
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

export async function sendCustomerSupportMedia(file: File, content?: string): Promise<ApiResult<SupportChatMessage>> {
  try {
    const form = new FormData();
    form.append('file', file);
    if (content?.trim()) form.append('content', content.trim());
    form.append('messageType', 'IMAGE');
    const res = await fetch('/api/v1/customer/support-chat/messages/media', {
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
