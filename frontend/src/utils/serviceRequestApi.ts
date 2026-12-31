import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';
import type {
  CreateServiceRequestPayload,
  ServiceRequest,
  ServiceRequestStatus,
  ServiceRequestSummary,
  UpdateServiceRequestStatusPayload,
} from '../types/serviceRequest';
import type { ServiceCatalogItem } from '../components/ServiceCatalogTab';

// ── Public Service Catalog API ────────────────────────────────────────────────

export async function getPublicServiceCatalog(): Promise<ApiResult<ServiceCatalogItem[]>> {
  try {
    const res = await fetch('/api/v1/portal/services');
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải danh mục dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

// ── Customer Portal APIs ──────────────────────────────────────────────────────

export async function createMyServiceRequest(
  payload: CreateServiceRequestPayload
): Promise<ApiResult<ServiceRequest>> {
  try {
    const res = await fetch('/api/v1/customer/service-requests', {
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
      message: json?.message || 'Không thể gửi yêu cầu đặt dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getMyServiceRequests(
  size = 50
): Promise<ApiResult<ServiceRequest[]>> {
  try {
    const res = await fetch(`/api/v1/customer/service-requests?size=${size}`, {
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
      message: json?.message || 'Không thể tải danh sách yêu cầu dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function cancelMyServiceRequest(
  requestId: string
): Promise<ApiResult<ServiceRequest>> {
  try {
    const res = await fetch(
      `/api/v1/customer/service-requests/${encodeURIComponent(requestId)}/cancel`,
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
      message: json?.message || 'Không thể hủy yêu cầu dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

// ── Admin / Manager APIs ──────────────────────────────────────────────────────

export async function searchServiceRequests(params?: {
  keyword?: string;
  status?: ServiceRequestStatus | '';
  serviceCode?: string;
  priority?: string;
  customerId?: string;
  page?: number;
  size?: number;
}): Promise<
  ApiResult<{
    content: ServiceRequest[];
    totalElements: number;
    totalPages: number;
  }>
> {
  try {
    const query = new URLSearchParams();
    if (params?.keyword?.trim()) query.append('keyword', params.keyword.trim());
    if (params?.status) query.append('status', params.status);
    if (params?.serviceCode) query.append('serviceCode', params.serviceCode);
    if (params?.priority) query.append('priority', params.priority);
    if (params?.customerId) query.append('customerId', params.customerId);
    query.append('page', String(params?.page ?? 0));
    query.append('size', String(params?.size ?? 100));

    const res = await fetch(`/api/v1/service-requests?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải danh sách yêu cầu dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getServiceRequestSummary(): Promise<
  ApiResult<ServiceRequestSummary>
> {
  try {
    const res = await fetch('/api/v1/service-requests/summary', {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải thống kê yêu cầu dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function updateServiceRequestStatus(
  requestId: string,
  payload: UpdateServiceRequestStatusPayload
): Promise<ApiResult<ServiceRequest>> {
  try {
    const res = await fetch(
      `/api/v1/service-requests/${encodeURIComponent(requestId)}/status`,
      {
        method: 'PATCH',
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
      message: json?.message || 'Không thể cập nhật trạng thái yêu cầu dịch vụ',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}
