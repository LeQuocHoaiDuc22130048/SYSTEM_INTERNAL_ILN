import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Camera,
  Mail,
  MessageSquare,
  Phone,
  RefreshCw,
  Send,
} from '@/components/icons';
import {
  getCustomerSupportConversation,
  getCustomerSupportMessages,
  markCustomerSupportRead,
  sendCustomerSupportMedia,
  sendCustomerSupportMessage,
  type SupportChatMessage,
} from '../../utils/supportChatApi';

interface CustomerSupportChatPortalTabProps {
  currentUserId?: string;
  hotlineNumber?: string;
  zaloUrl?: string;
  supportEmail?: string;
}

const QUICK_PROMPTS = [
  'Tôi muốn hỏi tiến độ đơn sửa chữa',
  'Tôi cần tư vấn lỗi thiết bị',
  'Tôi cần hỗ trợ báo giá & thanh toán',
];

const formatTime = (iso?: string | null) => {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return (
    d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' }) +
    ' · ' +
    d.toLocaleDateString('vi-VN', { day: '2-digit', month: '2-digit' })
  );
};

export const CustomerSupportChatPortalTab: React.FC<CustomerSupportChatPortalTabProps> = ({
  currentUserId,
  hotlineNumber,
  zaloUrl,
  supportEmail,
}) => {
  const [conversationTitle, setConversationTitle] = useState('Hỗ trợ kỹ thuật & CSKH');
  const [messages, setMessages] = useState<SupportChatMessage[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [composer, setComposer] = useState('');
  const [sending, setSending] = useState(false);
  const [uploading, setUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const endRef = useRef<HTMLDivElement>(null);

  const loadChat = useCallback(async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setError(null);
    }
    const convRes = await getCustomerSupportConversation();
    if (!convRes.success) {
      if (!silent) {
        setError(convRes.message || 'Không thể kết nối phòng chat hỗ trợ');
        setLoading(false);
      }
      return;
    }
    if (convRes.data?.name) {
      setConversationTitle(convRes.data.name);
    }
    const msgRes = await getCustomerSupportMessages(50);
    if (msgRes.success && msgRes.data) {
      setMessages(msgRes.data);
      void markCustomerSupportRead();
    } else if (!silent) {
      setError(msgRes.message || 'Không thể tải tin nhắn');
    }
    if (!silent) setLoading(false);
  }, []);

  useEffect(() => {
    void loadChat();
  }, [loadChat]);

  useEffect(() => {
    const timer = setInterval(() => {
      if (!document.hidden) {
        void loadChat(true);
      }
    }, 6000);
    return () => clearInterval(timer);
  }, [loadChat]);

  useEffect(() => {
    endRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages.length]);

  const sendText = async (textToSend: string) => {
    const text = textToSend.trim();
    if (!text || sending) return;
    setSending(true);
    setError(null);
    const res = await sendCustomerSupportMessage(text);
    setSending(false);
    if (res.success && res.data) {
      setComposer('');
      setMessages((prev) => [...prev, res.data!]);
    } else {
      setError(res.message || 'Không thể gửi tin nhắn');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    await sendText(composer);
  };

  const handleImagePick = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploading(true);
    setError(null);
    const res = await sendCustomerSupportMedia(file);
    setUploading(false);
    e.target.value = '';
    if (res.success && res.data) {
      setMessages((prev) => [...prev, res.data!]);
    } else {
      setError(res.message || 'Không thể gửi hình ảnh');
    }
  };

  return (
    <div
      style={{
        background: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '16px',
        overflow: 'hidden',
        display: 'flex',
        flexDirection: 'column',
        minHeight: '540px',
        maxHeight: '72vh',
      }}
    >
      {/* Header + Quick omnichannel shortcuts */}
      <div
        style={{
          padding: '14px 18px',
          borderBottom: '1px solid #e2e8f0',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '12px',
          flexWrap: 'wrap',
          background: '#f8fafc',
        }}
      >
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontWeight: 800, color: '#0f172a', fontSize: '0.96rem' }}>
            <MessageSquare size={18} style={{ color: '#1a6ee5' }} />
            <span>{conversationTitle}</span>
          </div>
          <div style={{ fontSize: '0.78rem', color: '#64748b', marginTop: '2px' }}>
            Trao đổi trực tiếp với đội ngũ kỹ thuật &amp; CSKH (đồng bộ với ứng dụng di động)
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
          {zaloUrl && (
            <a
              href={zaloUrl}
              target="_blank"
              rel="noopener noreferrer"
              style={{
                textDecoration: 'none',
                padding: '6px 12px',
                borderRadius: '999px',
                background: '#e0f2fe',
                color: '#0369a1',
                fontSize: '0.78rem',
                fontWeight: 700,
              }}
            >
              Chat qua Zalo
            </a>
          )}
          {supportEmail && (
            <a
              href={`mailto:${supportEmail}`}
              style={{
                textDecoration: 'none',
                padding: '6px 12px',
                borderRadius: '999px',
                background: '#fef3c7',
                color: '#92400e',
                fontSize: '0.78rem',
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
              }}
            >
              <Mail size={13} />
              Gửi Email
            </a>
          )}
          {hotlineNumber && (
            <a
              href={`tel:${hotlineNumber.replace(/\s+/g, '')}`}
              style={{
                textDecoration: 'none',
                padding: '6px 12px',
                borderRadius: '999px',
                background: '#dcfce7',
                color: '#166534',
                fontSize: '0.78rem',
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
              }}
            >
              <Phone size={13} />
              {hotlineNumber}
            </a>
          )}
          <button
            type="button"
            onClick={() => void loadChat()}
            style={{
              border: '1px solid #cbd5e1',
              background: '#fff',
              borderRadius: '8px',
              padding: '6px 10px',
              fontSize: '0.76rem',
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '4px',
            }}
          >
            <RefreshCw size={13} className={loading ? 'animate-spin' : ''} />
            Làm mới
          </button>
        </div>
      </div>

      {error && (
        <div style={{ padding: '10px 16px', background: '#fef2f2', color: '#b91c1c', fontSize: '0.82rem', borderBottom: '1px solid #fecaca' }}>
          {error}
        </div>
      )}

      {/* Messages area */}
      <div style={{ flex: 1, overflowY: 'auto', padding: '16px', display: 'flex', flexDirection: 'column', gap: '10px', background: '#f8fafc' }}>
        {loading && messages.length === 0 ? (
          <div style={{ textAlign: 'center', color: '#64748b', marginTop: '32px', fontSize: '0.86rem' }}>
            Đang tải hội thoại hỗ trợ...
          </div>
        ) : messages.length === 0 ? (
          <div style={{ textAlign: 'center', color: '#64748b', marginTop: '28px' }}>
            <MessageSquare size={32} style={{ opacity: 0.35, marginBottom: '8px' }} />
            <p style={{ margin: '0 0 12px', fontSize: '0.88rem' }}>
              Chào Quý khách! Hãy chọn câu hỏi nhanh hoặc nhập nội dung bên dưới để trò chuyện trực tiếp với kỹ sư.
            </p>
            <div style={{ display: 'flex', gap: '8px', justifyContent: 'center', flexWrap: 'wrap' }}>
              {QUICK_PROMPTS.map((q) => (
                <button
                  key={q}
                  type="button"
                  onClick={() => void sendText(q)}
                  style={{
                    border: '1px solid #bfdbfe',
                    background: '#eff6ff',
                    color: '#1d4ed8',
                    borderRadius: '999px',
                    padding: '6px 12px',
                    fontSize: '0.8rem',
                    fontWeight: 600,
                    cursor: 'pointer',
                  }}
                >
                  {q}
                </button>
              ))}
            </div>
          </div>
        ) : (
          messages.map((m) => {
            const isMine = currentUserId && m.senderId === currentUserId;
            return (
              <div
                key={m.id}
                style={{
                  alignSelf: isMine ? 'flex-end' : 'flex-start',
                  maxWidth: '75%',
                  background: isMine ? '#1a6ee5' : '#ffffff',
                  color: isMine ? '#ffffff' : '#0f172a',
                  border: isMine ? 'none' : '1px solid #e2e8f0',
                  borderRadius: '14px',
                  padding: '10px 14px',
                }}
              >
                {!isMine && (
                  <div style={{ fontSize: '0.73rem', fontWeight: 700, color: '#1a6ee5', marginBottom: '4px' }}>
                    {m.senderName || 'CSKH / Kỹ thuật LikeNew'}
                  </div>
                )}
                {m.mediaUrl && (
                  <a href={m.mediaUrl} target="_blank" rel="noopener noreferrer" style={{ display: 'block', marginBottom: m.content ? '6px' : 0 }}>
                    <img
                      src={m.mediaUrl}
                      alt="Hình ảnh"
                      style={{ maxWidth: '240px', maxHeight: '220px', borderRadius: '8px', objectFit: 'cover' }}
                    />
                  </a>
                )}
                {m.content && (
                  <div style={{ fontSize: '0.86rem', whiteSpace: 'pre-wrap', lineHeight: 1.45 }}>
                    {m.content}
                  </div>
                )}
                <div style={{ fontSize: '0.68rem', opacity: 0.72, marginTop: '4px', textAlign: 'right' }}>
                  {formatTime(m.createdAt)}
                </div>
              </div>
            );
          })
        )}
        <div ref={endRef} />
      </div>

      {/* Composer */}
      <form
        onSubmit={handleSubmit}
        style={{
          padding: '12px 14px',
          borderTop: '1px solid #e2e8f0',
          background: '#ffffff',
          display: 'flex',
          alignItems: 'center',
          gap: '8px',
        }}
      >
        <input
          type="file"
          ref={fileInputRef}
          accept="image/*"
          style={{ display: 'none' }}
          onChange={handleImagePick}
        />
        <button
          type="button"
          disabled={uploading}
          onClick={() => fileInputRef.current?.click()}
          title="Gửi ảnh lỗi thiết bị"
          style={{
            border: '1px solid #cbd5e1',
            background: '#f8fafc',
            borderRadius: '10px',
            padding: '9px',
            cursor: 'pointer',
            color: '#475569',
          }}
        >
          <Camera size={17} />
        </button>
        <input
          type="text"
          placeholder="Nhập tin nhắn cần hỗ trợ..."
          value={composer}
          onChange={(e) => setComposer(e.target.value)}
          disabled={sending}
          style={{
            flex: 1,
            padding: '10px 14px',
            borderRadius: '10px',
            border: '1px solid #cbd5e1',
            fontSize: '0.86rem',
          }}
        />
        <button
          type="submit"
          disabled={sending || !composer.trim()}
          style={{
            border: 'none',
            background: '#1a6ee5',
            color: '#ffffff',
            borderRadius: '10px',
            padding: '10px 16px',
            fontWeight: 700,
            fontSize: '0.84rem',
            cursor: sending || !composer.trim() ? 'not-allowed' : 'pointer',
            opacity: sending || !composer.trim() ? 0.6 : 1,
            display: 'inline-flex',
            alignItems: 'center',
            gap: '6px',
          }}
        >
          <Send size={15} />
          Gửi
        </button>
      </form>
    </div>
  );
};
