import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';
import type {
  CreateCustomerRepairRequestPayload,
  CustomerRepairRequest,
  CustomerRepairRequestStatus,
  CustomerRepairRequestSummary,
  ReviewCustomerRepairRequestPayload,
} from '../types/customerRepairRequest';

// ── Customer Portal APIs ──────────────────────────────────────────────────────

export async function createMyRepairRequest(
  payload: CreateCustomerRepairRequestPayload
): Promise<ApiResult<CustomerRepairRequest>> {
  try {
    const res = await fetch('/api/v1/customer/repair-requests', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: json?.message, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể gửi yêu cầu sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getMyRepairRequests(
  size = 50
): Promise<ApiResult<CustomerRepairRequest[]>> {
  try {
    const res = await fetch(`/api/v1/customer/repair-requests?size=${size}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: json.data.content || [],
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải danh sách yêu cầu sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function cancelMyRepairRequest(
  requestId: string
): Promise<ApiResult<CustomerRepairRequest>> {
  try {
    const res = await fetch(
      `/api/v1/customer/repair-requests/${encodeURIComponent(requestId)}/cancel`,
      {
        method: 'POST',
        headers: getJsonAuthHeaders(),
      }
    );
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: json?.message, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể hủy yêu cầu sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function uploadMyRepairRequestImage(
  file: File
): Promise<ApiResult<string>> {
  try {
    const formData = new FormData();
    formData.append('file', file);
    const res = await fetch('/api/v1/customer/repair-requests/upload-image', {
      method: 'POST',
      headers: getAuthHeaders(),
      body: formData,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data?.imageUrl) {
      return { success: true, data: json.data.imageUrl, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải ảnh lên',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

// ── Admin / Manager APIs ──────────────────────────────────────────────────────

export async function searchCustomerRepairRequests(params?: {
  keyword?: string;
  status?: CustomerRepairRequestStatus | '';
  priority?: string;
  customerId?: string;
  page?: number;
  size?: number;
}): Promise<
  ApiResult<{
    content: CustomerRepairRequest[];
    totalElements: number;
    totalPages: number;
  }>
> {
  try {
    const query = new URLSearchParams();
    if (params?.keyword?.trim()) query.append('keyword', params.keyword.trim());
    if (params?.status) query.append('status', params.status);
    if (params?.priority) query.append('priority', params.priority);
    if (params?.customerId) query.append('customerId', params.customerId);
    query.append('page', String(params?.page ?? 0));
    query.append('size', String(params?.size ?? 100));

    const res = await fetch(`/api/v1/customers/repair-requests?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải danh sách yêu cầu sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getCustomerRepairRequestSummary(): Promise<
  ApiResult<CustomerRepairRequestSummary>
> {
  try {
    const res = await fetch('/api/v1/customers/repair-requests/summary', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải thống kê yêu cầu',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function reviewCustomerRepairRequest(
  requestId: string,
  payload: ReviewCustomerRepairRequestPayload
): Promise<ApiResult<CustomerRepairRequest>> {
  try {
    const res = await fetch(
      `/api/v1/customers/repair-requests/${encodeURIComponent(requestId)}/review`,
      {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify(payload),
      }
    );
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: json?.message, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể duyệt yêu cầu sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}
