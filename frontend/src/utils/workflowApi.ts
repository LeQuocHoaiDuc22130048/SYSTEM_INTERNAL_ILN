import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';
import type { RepairWorkflowStep, SaveRepairWorkflowStepRequest } from '../types/workflow';
import type { RepairMedia } from '../types/orders';

export async function getRepairWorkflowSteps(
  includeInactive = false
): Promise<ApiResult<RepairWorkflowStep[]>> {
  try {
    const res = await fetch(`/api/v1/repair-workflow/steps?includeInactive=${includeInactive}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải quy trình sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function getPublicWorkflowSteps(): Promise<ApiResult<RepairWorkflowStep[]>> {
  try {
    const res = await fetch('/api/v1/portal/repair-workflow/steps');
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải quy trình sửa chữa',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function createRepairWorkflowStep(
  req: SaveRepairWorkflowStepRequest
): Promise<ApiResult<RepairWorkflowStep>> {
  try {
    const res = await fetch('/api/v1/repair-workflow/steps', {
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
      message: json?.message || 'Không thể tạo bước quy trình mới',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function updateRepairWorkflowStep(
  id: string,
  req: SaveRepairWorkflowStepRequest
): Promise<ApiResult<RepairWorkflowStep>> {
  try {
    const res = await fetch(`/api/v1/repair-workflow/steps/${id}`, {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể cập nhật bước quy trình',
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function reorderRepairWorkflowSteps(
  orderedIds: string[]
): Promise<ApiResult<RepairWorkflowStep[]>> {
  try {
    const res = await fetch('/api/v1/repair-workflow/steps/reorder', {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ orderedIds }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && Array.isArray(json?.data)) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể lưu thứ tự quy trình',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function deleteRepairWorkflowStep(id: string): Promise<ApiResult<void>> {
  try {
    const res = await fetch(`/api/v1/repair-workflow/steps/${id}`, {
      method: 'DELETE',
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return { success: true, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể xóa bước quy trình',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function uploadRepairStatusMedia(
  orderId: string,
  file: File,
  caption?: string,
  mediaType?: 'IMAGE' | 'VIDEO'
): Promise<ApiResult<RepairMedia>> {
  try {
    const formData = new FormData();
    formData.append('file', file);
    const params = new URLSearchParams();
    if (mediaType) params.set('type', mediaType);
    if (caption && caption.trim()) params.set('caption', caption.trim());
    const qs = params.toString();
    const query = qs ? `?${qs}` : '';
    const res = await fetch(`/api/v1/repair-orders/${orderId}/status-media${query}`, {
      method: 'POST',
      headers: getAuthHeaders(),
      body: formData,
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải ảnh/video trạng thái',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}
