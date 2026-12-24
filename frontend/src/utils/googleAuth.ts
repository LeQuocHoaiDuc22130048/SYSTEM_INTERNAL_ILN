import { getJsonAuthHeaders } from './auth';
import type { ApiResult } from './customerApi';

export const GOOGLE_WEB_CLIENT_ID: string =
  (import.meta.env.VITE_GOOGLE_CLIENT_ID as string | undefined)?.trim() ||
  '589453753269-ppp17j2ftb0anma4v1evr3a5m0hn0dcj.apps.googleusercontent.com';

declare global {
  interface Window {
    google?: {
      accounts?: {
        id?: {
          initialize: (config: {
            client_id: string;
            callback: (response: { credential?: string }) => void;
            auto_select?: boolean;
            cancel_on_tap_outside?: boolean;
          }) => void;
          renderButton: (
            parent: HTMLElement,
            options: {
              type?: 'standard' | 'icon';
              theme?: 'outline' | 'filled_blue' | 'filled_black';
              size?: 'large' | 'medium' | 'small';
              text?: 'signin_with' | 'signup_with' | 'continue_with' | 'signin';
              shape?: 'rectangular' | 'pill' | 'circle' | 'square';
              logo_alignment?: 'left' | 'center';
              width?: number | string;
              locale?: string;
            }
          ) => void;
          disableAutoSelect?: () => void;
        };
      };
    };
  }
}

let gsiScriptPromise: Promise<void> | null = null;

export function loadGoogleIdentityScript(): Promise<void> {
  if (typeof window === 'undefined') {
    return Promise.reject(new Error('Google Sign-In chỉ hỗ trợ trên trình duyệt'));
  }
  if (window.google?.accounts?.id) {
    return Promise.resolve();
  }
  if (gsiScriptPromise) {
    return gsiScriptPromise;
  }

  gsiScriptPromise = new Promise<void>((resolve, reject) => {
    const existing = document.querySelector<HTMLScriptElement>(
      'script[src="https://accounts.google.com/gsi/client"]'
    );
    if (existing) {
      if (window.google?.accounts?.id) {
        resolve();
        return;
      }
      existing.addEventListener('load', () => resolve(), { once: true });
      existing.addEventListener('error', () => {
        gsiScriptPromise = null;
        reject(new Error('Không thể tải thư viện Google Sign-In'));
      }, { once: true });
      return;
    }

    const script = document.createElement('script');
    script.src = 'https://accounts.google.com/gsi/client';
    script.async = true;
    script.defer = true;
    script.onload = () => resolve();
    script.onerror = () => {
      gsiScriptPromise = null;
      reject(new Error('Không thể tải thư viện Google Sign-In. Vui lòng kiểm tra kết nối mạng.'));
    };
    document.head.appendChild(script);
  });

  return gsiScriptPromise;
}

export async function loginWithGoogleIdToken(idToken: string): Promise<ApiResult<any>> {
  try {
    const res = await fetch('/api/v1/auth/google', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken, deviceInfo: 'web-google' }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return { success: true, data: json.data, message: json.message, statusCode: res.status };
    }
    return {
      success: false,
      message: json?.message || `Đăng nhập bằng Google thất bại (${res.status})`,
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Không thể kết nối máy chủ' };
  }
}

export async function linkGoogleAccountWithIdToken(idToken: string): Promise<ApiResult<any>> {
  try {
    const res = await fetch('/api/v1/auth/google/link', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify({ idToken }),
    });
    const json = await res.json().catch(() => null);
    if (res.ok && json?.data) {
      return {
        success: true,
        data: json.data,
        message: json.message || 'Liên kết tài khoản Google thành công',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể liên kết tài khoản Google',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}

export async function setAccountPassword(payload: {
  newPassword: string;
  confirmPassword: string;
}): Promise<ApiResult<void>> {
  try {
    const res = await fetch('/api/v1/auth/set-password', {
      method: 'POST',
      headers: getJsonAuthHeaders(),
      body: JSON.stringify(payload),
    });
    const json = await res.json().catch(() => null);
    if (res.ok) {
      return {
        success: true,
        message: json?.message || 'Thiết lập mật khẩu thành công',
        statusCode: res.status,
      };
    }
    return {
      success: false,
      message: json?.message || 'Không thể thiết lập mật khẩu',
      statusCode: res.status,
    };
  } catch (err: any) {
    return { success: false, message: err?.message || 'Lỗi kết nối máy chủ' };
  }
}
