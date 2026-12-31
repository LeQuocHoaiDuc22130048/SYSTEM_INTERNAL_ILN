import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Camera,
  CheckCircle,
  ChevronDown,
  ChevronUp,
  FileText,
  Info,
  Mail,
  MessageSquare,
  Package,
  Paperclip,
  Phone,
  RefreshCw,
  Search,
  Send,
  Wrench,
  X,
} from '@/components/icons';
import type { CustomerOrderResponse } from '../../types/customer';
import {
  askCustomerSupportFaq,
  getCustomerSupportConversation,
  getCustomerSupportMessages,
  getPublicSupportChatFaqs,
  markCustomerSupportRead,
  sendCustomerSupportMedia,
  sendCustomerSupportMessage,
  type SupportChatFaqItem,
  type SupportChatMessage,
} from '../../utils/supportChatApi';
import './CustomerSupportChatPortalTab.css';

interface CustomerSupportChatPortalTabProps {
  currentUserId?: string;
  hotlineNumber?: string;
  zaloUrl?: string;
  supportEmail?: string;
  orders?: CustomerOrderResponse[];
  onUnreadCleared?: () => void;
}

const ORDER_TAG_REGEX = /^\[Đơn\s+#([^\]]+)\]\s*/i;
const AUTO_REPLY_PREFIX_REGEX = /^\[Trả lời tự động\]\s*/i;

const DEFAULT_FAQS: SupportChatFaqItem[] = [
  {
    id: 'local-warranty',
    question: 'Thời gian bảo hành linh kiện thay thế là bao lâu?',
    shortLabel: 'Chính sách bảo hành',
    answer:
      'Inverter Like New bảo hành linh kiện thay thế từ 12 đến 24 tháng tùy dòng biến tần và hạng mục sửa chữa. Bạn có thể kiểm tra hạn bảo hành trực tiếp tại mục Sổ bảo hành điện tử.',
    category: 'WARRANTY',
    displayOrder: 1,
    showAsQuickChip: true,
    isActive: true,
  },
  {
    id: 'local-reschedule',
    question: 'Làm sao thay đổi lịch hẹn kỹ thuật viên?',
    shortLabel: 'Đổi giờ hẹn',
    answer:
      'Bạn được hỗ trợ đổi lịch hẹn kỹ thuật viên miễn phí trước giờ hẹn ít nhất 2 tiếng. Vui lòng nhắn mã đơn hàng kèm khung giờ mới mong muốn ngay tại khung chat này.',
    category: 'ORDER',
    displayOrder: 2,
    showAsQuickChip: true,
    isActive: true,
  },
  {
    id: 'local-vat',
    question: 'Hệ thống có hỗ trợ xuất hóa đơn VAT không?',
    shortLabel: 'Xuất hóa đơn VAT',
    answer:
      'Có. Inverter Like New hỗ trợ xuất hóa đơn VAT điện tử trong vòng 24 giờ sau khi hoàn tất thanh toán. Quý khách vui lòng gửi thông tin xuất hóa đơn ngay tại khung chat này.',
    category: 'BILLING',
    displayOrder: 3,
    showAsQuickChip: true,
    isActive: true,
  },
  {
    id: 'local-inspection',
    question: 'Chi phí kiểm tra lỗi tận nơi được tính thế nào?',
    shortLabel: 'Phí kiểm tra lỗi',
    answer:
      'Miễn phí công kiểm tra chẩn đoán lỗi khi khách hàng tiếp tục sửa chữa tại Inverter Like New. Mọi chi phí linh kiện đều được báo giá minh bạch trước khi thực hiện.',
    category: 'BILLING',
    displayOrder: 4,
    showAsQuickChip: false,
    isActive: true,
  },
];

const SYSTEM_SERVICES = [
  {
    title: 'Bảo trì & hiệu chuẩn Inverter',
    desc: 'Vệ sinh tản nhiệt, đo cách điện, cập nhật firmware.',
    prompt: 'Tư vấn giúp tôi về gói Bảo trì & hiệu chuẩn Inverter.',
  },
  {
    title: 'Thay thế linh kiện chính hãng',
    desc: 'Tụ lọc nguồn, IGBT, quạt làm mát bảo hành lên đến 24 tháng.',
    prompt: 'Cho tôi hỏi quy trình và bảng giá thay thế linh kiện chính hãng.',
  },
  {
    title: 'Kiểm tra & chẩn đoán lỗi biến tần',
    desc: 'Kiểm tra lỗi sụt áp, quá nhiệt, quá dòng và đo tải thực tế.',
    prompt: 'Dịch vụ kiểm tra và chẩn đoán lỗi biến tần hoạt động như thế nào?',
  },
];

const formatTime = (iso?: string | null) => {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleTimeString('vi-VN', { hour: '2-digit', minute: '2-digit' });
};

const formatDateShort = (iso?: string | null) => {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  return d.toLocaleDateString('vi-VN', { day: '2-digit', month: '2-digit', year: 'numeric' });
};

const getOrderStatusTone = (status?: string | null): 'success' | 'warning' | 'neutral' => {
  const s = (status || '').toUpperCase();
  if (s === 'IN_PROGRESS' || s === 'REPAIRING' || s === 'COMPLETED' || s === 'DELIVERED') {
    return 'success';
  }
  if (s === 'PENDING' || s === 'WAITING_FOR_CHECK' || s === 'CHECKING') {
    return 'warning';
  }
  return 'neutral';
};

const getOrderTitle = (order: CustomerOrderResponse) => {
  if (order.orderTitle?.trim()) return order.orderTitle.trim();
  if (order.deviceName?.trim()) return order.deviceName.trim();
  if (order.deviceType?.trim()) return order.deviceType.trim();
  return `Đơn sửa chữa #${order.orderCode}`;
};

const getOrderStatusText = (order: CustomerOrderResponse) =>
  order.workflowStepName || order.friendlyStatus || order.statusLabel || order.status || 'Đang xử lý';

const isOrderTerminal = (order: CustomerOrderResponse) => {
  const s = (order.status || '').toUpperCase();
  return s === 'DELIVERED' || s === 'CANCELLED' || s === 'COMPLETED';
};

export const CustomerSupportChatPortalTab: React.FC<CustomerSupportChatPortalTabProps> = ({
  currentUserId,
  hotlineNumber,
  zaloUrl,
  supportEmail,
  orders = [],
  onUnreadCleared,
}) => {
  const [conversationTitle, setConversationTitle] = useState('Trợ lý Hệ thống Inverter Like New');
  const [messages, setMessages] = useState<SupportChatMessage[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [composer, setComposer] = useState('');
  const [sending, setSending] = useState(false);
  const [uploading, setUploading] = useState(false);

  const [orderSearch, setOrderSearch] = useState('');
  const [selectedOrderCode, setSelectedOrderCode] = useState<string | null>(() => {
    const active = orders.find((o) => !isOrderTerminal(o)) ?? orders[0];
    return active?.orderCode ?? null;
  });
  const [hasManuallyDetached, setHasManuallyDetached] = useState(false);
  const [faqPopoverOpen, setFaqPopoverOpen] = useState(false);
  const [rightTab, setRightTab] = useState<'faq' | 'services'>('faq');
  const [faqs, setFaqs] = useState<SupportChatFaqItem[]>(DEFAULT_FAQS);

  const imageInputRef = useRef<HTMLInputElement>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const endRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    let active = true;
    void getPublicSupportChatFaqs().then((res) => {
      if (active && res.success && res.data && res.data.length > 0) {
        setFaqs(res.data);
      }
    });
    return () => {
      active = false;
    };
  }, []);

  const quickChipFaqs = useMemo(() => {
    const pinned = faqs.filter((f) => f.showAsQuickChip);
    return pinned.length > 0 ? pinned : faqs.slice(0, 3);
  }, [faqs]);

  useEffect(() => {
    if (!hasManuallyDetached && !selectedOrderCode && orders.length > 0) {
      const active = orders.find((o) => !isOrderTerminal(o)) ?? orders[0];
      if (active?.orderCode) {
        setSelectedOrderCode(active.orderCode);
      }
    }
  }, [orders, selectedOrderCode, hasManuallyDetached]);

  const selectedOrder = useMemo(
    () => orders.find((o) => o.orderCode === selectedOrderCode) ?? null,
    [orders, selectedOrderCode]
  );

  const filteredOrders = useMemo(() => {
    const q = orderSearch.trim().toLowerCase();
    if (!q) return orders;
    return orders.filter((o) => {
      const title = getOrderTitle(o).toLowerCase();
      return o.orderCode.toLowerCase().includes(q) || title.includes(q);
    });
  }, [orders, orderSearch]);

  const loadChat = useCallback(
    async (silent = false) => {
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
        void markCustomerSupportRead().then(() => onUnreadCleared?.());
      } else if (!silent) {
        setError(msgRes.message || 'Không thể tải tin nhắn');
      }
      if (!silent) setLoading(false);
    },
    [onUnreadCleared]
  );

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

  const sendText = async (textToSend: string, includePinnedOrder = true) => {
    const raw = textToSend.trim();
    if (!raw || sending) return;

    const pinned = includePinnedOrder ? selectedOrder : null;
    const alreadyHasCode =
      pinned != null && raw.toLowerCase().includes(pinned.orderCode.toLowerCase());
    const finalText =
      pinned && !alreadyHasCode ? `[Đơn #${pinned.orderCode}] ${raw}` : raw;

    setSending(true);
    setError(null);
    setFaqPopoverOpen(false);
    const res = await sendCustomerSupportMessage(finalText);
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
    await sendText(composer, true);
  };

  const handleAskPresetFaq = async (faq: SupportChatFaqItem, includePinnedOrder = false) => {
    if (sending) return;
    setSending(true);
    setError(null);
    setFaqPopoverOpen(false);

    const orderCode = includePinnedOrder ? selectedOrder?.orderCode ?? null : null;
    if (!faq.id.startsWith('local-')) {
      const res = await askCustomerSupportFaq(faq.id, orderCode);
      setSending(false);
      if (res.success && res.data) {
        setMessages((prev) => {
          const next = [...prev];
          if (res.data!.customerMessage && !next.some((m) => m.id === res.data!.customerMessage.id)) {
            next.push(res.data!.customerMessage);
          }
          if (res.data!.autoReplyMessage && !next.some((m) => m.id === res.data!.autoReplyMessage!.id)) {
            next.push(res.data!.autoReplyMessage!);
          }
          return next;
        });
        return;
      }
    }

    // Fallback when running offline or against default local items
    const finalQuestion = orderCode ? `[Đơn #${orderCode}] ${faq.question}` : faq.question;
    const msgRes = await sendCustomerSupportMessage(finalQuestion);
    setSending(false);
    if (msgRes.success && msgRes.data) {
      const localReply: SupportChatMessage = {
        id: `auto-reply-${Date.now()}`,
        conversationId: msgRes.data.conversationId,
        senderId: 'support-auto-bot',
        senderName: 'Hỗ trợ Inverter Like New',
        content: `[Trả lời tự động]\n${faq.answer}`,
        messageType: 'TEXT',
        createdAt: new Date().toISOString(),
      };
      setMessages((prev) => [...prev, msgRes.data!, localReply]);
    } else {
      setError(msgRes.message || 'Không thể gửi câu hỏi có sẵn');
    }
  };

  const handleMediaPick = async (
    e: React.ChangeEvent<HTMLInputElement>,
    mediaType: 'IMAGE' | 'FILE'
  ) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploading(true);
    setError(null);
    const caption =
      mediaType === 'FILE'
        ? file.name
        : selectedOrder
        ? `[Đơn #${selectedOrder.orderCode}]`
        : undefined;
    const res = await sendCustomerSupportMedia(file, caption, mediaType);
    setUploading(false);
    e.target.value = '';
    if (res.success && res.data) {
      setMessages((prev) => [...prev, res.data!]);
    } else {
      setError(res.message || 'Không thể tải tệp lên');
    }
  };

  const parseOrderContext = (content?: string | null) => {
    let trimmed = (content || '').trim();
    let isAutoReply = false;
    if (AUTO_REPLY_PREFIX_REGEX.test(trimmed)) {
      isAutoReply = true;
      trimmed = trimmed.replace(AUTO_REPLY_PREFIX_REGEX, '').trim();
    }
    const match = trimmed.match(ORDER_TAG_REGEX);
    if (match) {
      const code = match[1].trim();
      const body = trimmed.slice(match[0].length).trim();
      const matchedOrder = orders.find(
        (o) => o.orderCode.toLowerCase() === code.toLowerCase()
      );
      return { rawCode: code, order: matchedOrder ?? null, body, isAutoReply };
    }
    const upper = trimmed.toUpperCase();
    for (const o of orders) {
      if (o.orderCode.length >= 4 && upper.includes(o.orderCode.toUpperCase())) {
        return { rawCode: o.orderCode, order: o, body: trimmed, isAutoReply };
      }
    }
    return { rawCode: null, order: null, body: trimmed, isAutoReply };
  };

  return (
    <div className="sc-workspace">
      {/* Left Column: Active Orders Selector */}
      <aside className="sc-card sc-aside-left">
        <div className="sc-aside-header">
          <div className="sc-aside-title-group">
            <Package size={18} style={{ color: 'var(--sc-primary)' }} />
            <span>Đơn hàng đang dùng</span>
          </div>
          <span className="sc-count-badge">{orders.length}</span>
        </div>

        <p className="sc-aside-desc">
          Chọn một đơn hàng bên dưới để đính kèm ngữ cảnh và đặt câu hỏi trực tiếp cho hệ thống.
        </p>

        <div className="sc-search-wrap">
          <Search size={15} className="sc-search-icon" />
          <input
            type="search"
            className="sc-search-input"
            placeholder="Tìm mã đơn hoặc dịch vụ..."
            value={orderSearch}
            onChange={(e) => setOrderSearch(e.target.value)}
          />
        </div>

        <div className="sc-order-list">
          {filteredOrders.length === 0 ? (
            <div className="sc-aside-desc" style={{ padding: '18px 8px', textAlign: 'center' }}>
              {orders.length === 0
                ? 'Bạn chưa có đơn hàng nào đang theo dõi.'
                : 'Không tìm thấy đơn hàng phù hợp.'}
            </div>
          ) : (
            filteredOrders.map((order) => {
              const isSelected = selectedOrder?.orderCode === order.orderCode;
              const tone = getOrderStatusTone(order.status);
              const dateLabel =
                formatDateShort(order.expectedDeliveryDate || order.estimatedDone) ||
                formatDateShort(order.receivedDate || order.receivedAt);

              return (
                <button
                  key={order.id}
                  type="button"
                  className={`sc-order-item ${isSelected ? 'is-selected' : ''}`}
                  onClick={() => {
                    setHasManuallyDetached(false);
                    setSelectedOrderCode(order.orderCode);
                  }}
                >
                  <div className="sc-order-item-top">
                    <span className="sc-mono-code">#{order.orderCode}</span>
                    <span className={`sc-status-pill ${tone}`}>
                      {getOrderStatusText(order)}
                    </span>
                  </div>
                  <div className="sc-order-title">{getOrderTitle(order)}</div>
                  <div className="sc-order-meta">
                    {dateLabel ? `Ngày: ${dateLabel}` : 'Đang cập nhật'}
                    {order.devicesCount > 0 ? ` · ${order.devicesCount} thiết bị` : ''}
                  </div>
                  <div className="sc-order-foot">
                    <span>{isSelected ? 'Đang chọn để hỏi' : 'Chọn đơn để hỏi →'}</span>
                    {isSelected && <CheckCircle size={14} />}
                  </div>
                </button>
              );
            })
          )}
        </div>
      </aside>

      {/* Center Column: Chat Workspace */}
      <section className="sc-card sc-chat-main">
        <div className="sc-chat-topbar">
          <div className="sc-chat-agent">
            <div className="sc-agent-avatar">
              <MessageSquare size={18} />
              <span className="sc-online-dot" />
            </div>
            <div style={{ minWidth: 0 }}>
              <h2 className="sc-chat-title">{conversationTitle}</h2>
              <p className="sc-chat-subtitle">
                {selectedOrder
                  ? `Đang hỗ trợ theo đơn #${selectedOrder.orderCode} · ${getOrderTitle(selectedOrder)}`
                  : 'Hỗ trợ chung · Dịch vụ & Câu hỏi thường gặp'}
              </p>
            </div>
          </div>

          <div className="sc-topbar-actions">
            {hotlineNumber && (
              <a
                href={`tel:${hotlineNumber.replace(/\s+/g, '')}`}
                className="sc-topbar-link"
                style={{ background: '#dcfce7', color: '#14532d' }}
              >
                <Phone size={13} />
                {hotlineNumber}
              </a>
            )}
            {zaloUrl && (
              <a
                href={zaloUrl}
                target="_blank"
                rel="noopener noreferrer"
                className="sc-topbar-link"
                style={{ background: '#ebf2ff', color: '#143057' }}
              >
                Zalo
              </a>
            )}
            {supportEmail && (
              <a
                href={`mailto:${supportEmail}`}
                className="sc-topbar-link"
                style={{ background: '#fef3c7', color: '#78350f' }}
              >
                <Mail size={13} />
                Email
              </a>
            )}
            <button
              type="button"
              className="sc-btn-outline"
              onClick={() => void loadChat()}
            >
              <RefreshCw size={14} className={loading ? 'animate-spin' : ''} />
              Làm mới
            </button>
          </div>
        </div>

        {/* Topic Quick Chips */}
        <div className="sc-topic-bar">
          <span className="sc-topic-label">Chủ đề nhanh:</span>
          <button
            type="button"
            className="sc-ice-chip"
            onClick={() =>
              void sendText(
                'Cho tôi xem các gói dịch vụ bảo trì và sửa chữa hiện có của hệ thống.',
                false
              )
            }
          >
            <Wrench size={14} />
            Hỏi về dịch vụ
          </button>
          <button
            type="button"
            className="sc-ice-chip"
            aria-expanded={faqPopoverOpen}
            onClick={() => setFaqPopoverOpen((v) => !v)}
          >
            <Info size={14} />
            Câu hỏi thường gặp
            {faqPopoverOpen ? <ChevronUp size={14} /> : <ChevronDown size={14} />}
          </button>
          <button
            type="button"
            className="sc-ice-chip"
            onClick={() =>
              void sendText('Kiểm tra giúp tôi tiến độ xử lý các đơn hàng hiện tại.', true)
            }
          >
            <Package size={14} />
            Tiến độ đơn hàng
          </button>
        </div>

        {error && (
          <div
            style={{
              padding: '10px 16px',
              background: '#fef2f2',
              color: '#b91c1c',
              fontSize: '0.82rem',
              borderBottom: '1px solid #fecaca',
            }}
          >
            {error}
          </div>
        )}

        {/* Messages Stream */}
        <div className="sc-messages">
          {loading && messages.length === 0 ? (
            <div style={{ textAlign: 'center', color: 'var(--sc-muted)', marginTop: 32, fontSize: '0.86rem' }}>
              Đang tải hội thoại hỗ trợ...
            </div>
          ) : messages.length === 0 ? (
            <div className="sc-msg-row">
              <div className="sc-bot-dot">
                <MessageSquare size={15} />
              </div>
              <div className="sc-msg-col">
                <div className="sc-bubble incoming">
                  Xin chào! Tôi có thể hỗ trợ bạn tra cứu <strong>dịch vụ bảo trì</strong>, giải đáp{' '}
                  <strong>câu hỏi thường gặp</strong> hoặc kiểm tra trực tiếp{' '}
                  <strong>đơn hàng bạn đang sử dụng</strong>. Bạn chỉ cần chọn một đơn ở cột bên trái và đặt câu hỏi.
                </div>
              </div>
            </div>
          ) : (
            messages.map((m) => {
              const isMine = Boolean(currentUserId && m.senderId === currentUserId);
              const parsed = parseOrderContext(m.content);
              const isImage = m.messageType === 'IMAGE' && m.mediaUrl;
              const isFile = m.messageType === 'FILE' && m.mediaUrl;

              return (
                <div key={m.id} className={`sc-msg-row ${isMine ? 'is-mine' : ''}`}>
                  {!isMine && (
                    <div className={`sc-bot-dot ${parsed.order ? 'is-primary' : ''}`}>
                      <MessageSquare size={15} />
                    </div>
                  )}
                  <div className="sc-msg-col">
                    {isMine && parsed.rawCode && (
                      <div className="sc-mentioned-order-chip">
                        <Package size={15} style={{ color: 'var(--sc-primary)', flexShrink: 0 }} />
                        <span className="sc-mono-code is-primary">#{parsed.rawCode}</span>
                        {parsed.order && (
                          <span className={`sc-status-pill ${getOrderStatusTone(parsed.order.status)}`}>
                            {getOrderStatusText(parsed.order)}
                          </span>
                        )}
                      </div>
                    )}

                    <div
                      className={`sc-bubble ${isMine ? 'outgoing' : 'incoming'} ${
                        !isMine && parsed.order ? 'has-card' : ''
                      }`}
                    >
                      {isImage && (
                        <a href={m.mediaUrl!} target="_blank" rel="noopener noreferrer">
                          <img
                            src={m.mediaUrl!}
                            alt="Đính kèm hỗ trợ"
                            style={{
                              maxWidth: '240px',
                              maxHeight: '190px',
                              borderRadius: '10px',
                              display: 'block',
                              marginBottom: parsed.body ? '8px' : 0,
                              objectFit: 'cover',
                            }}
                          />
                        </a>
                      )}
                      {isFile && (
                        <a
                          href={m.mediaUrl!}
                          target="_blank"
                          rel="noopener noreferrer"
                          style={{
                            display: 'inline-flex',
                            alignItems: 'center',
                            gap: '8px',
                            color: isMine ? '#ffffff' : 'var(--sc-primary)',
                            textDecoration: 'underline',
                            fontWeight: 600,
                          }}
                        >
                          <FileText size={16} />
                          <span>{parsed.body || 'Tệp đính kèm'}</span>
                        </a>
                      )}
                      {!isMine && parsed.isAutoReply && (
                        <div className="sc-auto-reply-tag">Trả lời tự động</div>
                      )}
                      {!isFile && parsed.body && (
                        <div style={{ whiteSpace: 'pre-wrap' }}>{parsed.body}</div>
                      )}

                      {!isMine && parsed.order && (
                        <div className="sc-embedded-order-card">
                          <div className="sc-embedded-order-head">
                            <div>
                              <span className="sc-mono-code is-primary">#{parsed.order.orderCode}</span>
                              <div className="sc-order-title">{getOrderTitle(parsed.order)}</div>
                            </div>
                            <span
                              className={`sc-status-pill ${getOrderStatusTone(parsed.order.status)}`}
                            >
                              {getOrderStatusText(parsed.order)}
                            </span>
                          </div>
                          <div className="sc-embedded-order-grid">
                            <div>
                              <div style={{ color: 'var(--sc-muted)' }}>Ngày tiếp nhận</div>
                              <div style={{ fontWeight: 700, color: 'var(--sc-text)' }}>
                                {formatDateShort(parsed.order.receivedDate || parsed.order.receivedAt) || 'Đang cập nhật'}
                              </div>
                            </div>
                            <div>
                              <div style={{ color: 'var(--sc-muted)' }}>Dự kiến hoàn tất</div>
                              <div style={{ fontWeight: 700, color: 'var(--sc-text)' }}>
                                {formatDateShort(parsed.order.expectedDeliveryDate || parsed.order.estimatedDone) || 'Đang cập nhật'}
                              </div>
                            </div>
                          </div>
                        </div>
                      )}
                    </div>
                    <span className="sc-msg-time">{formatTime(m.createdAt)}</span>
                  </div>
                </div>
              );
            })
          )}
          <div ref={endRef} />
        </div>

        {/* Composer Area */}
        <div className="sc-composer-wrap">
          {faqPopoverOpen && (
            <div className="sc-faq-popover">
              <div className="sc-faq-popover-head">
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                  <Info size={16} style={{ color: 'var(--sc-primary)' }} />
                  Danh sách câu hỏi thường gặp
                </span>
                <button
                  type="button"
                  className="sc-icon-btn"
                  aria-label="Đóng danh sách câu hỏi thường gặp"
                  onClick={() => setFaqPopoverOpen(false)}
                >
                  <X size={15} />
                </button>
              </div>
              <div className="sc-faq-popover-grid">
                {faqs.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    className="sc-faq-popover-item"
                    onClick={() => void handleAskPresetFaq(item, false)}
                  >
                    <span className="sc-faq-q">{item.question}</span>
                    <span className="sc-faq-a">
                      {item.answer.length > 90
                        ? `${item.answer.slice(0, 90).trim()}…`
                        : item.answer}
                    </span>
                  </button>
                ))}
              </div>
            </div>
          )}

          {selectedOrder && (
            <div className="sc-pinned-bar">
              <div className="sc-pinned-left">
                <Package size={16} style={{ color: 'var(--sc-primary)', flexShrink: 0 }} />
                <span className="sc-mono-code is-primary">#{selectedOrder.orderCode}</span>
                <span className="sc-pinned-title">{getOrderTitle(selectedOrder)}</span>
                <span className={`sc-status-pill ${getOrderStatusTone(selectedOrder.status)}`}>
                  {getOrderStatusText(selectedOrder)}
                </span>
              </div>
              <button
                type="button"
                className="sc-detach-btn"
                onClick={() => {
                  setHasManuallyDetached(true);
                  setSelectedOrderCode(null);
                }}
              >
                <X size={14} />
                Bỏ ghim
              </button>
            </div>
          )}

          <div className="sc-suggestions">
            <button
              type="button"
              className="sc-suggestion-chip is-faq"
              onClick={() => setFaqPopoverOpen((v) => !v)}
            >
              <Info size={14} />
              Câu hỏi thường gặp
            </button>
            {quickChipFaqs.map((faq) => (
              <button
                key={faq.id}
                type="button"
                className="sc-suggestion-chip"
                onClick={() => void handleAskPresetFaq(faq, false)}
              >
                {faq.shortLabel || faq.question}
              </button>
            ))}
          </div>

          <form className="sc-input-form" onSubmit={handleSubmit}>
            <input
              ref={imageInputRef}
              type="file"
              accept="image/*"
              style={{ display: 'none' }}
              onChange={(e) => void handleMediaPick(e, 'IMAGE')}
            />
            <input
              ref={fileInputRef}
              type="file"
              accept=".pdf,.doc,.docx,.xls,.xlsx,.txt,image/*"
              style={{ display: 'none' }}
              onChange={(e) => void handleMediaPick(e, 'FILE')}
            />
            <button
              type="button"
              className="sc-icon-btn"
              title="Đính kèm tệp tài liệu"
              disabled={uploading}
              onClick={() => fileInputRef.current?.click()}
            >
              <Paperclip size={18} />
            </button>
            <button
              type="button"
              className="sc-icon-btn"
              title="Gửi hình ảnh"
              disabled={uploading}
              onClick={() => imageInputRef.current?.click()}
            >
              <Camera size={18} />
            </button>
            <input
              type="text"
              className="sc-text-input"
              value={composer}
              onChange={(e) => setComposer(e.target.value)}
              placeholder={
                selectedOrder
                  ? `Nhập câu hỏi về dịch vụ, FAQ hoặc đơn #${selectedOrder.orderCode}...`
                  : 'Nhập câu hỏi về dịch vụ, FAQ hoặc chọn đơn bên trái...'
              }
            />
            <button
              type="submit"
              className="sc-send-btn"
              aria-label="Gửi câu hỏi"
              disabled={sending || uploading || !composer.trim()}
            >
              <Send size={17} />
            </button>
          </form>
        </div>
      </section>

      {/* Right Column: FAQ & System Services */}
      <aside className="sc-card sc-aside-right">
        <div className="sc-tab-switcher">
          <button
            type="button"
            className={`sc-tab-btn ${rightTab === 'faq' ? 'is-active' : ''}`}
            onClick={() => setRightTab('faq')}
          >
            Câu hỏi thường gặp
          </button>
          <button
            type="button"
            className={`sc-tab-btn ${rightTab === 'services' ? 'is-active' : ''}`}
            onClick={() => setRightTab('services')}
          >
            Dịch vụ hệ thống
          </button>
        </div>

        {rightTab === 'faq' ? (
          <div className="sc-panel-list">
            <p className="sc-aside-desc">
              Bấm vào câu hỏi để xem ngay câu trả lời có sẵn trong khung trò chuyện:
            </p>
            {faqs.map((item) => (
              <button
                key={item.id}
                type="button"
                className="sc-faq-card"
                onClick={() => void handleAskPresetFaq(item, false)}
              >
                <span className="sc-faq-q">{item.question}</span>
                <span className="sc-faq-a">
                  {item.answer.length > 96
                    ? `${item.answer.slice(0, 96).trim()}…`
                    : item.answer}
                </span>
              </button>
            ))}
          </div>
        ) : (
          <div className="sc-panel-list">
            <p className="sc-aside-desc">
              Các dịch vụ kỹ thuật nổi bật trên hệ thống:
            </p>
            {SYSTEM_SERVICES.map((svc) => (
              <article key={svc.title} className="sc-service-card">
                <div className="sc-order-title">{svc.title}</div>
                <div className="sc-faq-a">{svc.desc}</div>
                <button
                  type="button"
                  className="sc-service-ask"
                  onClick={() => void sendText(svc.prompt, false)}
                >
                  Hỏi về dịch vụ này →
                </button>
              </article>
            ))}
          </div>
        )}
      </aside>
    </div>
  );
};
