import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';
import type {
  Customer,
  CustomerOrderResponse,
  CustomerOrderDetailResponse,
  CustomerUpdateResponse,
  CustomerMediaResponse,
  PortalTrackRequest,
  PublicInverterLookupResponse,
  PublishCustomerUpdateRequest,
  PublishCustomerMediaRequest,
  CustomerChangePasswordRequest,
  CustomerAccountProfileResponse,
  LinkExistingCustomerProfileRequest,
  UpdateCustomerAccountProfileRequest,
  CreateCustomerFeedbackPortalRequest,
} from '../types/customer';
import type { CustomerFeedback } from '../types/customerFeedback';

/**
 * Tạo URL QR công khai theo số Serial (S/N) của biến tần
 */
export function buildInverterQrUrl(serialNumber: string): string {
  const sn = serialNumber.trim();
  const origin =
    typeof window !== 'undefined' && window.location?.origin
      ? window.location.origin
      : 'https://inverterlikenew.com';
  return `${origin}/#inverter/${encodeURIComponent(sn)}`;
}

/**
 * Tách số S/N từ chuỗi QR (hỗ trợ cả URL #inverter/<SN>, ?sn=<SN> và chuỗi SN thuần)
 */
export function extractSerialFromQrInput(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return '';
  const hashMatch = trimmed.match(/#\/?inverter\/([^/?#\s]+)/i);
  if (hashMatch && hashMatch[1]) {
    try {
      return decodeURIComponent(hashMatch[1]).trim();
    } catch {
      return hashMatch[1].trim();
    }
  }
  const queryMatch = trimmed.match(/[?&]sn=([^&#\s]+)/i);
  if (queryMatch && queryMatch[1]) {
    try {
      return decodeURIComponent(queryMatch[1]).trim();
    } catch {
      return queryMatch[1].trim();
    }
  }
  return trimmed.replace(/^S\/N\s*:\s*/i, '').trim();
}

/**
 * Tra cứu toàn bộ thông tin biến tần công khai theo số Serial (S/N) khi khách quét mã QR
 */
export async function lookupPublicInverterBySerial(
  serialNumber: string
): Promise<ApiResult<PublicInverterLookupResponse>> {
  const sn = extractSerialFromQrInput(serialNumber);
  if (!sn) {
    return { success: false, message: 'Vui lòng nhập hoặc quét số S/N của biến tần' };
  }
  try {
    const res = await fetch(`/api/v1/portal/inverter/${encodeURIComponent(sn)}`);
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Không tìm thấy thông tin biến tần với số S/N: ${sn}`,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Tra cứu công khai đơn sửa chữa bằng mã đơn và 4 số cuối SĐT
 */
export async function trackPortalOrder(
  req: PortalTrackRequest
): Promise<ApiResult<CustomerOrderDetailResponse>> {
  try {
    const res = await fetch('/api/v1/portal/track', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không tìm thấy thông tin đơn hàng',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy hồ sơ khách hàng của tài khoản đang đăng nhập
 */
export async function getMyCustomerProfile(): Promise<ApiResult<Customer>> {
  try {
    const res = await fetch('/api/v1/customer/me', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể lấy thông tin khách hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy danh sách đơn hàng của khách hàng đang đăng nhập
 */
export async function getMyCustomerOrders(params?: {
  page?: number;
  size?: number;
  keyword?: string;
  status?: string;
}): Promise<
  ApiResult<{
    content: CustomerOrderResponse[];
    totalElements: number;
    totalPages: number;
    number: number;
    last: boolean;
  }>
> {
  const query = new URLSearchParams();
  if (params?.page !== undefined) query.append('page', String(params.page));
  if (params?.size !== undefined) query.append('size', String(params.size));
  if (params?.keyword && params.keyword.trim()) query.append('keyword', params.keyword.trim());
  if (params?.status && params.status.trim()) query.append('status', params.status.trim());

  try {
    const res = await fetch(`/api/v1/customer/orders?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể lấy danh sách đơn hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy chi tiết đơn hàng của khách hàng đang đăng nhập
 */
export async function getMyCustomerOrderDetail(
  orderId: string
): Promise<ApiResult<CustomerOrderDetailResponse>> {
  try {
    const res = await fetch(`/api/v1/customer/orders/${orderId}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể lấy chi tiết đơn hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Kỹ thuật viên / Quản lý đăng thông báo tiến độ cho khách xem
 */
export async function publishCustomerUpdate(
  orderId: string,
  req: PublishCustomerUpdateRequest
): Promise<ApiResult<CustomerUpdateResponse>> {
  try {
    const payload = {
      deviceId: req.deviceId || null,
      title: req.title,
      message: req.message || req.content || '',
      content: req.content || req.message || '',
    };
    const res = await fetch(`/api/v1/repair-orders/${orderId}/customer-updates`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Đã gửi cập nhật cho khách', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể gửi cập nhật',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy danh sách tiến độ đã xuất bản cho khách
 */
export async function getPublishedCustomerUpdates(
  orderId: string
): Promise<ApiResult<CustomerUpdateResponse[]>> {
  try {
    const res = await fetch(`/api/v1/repair-orders/${orderId}/customer-updates`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải tiến độ đã gửi',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Kỹ thuật viên / Quản lý đăng hình ảnh/video công khai cho khách
 */
export async function publishCustomerMedia(
  orderId: string,
  req: PublishCustomerMediaRequest
): Promise<ApiResult<CustomerMediaResponse>> {
  try {
    const payload = {
      mediaId: req.mediaId,
      caption: req.caption || null,
    };
    const res = await fetch(`/api/v1/repair-orders/${orderId}/customer-media`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Đã chia sẻ hình ảnh cho khách', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể chia sẻ hình ảnh',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Khách hàng tự liên kết tài khoản hiện tại vào hồ sơ khách hàng cũ bằng SĐT + Mã đơn sửa chữa
 */
export async function linkExistingCustomerProfile(
  req: LinkExistingCustomerProfileRequest
): Promise<ApiResult<CustomerAccountProfileResponse>> {
  try {
    const res = await fetch('/api/v1/customer/link-existing-profile', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: json.data,
        message: json?.message || 'Liên kết hồ sơ khách hàng thành công',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể liên kết hồ sơ khách hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Khách hàng tự đổi mật khẩu tài khoản
 */
export async function changeCustomerPassword(
  req: CustomerChangePasswordRequest
): Promise<ApiResult<void>> {
  try {
    const res = await fetch('/api/v1/customer/change-password', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return { success: true, message: json?.message || 'Đổi mật khẩu thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể đổi mật khẩu',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy danh sách media đã xuất bản cho khách
 */
export async function getPublishedCustomerMedia(
  orderId: string
): Promise<ApiResult<CustomerMediaResponse[]>> {
  try {
    const res = await fetch(`/api/v1/repair-orders/${orderId}/customer-media`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải hình ảnh đã chia sẻ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy thông tin tài khoản và avatar của khách hàng
 */
export async function getCustomerAccountProfile(): Promise<ApiResult<CustomerAccountProfileResponse>> {
  try {
    const res = await fetch('/api/v1/customer/account-profile', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể lấy thông tin tài khoản',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Cập nhật thông tin cá nhân của tài khoản khách hàng
 */
export async function updateCustomerAccountProfile(
  req: UpdateCustomerAccountProfileRequest
): Promise<ApiResult<CustomerAccountProfileResponse>> {
  try {
    const res = await fetch('/api/v1/customer/account-profile', {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Cập nhật thông tin thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể cập nhật thông tin',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Tải lên ảnh đại diện (avatar) của khách hàng
 */
export async function uploadCustomerAvatar(
  file: File
): Promise<ApiResult<CustomerAccountProfileResponse>> {
  try {
    const formData = new FormData();
    formData.append('file', file);

    const headers = getAuthHeaders();

    const res = await fetch('/api/v1/customer/avatar', {
      method: 'POST',
      headers,
      body: formData,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Cập nhật ảnh đại diện thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải lên ảnh đại diện',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Khách hàng lấy lịch sử đánh giá & yêu cầu bảo hành đã gửi
 */
export async function getMyPortalFeedbacks(params?: {
  page?: number;
  size?: number;
}): Promise<ApiResult<{ content: CustomerFeedback[]; totalElements: number }>> {
  try {
    const query = new URLSearchParams();
    query.append('page', String(params?.page ?? 0));
    query.append('size', String(params?.size ?? 30));
    const res = await fetch(`/api/v1/customer/feedbacks?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      const content = Array.isArray(json.data.content)
        ? json.data.content.map((raw: any) => ({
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
            createdAt: raw.createdAt || '',
            reply: raw.reply || null,
            replyAt: raw.replyAt || null,
            repliedBy: raw.repliedBy || null,
            preferredChannel: raw.preferredChannel || 'IN_APP_CHAT',
            lastReplyChannels: Array.isArray(raw.lastReplyChannels) ? raw.lastReplyChannels : [],
            replies: Array.isArray(raw.replies) ? raw.replies : [],
            isUrgent: raw.isUrgent === true || raw.urgent === true,
          }))
        : [];
      return {
        success: true,
        data: { content, totalElements: json.data.totalElements ?? content.length },
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải lịch sử phản hồi',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Khách hàng gửi đánh giá dịch vụ hoặc yêu cầu bảo hành
 */
export async function createPortalFeedback(
  req: CreateCustomerFeedbackPortalRequest
): Promise<ApiResult<CustomerFeedback>> {
  try {
    const res = await fetch('/api/v1/customer/feedbacks', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể gửi phản hồi',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Khách hàng tải ảnh minh họa cho phản hồi / bảo hành
 */
export async function uploadPortalFeedbackImage(
  file: File
): Promise<ApiResult<{ imageUrl: string }>> {
  try {
    const formData = new FormData();
    formData.append('file', file);
    const res = await fetch('/api/v1/customer/feedbacks/upload-image', {
      method: 'POST',
      headers: getAuthHeaders(),
      body: formData,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data?.imageUrl) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải ảnh đính kèm',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

