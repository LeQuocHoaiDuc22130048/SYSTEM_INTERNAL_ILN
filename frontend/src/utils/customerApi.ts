import { getAuthHeaders, getJsonAuthHeaders } from './auth';
import type { RepairOrder } from '../types/orders';
import type {
  Customer,
  CustomerPageResponse,
  CustomerRequest,
  CustomerFilterParams,
  CustomerAccount,
  CustomerMergeResponse,
  CreateCustomerAccountRequest,
  CustomerAccountCreatedResponse,
  ResetCustomerPasswordRequest,
} from '../types/customer';

export interface ApiResult<T> {
  success: boolean;
  data?: T;
  message?: string;
  errors?: { field: string; message: string }[];
  statusCode?: number;
}

export async function getCustomerOrderCandidates(keyword: string, page = 0, unlinkedOnly = true): Promise<ApiResult<{ content: RepairOrder[]; totalPages: number }>> {
  const query = new URLSearchParams({ keyword: keyword.trim(), page: String(page), size: '20', unlinkedOnly: String(unlinkedOnly) });
  try {
    const res = await fetch(`/api/v1/repair-orders?${query}`, { headers: getAuthHeaders() });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) return { success: true, data: json.data };
    return { success: false, message: json?.message || 'Không thể tải danh sách đơn hàng' };
  } catch {
    return { success: false, message: 'Không thể kết nối máy chủ' };
  }
}

/**
 * Lấy danh sách khách hàng có phân trang, tìm kiếm, lọc active / type
 */
export async function getCustomers(params: CustomerFilterParams = {}): Promise<ApiResult<CustomerPageResponse>> {
  const query = new URLSearchParams();
  if (params.keyword && params.keyword.trim()) {
    query.append('keyword', params.keyword.trim());
  }
  if (params.active !== undefined && params.active !== null) {
    query.append('active', String(params.active));
  }
  if (params.type) {
    query.append('type', params.type);
  }
  query.append('page', String(params.page ?? 0));
  query.append('size', String(Math.min(params.size ?? 20, 50)));

  try {
    const res = await fetch(`/api/v1/customers?${query.toString()}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Lỗi tải danh sách khách hàng (${res.status})`,
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Đọc chi tiết khách hàng theo id (gồm cả inactive)
 */
export async function getCustomerById(id: string): Promise<ApiResult<Customer>> {
  try {
    const res = await fetch(`/api/v1/customers/${id}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Lỗi tải thông tin khách hàng (${res.status})`,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Tạo mới hồ sơ khách hàng
 */
export async function createCustomer(req: CustomerRequest): Promise<ApiResult<Customer>> {
  const body = {
    customerName: req.customerName.trim(),
    type: req.type,
    phone: req.phone?.trim() || null,
    email: req.email?.trim() || null,
    address: req.address?.trim() || null,
    taxCode: req.taxCode?.trim() || null,
    notes: req.notes?.trim() || null,
  };

  try {
    const res = await fetch('/api/v1/customers', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(body),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Tạo khách hàng thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Không thể tạo khách hàng (${res.status})`,
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Cập nhật thông tin khách hàng (PUT toàn bộ)
 */
export async function updateCustomer(id: string, req: CustomerRequest): Promise<ApiResult<Customer>> {
  const body = {
    customerName: req.customerName.trim(),
    type: req.type,
    phone: req.phone?.trim() || null,
    email: req.email?.trim() || null,
    address: req.address?.trim() || null,
    taxCode: req.taxCode?.trim() || null,
    notes: req.notes?.trim() || null,
  };

  try {
    const res = await fetch(`/api/v1/customers/${id}`, {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(body),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Cập nhật thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Không thể cập nhật khách hàng (${res.status})`,
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Bật/tắt trạng thái hoạt động của khách hàng
 */
export async function updateCustomerStatus(id: string, active: boolean): Promise<ApiResult<Customer>> {
  try {
    const res = await fetch(`/api/v1/customers/${id}/status`, {
      method: 'PATCH',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ active }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return {
        success: true,
        data: json?.data,
        message: active ? 'Đã kích hoạt lại khách hàng' : 'Đã ngừng hoạt động khách hàng',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || `Lỗi cập nhật trạng thái (${res.status})`,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Gán hoặc chuyển hồ sơ khách hàng cho đơn sửa chữa
 */
export async function linkRepairOrderCustomer(
  orderId: string,
  customerId: string,
  reason: string
): Promise<ApiResult<any>> {
  try {
    const res = await fetch(`/api/v1/repair-orders/${orderId}/customer`, {
      method: 'PUT',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({
        customerId,
        reason: reason.trim(),
      }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Gán hồ sơ thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Lỗi khi liên kết khách hàng (${res.status})`,
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Lấy danh sách đơn sửa chữa của khách hàng theo customerId
 */
export async function getCustomerRepairOrders(
  customerId: string,
  page = 0,
  size = 20
): Promise<ApiResult<{ content: any[]; totalElements: number; totalPages: number; number: number; last: boolean }>> {
  try {
    const res = await fetch(`/api/v1/repair-orders?customerId=${customerId}&page=${page}&size=${size}`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải đơn hàng của khách',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
  * Tạo tài khoản portal cho khách hàng
  */
export async function createCustomerAccount(
  customerId: string,
  req: CreateCustomerAccountRequest
): Promise<ApiResult<CustomerAccountCreatedResponse>> {
  try {
    const res = await fetch(`/api/v1/customers/${customerId}/accounts`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: 'Tạo tài khoản thành công', statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Không thể tạo tài khoản (${res.status})`,
      errors: json?.errors,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
  * Lấy danh sách tài khoản portal của khách hàng
  */
export async function getCustomerAccounts(
  customerId: string
): Promise<ApiResult<CustomerAccount[]>> {
  try {
    const res = await fetch(`/api/v1/customers/${customerId}/accounts`, {
      headers: getAuthHeaders(),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || 'Không thể tải danh sách tài khoản',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
  * Đặt lại mật khẩu tài khoản portal
  */
export async function resetCustomerPassword(
  customerId: string,
  accountId: string,
  req: ResetCustomerPasswordRequest
): Promise<ApiResult<void>> {
  try {
    const res = await fetch(`/api/v1/customers/${customerId}/accounts/${accountId}/reset-password`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(req),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return { success: true, message: 'Đổi mật khẩu thành công', statusCode: res.status };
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
  * Khóa / Mở khóa tài khoản portal
  */
export async function updateCustomerAccountStatus(
  customerId: string,
  accountId: string,
  active: boolean
): Promise<ApiResult<void>> {
  try {
    const res = await fetch(`/api/v1/customers/${customerId}/accounts/${accountId}/status`, {
      method: 'PATCH',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ active }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return {
        success: true,
        message: active ? 'Đã kích hoạt tài khoản' : 'Đã tạm khóa tài khoản',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể cập nhật trạng thái tài khoản',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Quản lý gộp hồ sơ khách hàng nguồn (sourceCustomerId) vào hồ sơ đích (targetCustomerId)
 */
export async function mergeCustomerProfiles(
  targetCustomerId: string,
  sourceCustomerId: string
): Promise<ApiResult<CustomerMergeResponse>> {
  try {
    const res = await fetch(`/api/v1/customers/${targetCustomerId}/merge`, {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ sourceCustomerId }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: json.data,
        message: json?.message || 'Đã gộp hồ sơ khách hàng thành công',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể gộp hồ sơ khách hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}

/**
 * Quản lý chuyển một tài khoản khách hàng sang hồ sơ khách hàng đích
 */
export async function reassignCustomerAccount(
  customerId: string,
  accountId: string,
  targetCustomerId: string,
  mergeSourceIfEmpty = true
): Promise<ApiResult<CustomerAccount>> {
  try {
    const res = await fetch(`/api/v1/customers/${customerId}/accounts/${accountId}/reassign`, {
      method: 'PATCH',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ targetCustomerId, mergeSourceIfEmpty }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: json.data,
        message: json?.message || 'Đã chuyển tài khoản sang hồ sơ đích',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể chuyển tài khoản khách hàng',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err.message || 'Lỗi kết nối máy chủ' };
  }
}
