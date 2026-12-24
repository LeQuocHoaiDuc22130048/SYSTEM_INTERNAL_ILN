/** Thời gian timeout tối đa cho mỗi request API (ms) */
export const REQUEST_TIMEOUT_MS = 8000;

/** Số phút ân hạn khi tính đi muộn */
export const LATE_GRACE_MINUTES = 15;

/** Số ngày công chuẩn trong tháng */
export const STANDARD_WORK_DAYS = 26;

const CLIENT_VERSION = '0.0.0';

function requestId(): string {
  if (typeof crypto !== 'undefined' && 'randomUUID' in crypto) {
    return crypto.randomUUID();
  }
  return `${Date.now()}-${Math.random().toString(36).slice(2)}`;
}

export function getDiagnosticHeaders(): Record<string, string> {
  return {
    'X-Request-Id': requestId(),
    'X-App-Version': CLIENT_VERSION,
    'X-Platform': 'WEB',
    'X-Device-Id': 'web-browser',
  };
}

/**
 * Tạo Authorization headers từ access token lưu trong localStorage.
 * Trả về object headers sẵn sàng truyền vào fetch().
 */
export function getAuthHeaders(): Record<string, string> {
  const token = localStorage.getItem('accessToken');
  return {
    ...getDiagnosticHeaders(),
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
  };
}

/**
 * Tạo headers JSON + Authorization cho các request có body (POST/PUT).
 */
export function getJsonAuthHeaders(): Record<string, string> {
  return {
    'Content-Type': 'application/json',
    ...getAuthHeaders(),
  };
}

/**
 * Tạo AbortController với timeout tự động.
 * Trả về { signal, clearTimeout } để dùng với fetch().
 */
export function createTimeoutController(timeoutMs = REQUEST_TIMEOUT_MS) {
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), timeoutMs);
  return { signal: controller.signal, clear: () => clearTimeout(timeoutId) };
}

/**
 * Biến lưu trữ Promise làm mới token đang chạy để tránh gọi nhiều API refresh đồng thời (race condition)
 */
let refreshPromise: Promise<string | null> | null = null;
let interceptorInstalled = false;
let rawFetchRef: typeof window.fetch | null = null;

async function doRefreshToken(): Promise<string | null> {
  const refreshToken = localStorage.getItem('refreshToken');
  if (!refreshToken) {
    return null;
  }

  try {
    const nativeFetch = rawFetchRef ?? window.fetch.bind(window);
    const refreshResponse = await nativeFetch('/api/v1/auth/refresh', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ refreshToken }),
    });

    if (refreshResponse.ok) {
      const result = await refreshResponse.json();
      if (result && result.data) {
        const { accessToken, refreshToken: newRefreshToken } = result.data;
        localStorage.setItem('accessToken', accessToken);
        localStorage.setItem('refreshToken', newRefreshToken);
        if (result.data.userInfo) {
          const prevUser = localStorage.getItem('currentUser');
          const newUser = JSON.stringify(result.data.userInfo);
          if (prevUser !== newUser) {
            localStorage.setItem('currentUser', newUser);
            window.dispatchEvent(new Event('permissions-updated'));
          }
        }
        return accessToken;
      }
    } else {
      // Refresh token đã hết hạn hoặc không hợp lệ -> xóa auth và báo hết phiên
      localStorage.removeItem('accessToken');
      localStorage.removeItem('refreshToken');
      localStorage.removeItem('currentUser');
      window.dispatchEvent(new CustomEvent('auth:expired'));
    }
  } catch (e) {
    console.error('[Auth Interceptor] Lỗi khi tự động làm mới token:', e);
  }
  return null;
}

let lastForbiddenSyncAt = 0;

/**
 * Thiết lập interceptor cho window.fetch toàn cục (idempotent — an toàn với HMR)
 * để tự động refresh token khi gặp lỗi 401 (Unauthorized),
 * đồng thời đồng bộ lại danh sách quyền ngay lập tức khi nhận 403 (Forbidden).
 */
export function setupFetchInterceptor() {
  if (interceptorInstalled) {
    return;
  }
  interceptorInstalled = true;
  const originalFetch = window.fetch.bind(window);
  rawFetchRef = originalFetch;
  window.fetch = async function (input, init) {
    const response = await originalFetch(input, init);
    const url = typeof input === 'string' ? input : (input instanceof URL ? input.toString() : (input as Request).url);

    if (response.status === 403 && !url.includes('/api/v1/auth/')) {
      const now = Date.now();
      if (now - lastForbiddenSyncAt > 2000) {
        lastForbiddenSyncAt = now;
        window.dispatchEvent(new Event('permissions-updated'));
      }
      return response;
    }

    if (response.status === 401) {
      // Không tự động refresh đối với các API auth cơ bản (login, refresh, logout) để tránh lặp vô hạn
      if (url.includes('/api/v1/auth/refresh') || url.includes('/api/v1/auth/login') || url.includes('/api/v1/auth/logout')) {
        return response;
      }

      const refreshToken = localStorage.getItem('refreshToken');
      if (refreshToken) {
        if (!refreshPromise) {
          refreshPromise = doRefreshToken().finally(() => {
            refreshPromise = null;
          });
        }

        const newAccessToken = await refreshPromise;
        if (newAccessToken) {
          // Cập nhật Authorization header trong init
          const newInit = init ? { ...init } : {};
          if (newInit.headers) {
            if (newInit.headers instanceof Headers) {
              newInit.headers.set('Authorization', `Bearer ${newAccessToken}`);
            } else if (Array.isArray(newInit.headers)) {
              const headersArray = [...newInit.headers];
              const authIndex = headersArray.findIndex(h => h[0].toLowerCase() === 'authorization');
              if (authIndex !== -1) {
                headersArray[authIndex] = ['Authorization', `Bearer ${newAccessToken}`];
              } else {
                headersArray.push(['Authorization', `Bearer ${newAccessToken}`]);
              }
              newInit.headers = headersArray;
            } else {
              newInit.headers = {
                ...newInit.headers,
                'Authorization': `Bearer ${newAccessToken}`
              };
            }
          } else {
            newInit.headers = {
              'Authorization': `Bearer ${newAccessToken}`
            };
          }

          // Thực hiện lại request ban đầu với token mới
          return originalFetch(input, newInit);
        }
      }
    }

    return response;
  };
}
