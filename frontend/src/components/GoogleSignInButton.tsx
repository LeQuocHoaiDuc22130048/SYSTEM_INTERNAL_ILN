import React, { useEffect, useRef, useState } from 'react';
import { GOOGLE_WEB_CLIENT_ID, loadGoogleIdentityScript } from '../utils/googleAuth';

interface GoogleSignInButtonProps {
  onCredential: (idToken: string) => void | Promise<void>;
  onError?: (message: string) => void;
  text?: 'signin_with' | 'signup_with' | 'continue_with' | 'signin';
  disabled?: boolean;
  width?: number;
  className?: string;
}

export const GoogleSignInButton: React.FC<GoogleSignInButtonProps> = ({
  onCredential,
  onError,
  text = 'continue_with',
  disabled = false,
  width = 340,
  className,
}) => {
  const containerRef = useRef<HTMLDivElement>(null);
  const onCredentialRef = useRef(onCredential);
  const onErrorRef = useRef(onError);
  const [scriptError, setScriptError] = useState<string | null>(null);

  useEffect(() => {
    onCredentialRef.current = onCredential;
    onErrorRef.current = onError;
  }, [onCredential, onError]);

  useEffect(() => {
    if (!GOOGLE_WEB_CLIENT_ID) {
      setScriptError('Chưa cấu hình Google Client ID');
      return;
    }

    let cancelled = false;
    loadGoogleIdentityScript()
      .then(() => {
        if (cancelled || !containerRef.current || !window.google?.accounts?.id) {
          return;
        }
        containerRef.current.innerHTML = '';
        window.google.accounts.id.initialize({
          client_id: GOOGLE_WEB_CLIENT_ID,
          callback: (response) => {
            if (response?.credential) {
              void onCredentialRef.current(response.credential);
            } else {
              onErrorRef.current?.('Không nhận được mã xác thực từ Google.');
            }
          },
          auto_select: false,
          cancel_on_tap_outside: true,
        });
        window.google.accounts.id.renderButton(containerRef.current, {
          type: 'standard',
          theme: 'outline',
          size: 'large',
          text,
          shape: 'rectangular',
          logo_alignment: 'left',
          width: Math.min(width, containerRef.current.offsetWidth || width),
          locale: 'vi',
        });
        setScriptError(null);
      })
      .catch((err: any) => {
        if (!cancelled) {
          const msg = err?.message || 'Không thể tải nút đăng nhập Google';
          setScriptError(msg);
        }
      });

    return () => {
      cancelled = true;
    };
  }, [text, width]);

  if (!GOOGLE_WEB_CLIENT_ID) {
    return null;
  }

  return (
    <div
      className={className}
      style={{
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        width: '100%',
        opacity: disabled ? 0.6 : 1,
        pointerEvents: disabled ? 'none' : 'auto',
      }}
    >
      <div
        ref={containerRef}
        style={{
          width: '100%',
          display: 'flex',
          justifyContent: 'center',
          minHeight: '42px',
        }}
      />
      {scriptError && (
        <span style={{ fontSize: '12px', color: '#dc2626', marginTop: '6px' }}>
          {scriptError}
        </span>
      )}
    </div>
  );
};
