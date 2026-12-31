import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Camera,
  MessageSquare,
  RefreshCw,
  Search,
  Send,
  User,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import {
  getAdminSupportMessages,
  listAdminSupportChats,
  markAdminSupportRead,
  openAdminSupportChatByCustomer,
  sendAdminSupportMedia,
  sendAdminSupportMessage,
  type SupportChatConversation,
  type SupportChatMessage,
} from '../utils/supportChatApi';

interface CustomerSupportChatAdminPanelProps {
  currentUser?: UserInfo | null;
  initialCustomerId?: string | null;
  onClearInitialCustomer?: () => void;
  showToast?: (msg: string) => void;
  onUnreadCountChanged?: (count: number) => void;
}

const formatTime = (iso?: string | null) => {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' }) +
    ' · ' +
    d.toLocaleDateString('vi-VN', { day: '2-digit', month: '2-digit' });
};

export const CustomerSupportChatAdminPanel: React.FC<CustomerSupportChatAdminPanelProps> = ({
  currentUser,
  initialCustomerId,
  onClearInitialCustomer,
  showToast,
  onUnreadCountChanged,
}) => {
  const [conversations, setConversations] = useState<SupportChatConversation[]>([]);
  const [loadingList, setLoadingList] = useState(true);
  const [searchKeyword, setSearchKeyword] = useState('');
  const [selectedId, setSelectedId] = useState<string>('');
  const [messages, setMessages] = useState<SupportChatMessage[]>([]);
  const [loadingMsgs, setLoadingMsgs] = useState(false);
  const [composer, setComposer] = useState('');
  const [sending, setSending] = useState(false);
  const [uploading, setUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const messagesEndRef = useRef<HTMLDivElement>(null);

  const loadConversations = useCallback(async (silent = false) => {
    if (!silent) setLoadingList(true);
    const res = await listAdminSupportChats(searchKeyword);
    if (res.success && res.data) {
      setConversations(res.data);
      if (!searchKeyword.trim()) {
        const totalUnread = res.data.reduce((sum, c) => sum + (c.unreadCount || 0), 0);
        onUnreadCountChanged?.(totalUnread);
      }
      setSelectedId((prev) => {
        if (prev && res.data!.some((c) => c.id === prev)) return prev;
        return res.data![0]?.id || '';
      });
    }
    if (!silent) setLoadingList(false);
  }, [searchKeyword, onUnreadCountChanged]);

  const loadMessages = useCallback(async (conversationId: string, silent = false) => {
    if (!conversationId) return;
    if (!silent) setLoadingMsgs(true);
    const res = await getAdminSupportMessages(conversationId, 60);
    if (res.success && res.data) {
      setMessages(res.data);
      void markAdminSupportRead(conversationId).then(() => {
        setConversations((prev) => {
          let changed = false;
          const next = prev.map((c) => {
            if (c.id === conversationId && c.unreadCount > 0) {
              changed = true;
              return { ...c, unreadCount: 0 };
            }
            return c;
          });
          if (changed && !searchKeyword.trim()) {
            const totalUnread = next.reduce((sum, c) => sum + (c.unreadCount || 0), 0);
            onUnreadCountChanged?.(totalUnread);
          }
          return changed ? next : prev;
        });
      });
    }
    if (!silent) setLoadingMsgs(false);
  }, [searchKeyword, onUnreadCountChanged]);

  useEffect(() => {
    void loadConversations();
  }, [loadConversations]);

  useEffect(() => {
    if (!initialCustomerId) return;
    let active = true;
    void openAdminSupportChatByCustomer(initialCustomerId).then((res) => {
      if (!active) return;
      if (res.success && res.data) {
        const conv = res.data;
        setConversations((prev) => {
          const exists = prev.some((c) => c.id === conv.id);
          return exists ? prev : [conv, ...prev];
        });
        setSelectedId(conv.id);
        void loadMessages(conv.id);
      } else {
        showToast?.(res.message || 'Khách hàng chưa có tài khoản Portal/App để chat trực tiếp');
      }
      onClearInitialCustomer?.();
    });
    return () => {
      active = false;
    };
  }, [initialCustomerId, loadMessages, onClearInitialCustomer, showToast]);

  useEffect(() => {
    if (selectedId) {
      void loadMessages(selectedId);
    } else {
      setMessages([]);
    }
  }, [selectedId, loadMessages]);

  // Auto-poll every 6 seconds while tab is visible
  useEffect(() => {
    const timer = setInterval(() => {
      if (document.hidden) return;
      void loadConversations(true);
      if (selectedId) {
        void loadMessages(selectedId, true);
      }
    }, 6000);
    return () => clearInterval(timer);
  }, [selectedId, loadConversations, loadMessages]);

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages.length, selectedId]);

  const handleSendText = async (e: React.FormEvent) => {
    e.preventDefault();
    const text = composer.trim();
    if (!text || !selectedId || sending) return;
    setSending(true);
    const res = await sendAdminSupportMessage(selectedId, text);
    setSending(false);
    if (res.success && res.data) {
      setComposer('');
      setMessages((prev) => [...prev, res.data!]);
      void loadConversations(true);
    } else {
      showToast?.(res.message || 'Không thể gửi tin nhắn');
    }
  };

  const handleUploadImage = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || !selectedId) return;
    setUploading(true);
    const res = await sendAdminSupportMedia(selectedId, file);
    setUploading(false);
    e.target.value = '';
    if (res.success && res.data) {
      setMessages((prev) => [...prev, res.data!]);
      void loadConversations(true);
    } else {
      showToast?.(res.message || 'Không thể gửi hình ảnh');
    }
  };

  const selectedConv = conversations.find((c) => c.id === selectedId) || null;

  return (
    <div
      style={{
        display: 'grid',
        gridTemplateColumns: 'minmax(260px, 320px) 1fr',
        gap: '16px',
        minHeight: '560px',
        maxHeight: '72vh',
        background: '#ffffff',
        border: '1px solid #e2e8f0',
        borderRadius: '16px',
        overflow: 'hidden',
      }}
    >
      {/* Left pane: Customer support conversations */}
      <div
        style={{
          borderRight: '1px solid #e2e8f0',
          display: 'flex',
          flexDirection: 'column',
          background: '#f8fafc',
        }}
      >
        <div style={{ padding: '12px', borderBottom: '1px solid #e2e8f0' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
            <strong style={{ fontSize: '0.88rem', color: '#0f172a' }}>
              Hội thoại CSKH ({conversations.length})
            </strong>
            <button
              type="button"
              onClick={() => void loadConversations()}
              style={{
                border: '1px solid #cbd5e1',
                background: '#fff',
                borderRadius: '8px',
                padding: '4px 8px',
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
                fontSize: '0.75rem',
              }}
            >
              <RefreshCw size={12} className={loadingList ? 'animate-spin' : ''} />
              Làm mới
            </button>
          </div>
          <div style={{ position: 'relative' }}>
            <Search
              size={14}
              style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: '#94a3b8' }}
            />
            <input
              type="text"
              placeholder="Tìm tên khách hàng..."
              value={searchKeyword}
              onChange={(e) => setSearchKeyword(e.target.value)}
              style={{
                width: '100%',
                padding: '7px 10px 7px 30px',
                borderRadius: '8px',
                border: '1px solid #cbd5e1',
                fontSize: '0.82rem',
                background: '#fff',
              }}
            />
          </div>
        </div>

        <div style={{ flex: 1, overflowY: 'auto' }}>
          {loadingList && conversations.length === 0 ? (
            <div style={{ padding: '24px', textAlign: 'center', color: '#64748b', fontSize: '0.84rem' }}>
              Đang tải danh sách chat...
            </div>
          ) : conversations.length === 0 ? (
            <div style={{ padding: '24px', textAlign: 'center', color: '#64748b', fontSize: '0.84rem' }}>
              Chưa có cuộc trò chuyện hỗ trợ nào.
            </div>
          ) : (
            conversations.map((conv) => {
              const active = conv.id === selectedId;
              return (
                <button
                  key={conv.id}
                  type="button"
                  onClick={() => setSelectedId(conv.id)}
                  style={{
                    width: '100%',
                    textAlign: 'left',
                    padding: '12px 14px',
                    border: 'none',
                    borderBottom: '1px solid #e2e8f0',
                    background: active ? '#eff6ff' : 'transparent',
                    borderLeft: active ? '3px solid #2563eb' : '3px solid transparent',
                    cursor: 'pointer',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '8px' }}>
                    <span style={{ fontWeight: 700, fontSize: '0.85rem', color: '#0f172a', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {conv.name || 'Hỗ trợ khách hàng'}
                    </span>
                    {conv.unreadCount > 0 && (
                      <span
                        style={{
                          background: '#dc2626',
                          color: '#fff',
                          fontSize: '0.7rem',
                          fontWeight: 700,
                          borderRadius: '999px',
                          padding: '1px 7px',
                        }}
                      >
                        {conv.unreadCount}
                      </span>
                    )}
                  </div>
                  <div style={{ fontSize: '0.78rem', color: '#64748b', marginTop: '4px', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    {conv.lastMessageContent || 'Chưa có tin nhắn'}
                  </div>
                </button>
              );
            })
          )}
        </div>
      </div>

      {/* Right pane: Live conversation thread */}
      <div style={{ display: 'flex', flexDirection: 'column', minHeight: 0 }}>
        {!selectedConv ? (
          <div style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', color: '#64748b', gap: '8px' }}>
            <MessageSquare size={32} style={{ opacity: 0.35 }} />
            <p style={{ margin: 0, fontSize: '0.88rem' }}>Chọn một khách hàng bên trái để bắt đầu chat trực tiếp</p>
          </div>
        ) : (
          <>
            <div
              style={{
                padding: '12px 16px',
                borderBottom: '1px solid #e2e8f0',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                background: '#fff',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <div
                  style={{
                    width: '34px',
                    height: '34px',
                    borderRadius: '50%',
                    background: '#dbeafe',
                    color: '#1d4ed8',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <User size={16} />
                </div>
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.92rem', color: '#0f172a' }}>
                    {selectedConv.name}
                  </div>
                  <div style={{ fontSize: '0.74rem', color: '#16a34a' }}>
                    Đồng bộ trực tiếp với App Flutter &amp; Web Portal
                  </div>
                </div>
              </div>
              <button
                type="button"
                onClick={() => void loadMessages(selectedConv.id)}
                style={{
                  border: '1px solid #e2e8f0',
                  background: '#f8fafc',
                  borderRadius: '8px',
                  padding: '6px 10px',
                  fontSize: '0.78rem',
                  cursor: 'pointer',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '5px',
                }}
              >
                <RefreshCw size={13} className={loadingMsgs ? 'animate-spin' : ''} />
                Tải lại
              </button>
            </div>

            <div style={{ flex: 1, overflowY: 'auto', padding: '16px', display: 'flex', flexDirection: 'column', gap: '10px', background: '#f8fafc' }}>
              {loadingMsgs && messages.length === 0 ? (
                <div style={{ textAlign: 'center', color: '#64748b', fontSize: '0.84rem', marginTop: '24px' }}>
                  Đang tải tin nhắn...
                </div>
              ) : messages.length === 0 ? (
                <div style={{ textAlign: 'center', color: '#64748b', fontSize: '0.84rem', marginTop: '24px' }}>
                  Chưa có tin nhắn nào. Nhập nội dung bên dưới để gửi cho khách hàng.
                </div>
              ) : (
                messages.map((m) => {
                  const isMine = currentUser?.id && m.senderId === currentUser.id;
                  return (
                    <div
                      key={m.id}
                      style={{
                        alignSelf: isMine ? 'flex-end' : 'flex-start',
                        maxWidth: '72%',
                        background: isMine ? '#1a6ee5' : '#ffffff',
                        color: isMine ? '#ffffff' : '#0f172a',
                        border: isMine ? 'none' : '1px solid #e2e8f0',
                        borderRadius: '14px',
                        padding: '10px 13px',
                        boxShadow: '0 1px 2px rgba(15, 23, 42, 0.04)',
                      }}
                    >
                      {!isMine && (
                        <div style={{ fontSize: '0.72rem', fontWeight: 700, color: '#2563eb', marginBottom: '4px' }}>
                          {m.senderName || 'Khách hàng'}
                        </div>
                      )}
                      {m.mediaUrl && (
                        <a href={m.mediaUrl} target="_blank" rel="noopener noreferrer" style={{ display: 'block', marginBottom: m.content ? '6px' : 0 }}>
                          <img
                            src={m.mediaUrl}
                            alt="Ảnh đính kèm"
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
              <div ref={messagesEndRef} />
            </div>

            <form
              onSubmit={handleSendText}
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
                onChange={handleUploadImage}
              />
              <button
                type="button"
                disabled={uploading}
                onClick={() => fileInputRef.current?.click()}
                title="Gửi ảnh"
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
                placeholder="Nhập tin nhắn trả lời khách hàng..."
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
          </>
        )}
      </div>
    </div>
  );
};
