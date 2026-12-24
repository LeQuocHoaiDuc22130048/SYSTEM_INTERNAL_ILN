import React, { useState, useEffect, useCallback, useRef } from 'react';
import {
  MessageSquarePlus,
  MessageSquare,
  Mail,
  History,
  Star,
  ShieldAlert,
  Lightbulb,
  Send,
  AlertTriangle,
  Upload,
  X,
  CheckCircle2,
  Clock,
  RefreshCw,
  UserCheck,
} from '@/components/icons';
import type { CustomerOrderResponse } from '../../types/customer';
import type { CustomerFeedback, FeedbackChannel, FeedbackType } from '../../types/customerFeedback';
import {
  getMyPortalFeedbacks,
  createPortalFeedback,
  uploadPortalFeedbackImage,
} from '../../utils/portalApi';
import './CustomerFeedbackPortalTab.css';

interface CustomerFeedbackPortalTabProps {
  orders: CustomerOrderResponse[];
  initialOrderCode?: string | null;
  initialViewMode?: 'CREATE' | 'HISTORY';
  customerEmail?: string | null;
  customerPhone?: string | null;
  supportZaloUrl?: string | null;
  supportEmail?: string | null;
  onOpenDirectChat?: () => void;
  onPreviewImage?: (url: string, caption?: string) => void;
}

const PRESET_TAGS: Record<FeedbackType, string[]> = {
  SERVICE_QUALITY: [
    'Sửa chữa nhanh đúng hẹn',
    'Kỹ sư tư vấn nhiệt tình',
    'Thiết bị vận hành ổn định',
    'Chi phí hợp lý, minh bạch',
    'Đóng gói bàn giao cẩn thận',
  ],
  WARRANTY_ISSUE: [
    'Thiết bị báo lỗi lại',
    'Cần hỗ trợ cài đặt thông số',
    'Dây chuyền đang dừng khẩn',
    ' Tiếng ồn / nhiệt độ bất thường',
  ],
  SUGGESTION: [
    'Cải thiện tốc độ báo giá',
    'Bổ sung hình ảnh nghiệm thu',
    'Hỗ trợ giao nhận tận nơi',
    'Góp ý cổng thông tin Portal',
  ],
};

export const CustomerFeedbackPortalTab: React.FC<CustomerFeedbackPortalTabProps> = ({
  orders,
  initialOrderCode,
  initialViewMode = 'CREATE',
  customerEmail,
  customerPhone,
  supportZaloUrl,
  supportEmail,
  onOpenDirectChat,
  onPreviewImage,
}) => {
  const [viewMode, setViewMode] = useState<'CREATE' | 'HISTORY'>(initialViewMode);
  const [feedbacks, setFeedbacks] = useState<CustomerFeedback[]>([]);
  const [loadingHistory, setLoadingHistory] = useState(false);

  // Form state
  const [feedbackType, setFeedbackType] = useState<FeedbackType>(
    initialOrderCode ? 'WARRANTY_ISSUE' : 'SERVICE_QUALITY'
  );
  const [selectedOrderCode, setSelectedOrderCode] = useState<string>(initialOrderCode || '');
  const [rating, setRating] = useState<number>(5);
  const [selectedTags, setSelectedTags] = useState<string[]>([]);
  const [content, setContent] = useState<string>('');
  const [preferredChannel, setPreferredChannel] = useState<FeedbackChannel>('IN_APP_CHAT');
  const [contactEmail, setContactEmail] = useState<string>(customerEmail || '');
  const [contactPhone, setContactPhone] = useState<string>(customerPhone || '');
  const [isUrgent, setIsUrgent] = useState<boolean>(false);

  useEffect(() => {
    if (customerEmail && !contactEmail) setContactEmail(customerEmail);
    if (customerPhone && !contactPhone) setContactPhone(customerPhone);
  }, [customerEmail, customerPhone, contactEmail, contactPhone]);
  const [uploadedImages, setUploadedImages] = useState<string[]>([]);
  const [uploadingImg, setUploadingImg] = useState<boolean>(false);
  const [submitting, setSubmitting] = useState<boolean>(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (initialOrderCode) {
      setSelectedOrderCode(initialOrderCode);
      setViewMode('CREATE');
    }
  }, [initialOrderCode]);

  useEffect(() => {
    setViewMode(initialViewMode);
  }, [initialViewMode]);

  const loadHistory = useCallback(async () => {
    setLoadingHistory(true);
    const res = await getMyPortalFeedbacks({ size: 50 });
    if (res.success && res.data) {
      setFeedbacks(res.data.content);
    }
    setLoadingHistory(false);
  }, []);

  useEffect(() => {
    void loadHistory();
  }, [loadHistory]);

  const toggleTag = (tag: string) => {
    const clean = tag.trim();
    setSelectedTags((prev) =>
      prev.includes(clean) ? prev.filter((t) => t !== clean) : [...prev, clean]
    );
  };

  const handleImagePick = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || []);
    if (files.length === 0) return;
    if (uploadedImages.length + files.length > 4) {
      setErrorMsg('Tối đa 4 ảnh đính kèm cho mỗi phản hồi.');
      return;
    }
    setErrorMsg(null);
    setUploadingImg(true);
    const newUrls: string[] = [];
    for (const file of files) {
      if (file.size > 10 * 1024 * 1024) {
        setErrorMsg(`Ảnh "${file.name}" vượt quá 10MB.`);
        continue;
      }
      const res = await uploadPortalFeedbackImage(file);
      if (res.success && res.data?.imageUrl) {
        newUrls.push(res.data.imageUrl);
      } else {
        setErrorMsg(res.message || 'Không thể tải ảnh lên.');
      }
    }
    if (newUrls.length > 0) {
      setUploadedImages((prev) => [...prev, ...newUrls]);
    }
    setUploadingImg(false);
    if (fileInputRef.current) fileInputRef.current.value = '';
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = content.trim();
    if (!trimmed && selectedTags.length === 0) {
      setErrorMsg('Vui lòng chọn ít nhất một thẻ đánh giá nhanh hoặc nhập nội dung chi tiết.');
      return;
    }

    setErrorMsg(null);
    setSuccessMsg(null);
    setSubmitting(true);

    const matchedOrder = orders.find((o) => o.orderCode === selectedOrderCode);
    const typeName =
      feedbackType === 'WARRANTY_ISSUE'
        ? 'Khiếu nại / Bảo hành'
        : feedbackType === 'SUGGESTION'
        ? 'Đóng góp ý kiến'
        : 'Đánh giá chất lượng';

    const finalContent = trimmed || selectedTags.join(', ');
    if (preferredChannel === 'EMAIL' && !contactEmail.trim()) {
      setErrorMsg('Vui lòng nhập địa chỉ Email để nhận phản hồi qua Email.');
      setSubmitting(false);
      return;
    }
    if (preferredChannel === 'ZALO' && !contactPhone.trim()) {
      setErrorMsg('Vui lòng nhập số điện thoại Zalo để nhận phản hồi qua Zalo.');
      setSubmitting(false);
      return;
    }

    const res = await createPortalFeedback({
      orderCode: selectedOrderCode || 'Ý kiến chung',
      deviceModel: matchedOrder?.deviceName || matchedOrder?.deviceType || null,
      rating: feedbackType === 'SUGGESTION' ? 5 : rating,
      type: feedbackType,
      typeName,
      tags: selectedTags,
      content: finalContent,
      images: uploadedImages,
      isUrgent: feedbackType === 'WARRANTY_ISSUE' ? isUrgent : false,
      preferredChannel,
      contactEmail: contactEmail.trim() || undefined,
      contactPhone: contactPhone.trim() || undefined,
    });

    setSubmitting(false);
    if (res.success) {
      setSuccessMsg('Đã gửi phản hồi thành công! Bộ phận Kỹ thuật & CSKH sẽ tiếp nhận và phản hồi sớm nhất.');
      setContent('');
      setSelectedTags([]);
      setUploadedImages([]);
      setIsUrgent(false);
      await loadHistory();
      setTimeout(() => {
        setViewMode('HISTORY');
        setSuccessMsg(null);
      }, 1200);
    } else {
      setErrorMsg(res.message || 'Có lỗi xảy ra khi gửi phản hồi.');
    }
  };

  const renderStatusPill = (status: string, statusName?: string) => {
    const st = (status || 'PENDING').toUpperCase();
    if (st === 'RESOLVED') {
      return (
        <span className="cfb-status-pill resolved">
          <CheckCircle2 size={13} />
          {statusName || 'Đã giải quyết'}
        </span>
      );
    }
    if (st === 'IN_PROGRESS') {
      return (
        <span className="cfb-status-pill progress">
          <Clock size={13} />
          {statusName || 'Đang xử lý'}
        </span>
      );
    }
    return (
      <span className="cfb-status-pill pending">
        <Clock size={13} />
        {statusName || 'Chờ tiếp nhận'}
      </span>
    );
  };

  return (
    <div className="cfb-container">
      {/* Quick direct support channel bar */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: '10px',
          flexWrap: 'wrap',
          padding: '12px 16px',
          marginBottom: '14px',
          borderRadius: '14px',
          background: '#f8fafc',
          border: '1px solid #e2e8f0',
        }}
      >
        <span style={{ fontSize: '0.84rem', fontWeight: 700, color: '#1e293b' }}>
          Cần trao đổi nhanh với CSKH / Kỹ thuật?
        </span>
        <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
          {onOpenDirectChat && (
            <button
              type="button"
              onClick={onOpenDirectChat}
              style={{
                border: 'none',
                background: '#1a6ee5',
                color: '#fff',
                borderRadius: '999px',
                padding: '6px 14px',
                fontSize: '0.8rem',
                fontWeight: 700,
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '5px',
              }}
            >
              <MessageSquare size={14} />
              Chat trực tiếp ngay
            </button>
          )}
          {supportZaloUrl && (
            <a
              href={supportZaloUrl}
              target="_blank"
              rel="noopener noreferrer"
              style={{
                textDecoration: 'none',
                background: '#e0f2fe',
                color: '#0369a1',
                borderRadius: '999px',
                padding: '6px 14px',
                fontSize: '0.8rem',
                fontWeight: 700,
              }}
            >
              Nhắn qua Zalo
            </a>
          )}
          {supportEmail && (
            <a
              href={`mailto:${supportEmail}`}
              style={{
                textDecoration: 'none',
                background: '#fef3c7',
                color: '#92400e',
                borderRadius: '999px',
                padding: '6px 14px',
                fontSize: '0.8rem',
                fontWeight: 700,
                display: 'inline-flex',
                alignItems: 'center',
                gap: '5px',
              }}
            >
              <Mail size={14} />
              Gửi Email hỗ trợ
            </a>
          )}
        </div>
      </div>

      {/* Sub-navigation switcher */}
      <div className="cfb-mode-bar">
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'CREATE' ? 'active' : ''}`}
          onClick={() => setViewMode('CREATE')}
        >
          <MessageSquarePlus size={16} />
          <span>Gửi đánh giá / Yêu cầu bảo hành</span>
        </button>
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'HISTORY' ? 'active' : ''}`}
          onClick={() => setViewMode('HISTORY')}
        >
          <History size={16} />
          <span>Lịch sử phản hồi ({feedbacks.length})</span>
        </button>
      </div>

      {viewMode === 'CREATE' ? (
        <form className="cfb-card" onSubmit={handleSubmit}>
          <div className="cfb-card-header">
            <h3>Chăm sóc Khách hàng & Hỗ trợ Bảo hành</h3>
            <p>
              Mọi đánh giá hoặc thông báo sự cố bảo hành đều được chuyển trực tiếp tới Ban Quản lý Kỹ thuật.
            </p>
          </div>

          {errorMsg && (
            <div className="cfb-alert error" role="alert">
              <AlertTriangle size={16} />
              <span>{errorMsg}</span>
            </div>
          )}

          {successMsg && (
            <div className="cfb-alert success" role="status">
              <CheckCircle2 size={16} />
              <span>{successMsg}</span>
            </div>
          )}

          {/* 1. Loại phản hồi */}
          <div className="cfb-section">
            <label className="cfb-label">1. Chọn phân loại yêu cầu</label>
            <div className="cfb-type-grid">
              <button
                type="button"
                className={`cfb-type-card type-quality ${feedbackType === 'SERVICE_QUALITY' ? 'active quality' : ''}`}
                onClick={() => {
                  setFeedbackType('SERVICE_QUALITY');
                  setSelectedTags([]);
                }}
              >
                <Star size={18} className="cfb-type-icon" />
                <strong>Đánh giá dịch vụ</strong>
                <span>Chất lượng sửa chữa & phục vụ</span>
              </button>

              <button
                type="button"
                className={`cfb-type-card type-warranty ${feedbackType === 'WARRANTY_ISSUE' ? 'active warranty' : ''}`}
                onClick={() => {
                  setFeedbackType('WARRANTY_ISSUE');
                  setSelectedTags([]);
                }}
              >
                <ShieldAlert size={18} className="cfb-type-icon" />
                <strong>Báo lỗi / Bảo hành</strong>
                <span>Sự cố sau sửa chữa, hỗ trợ gấp</span>
              </button>

              <button
                type="button"
                className={`cfb-type-card type-suggestion ${feedbackType === 'SUGGESTION' ? 'active suggestion' : ''}`}
                onClick={() => {
                  setFeedbackType('SUGGESTION');
                  setSelectedTags([]);
                }}
              >
                <Lightbulb size={18} className="cfb-type-icon" />
                <strong>Đóng góp ý kiến</strong>
                <span>Đề xuất cải tiến dịch vụ</span>
              </button>
            </div>
          </div>

          {/* 2. Chọn đơn hàng liên quan */}
          <div className="cfb-section">
            <label className="cfb-label" htmlFor="cfb-order-select">
              2. Đơn sửa chữa liên quan (tùy chọn)
            </label>
            <select
              id="cfb-order-select"
              className="cfb-select"
              value={selectedOrderCode}
              onChange={(e) => setSelectedOrderCode(e.target.value)}
            >
              <option value="">— Ý kiến chung (không gắn đơn cụ thể) —</option>
              {orders.map((ord) => (
                <option key={ord.id} value={ord.orderCode}>
                  {ord.orderCode} — {ord.deviceName || ord.orderTitle || 'Thiết bị'}
                  {ord.serialNumber ? ` (SN: ${ord.serialNumber})` : ''}
                </option>
              ))}
            </select>
          </div>

          {/* 3. Đánh giá sao */}
          {feedbackType !== 'SUGGESTION' && (
            <div className="cfb-section">
              <label className="cfb-label">3. Mức độ hài lòng</label>
              <div className="cfb-stars-row">
                {[1, 2, 3, 4, 5].map((s) => (
                  <button
                    key={s}
                    type="button"
                    className={`cfb-star-btn ${s <= rating ? 'filled' : ''}`}
                    onClick={() => setRating(s)}
                    aria-label={`${s} sao`}
                  >
                    <Star size={26} fill={s <= rating ? '#f59e0b' : 'none'} />
                  </button>
                ))}
                <span className="cfb-rating-caption">
                  {rating === 5
                    ? 'Rất hài lòng (5/5)'
                    : rating === 4
                    ? 'Hài lòng (4/5)'
                    : rating === 3
                    ? 'Bình thường (3/5)'
                    : rating === 2
                    ? 'Chưa tốt (2/5)'
                    : 'Cần khắc phục ngay (1/5)'}
                </span>
              </div>
            </div>
          )}

          {/* 4. Thẻ chọn nhanh */}
          <div className="cfb-section">
            <label className="cfb-label">Chọn nhanh nội dung</label>
            <div className="cfb-tags-wrap">
              {PRESET_TAGS[feedbackType].map((tag) => {
                const clean = tag.trim();
                const active = selectedTags.includes(clean);
                return (
                  <button
                    key={clean}
                    type="button"
                    className={`cfb-tag-chip ${active ? 'active' : ''}`}
                    onClick={() => toggleTag(clean)}
                  >
                    {clean}
                  </button>
                );
              })}
            </div>
          </div>

          {/* 5. Nội dung chi tiết */}
          <div className="cfb-section">
            <label className="cfb-label" htmlFor="cfb-content-input">
              Mô tả chi tiết tình trạng / ý kiến *
            </label>
            <textarea
              id="cfb-content-input"
              className="cfb-textarea"
              rows={4}
              placeholder={
                feedbackType === 'WARRANTY_ISSUE'
                  ? 'Mô tả mã lỗi hiển thị trên màn hình biến tần, hiện tượng bất thường, điều kiện tải...'
                  : 'Chia sẻ trải nghiệm thực tế của Quý khách về dịch vụ của LikeNew...'
              }
              value={content}
              onChange={(e) => setContent(e.target.value)}
            />
          </div>

          {/* 6. Đính kèm hình ảnh & Khẩn cấp */}
          <div className="cfb-section cfb-attachments-row">
            <div className="cfb-upload-box">
              <input
                ref={fileInputRef}
                type="file"
                accept="image/*"
                multiple
                style={{ display: 'none' }}
                onChange={handleImagePick}
              />
              <button
                type="button"
                className="cfb-upload-btn"
                disabled={uploadingImg || uploadedImages.length >= 4}
                onClick={() => fileInputRef.current?.click()}
              >
                {uploadingImg ? <RefreshCw size={15} className="animate-spin" /> : <Upload size={15} />}
                <span>
                  {uploadingImg
                    ? 'Đang tải ảnh...'
                    : `Đính kèm ảnh thực tế (${uploadedImages.length}/4)`}
                </span>
              </button>

              {uploadedImages.length > 0 && (
                <div className="cfb-thumbs-list">
                  {uploadedImages.map((url, idx) => (
                    <div key={url + idx} className="cfb-thumb-item">
                      <img
                        src={url}
                        alt={`Ảnh đính kèm ${idx + 1}`}
                        onClick={() => onPreviewImage?.(url, `Ảnh đính kèm #${idx + 1}`)}
                      />
                      <button
                        type="button"
                        className="cfb-thumb-remove"
                        onClick={() =>
                          setUploadedImages((prev) => prev.filter((_, i) => i !== idx))
                        }
                        title="Xóa ảnh"
                      >
                        <X size={12} />
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {feedbackType === 'WARRANTY_ISSUE' && (
              <label className={`cfb-urgent-toggle ${isUrgent ? 'active' : ''}`}>
                <input
                  type="checkbox"
                  checked={isUrgent}
                  onChange={(e) => setIsUrgent(e.target.checked)}
                />
                <AlertTriangle size={16} />
                <div>
                  <strong>Yêu cầu hỗ trợ khẩn cấp</strong>
                  <span>Ưu tiên thông báo ngay tới Quản lý Kỹ thuật (dây chuyền đang dừng máy)</span>
                </div>
              </label>
            )}
          </div>

          {/* Kênh mong muốn nhận phản hồi */}
          <div className="cfb-section">
            <label className="cfb-label">Kênh bạn muốn nhận phản hồi từ xưởng</label>
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
              {(
                [
                  { key: 'IN_APP_CHAT', label: '💬 Chat trực tiếp trong hệ thống' },
                  { key: 'EMAIL', label: '✉️ Qua Email' },
                  { key: 'ZALO', label: '📱 Qua Zalo' },
                ] as { key: FeedbackChannel; label: string }[]
              ).map((opt) => (
                <button
                  key={opt.key}
                  type="button"
                  onClick={() => setPreferredChannel(opt.key)}
                  style={{
                    padding: '8px 14px',
                    borderRadius: '10px',
                    border: preferredChannel === opt.key ? '1.5px solid #1a6ee5' : '1px solid #cbd5e1',
                    background: preferredChannel === opt.key ? '#eff6ff' : '#ffffff',
                    color: preferredChannel === opt.key ? '#1d4ed8' : '#334155',
                    fontWeight: 600,
                    fontSize: '0.83rem',
                    cursor: 'pointer',
                  }}
                >
                  {opt.label}
                </button>
              ))}
            </div>
            {preferredChannel === 'EMAIL' && (
              <div style={{ marginTop: '10px' }}>
                <input
                  type="email"
                  className="cfb-select"
                  placeholder="Nhập email nhận phản hồi (VD: khach@gmail.com)"
                  value={contactEmail}
                  onChange={(e) => setContactEmail(e.target.value)}
                />
              </div>
            )}
            {preferredChannel === 'ZALO' && (
              <div style={{ marginTop: '10px' }}>
                <input
                  type="tel"
                  className="cfb-select"
                  placeholder="Nhập số điện thoại Zalo nhận phản hồi..."
                  value={contactPhone}
                  onChange={(e) => setContactPhone(e.target.value)}
                />
              </div>
            )}
          </div>

          <div className="cfb-submit-row">
            <button type="submit" className="cfb-submit-btn" disabled={submitting || uploadingImg}>
              {submitting ? (
                <>
                  <RefreshCw size={16} className="animate-spin" />
                  <span>Đang gửi yêu cầu...</span>
                </>
              ) : (
                <>
                  <Send size={16} />
                  <span>Gửi tới Bộ phận Kỹ thuật & CSKH</span>
                </>
              )}
            </button>
          </div>
        </form>
      ) : (
        /* HISTORY LIST */
        <div className="cfb-history-wrap">
          <div className="cfb-history-toolbar">
            <h4>Lịch sử phản hồi & tiến độ xử lý bảo hành</h4>
            <button
              type="button"
              className="cfb-refresh-btn"
              onClick={() => void loadHistory()}
              disabled={loadingHistory}
            >
              <RefreshCw size={14} className={loadingHistory ? 'animate-spin' : ''} />
              <span>Làm mới</span>
            </button>
          </div>

          {loadingHistory && feedbacks.length === 0 ? (
            <div className="cfb-empty">
              <RefreshCw size={24} className="animate-spin" />
              <p>Đang tải lịch sử phản hồi...</p>
            </div>
          ) : feedbacks.length === 0 ? (
            <div className="cfb-empty">
              <MessageSquarePlus size={36} style={{ opacity: 0.35 }} />
              <h4>Chưa có phản hồi nào</h4>
              <p>Bạn có thể gửi đánh giá chất lượng hoặc báo sự cố bảo hành bất kỳ lúc nào.</p>
              <button
                type="button"
                className="cfb-submit-btn"
                onClick={() => setViewMode('CREATE')}
              >
                Tạo phản hồi đầu tiên
              </button>
            </div>
          ) : (
            <div className="cfb-history-list">
              {feedbacks.map((fb) => (
                <article
                  key={fb.id}
                  className={`cfb-history-card ${fb.isUrgent && fb.status !== 'RESOLVED' ? 'urgent' : ''}`}
                >
                  <div className="cfb-hcard-top">
                    <div className="cfb-hcard-badges">
                      <span className="cfb-order-tag">{fb.orderCode}</span>
                      <span className={`cfb-type-badge ${fb.type.toLowerCase()}`}>
                        {fb.typeName}
                      </span>
                      {fb.isUrgent && (
                        <span className="cfb-urgent-badge">
                          <AlertTriangle size={12} /> Khẩn cấp
                        </span>
                      )}
                    </div>
                    {renderStatusPill(fb.status, fb.statusName)}
                  </div>

                  {fb.deviceModel && (
                    <div className="cfb-hcard-device">Thiết bị: {fb.deviceModel}</div>
                  )}

                  {fb.type !== 'SUGGESTION' && fb.rating > 0 && (
                    <div className="cfb-hcard-stars">
                      {Array.from({ length: 5 }, (_, i) => (
                        <Star
                          key={i}
                          size={14}
                          color={i < fb.rating ? '#f59e0b' : '#cbd5e1'}
                          fill={i < fb.rating ? '#f59e0b' : 'none'}
                        />
                      ))}
                    </div>
                  )}

                  {fb.tags && fb.tags.length > 0 && (
                    <div className="cfb-hcard-tags">
                      {fb.tags.map((t) => (
                        <span key={t} className="cfb-mini-tag">
                          {t}
                        </span>
                      ))}
                    </div>
                  )}

                  <p className="cfb-hcard-content">{fb.content}</p>

                  {fb.images && fb.images.length > 0 && (
                    <div className="cfb-thumbs-list" style={{ marginTop: 10 }}>
                      {fb.images.map((imgUrl, idx) => (
                        <div key={imgUrl + idx} className="cfb-thumb-item">
                          <img
                            src={imgUrl}
                            alt="Ảnh phản hồi"
                            onClick={() => onPreviewImage?.(imgUrl, `${fb.orderCode} — Ảnh #${idx + 1}`)}
                          />
                        </div>
                      ))}
                    </div>
                  )}

                  <div className="cfb-hcard-meta">
                    Gửi lúc:{' '}
                    {fb.createdAt && !isNaN(new Date(fb.createdAt).getTime())
                      ? new Date(fb.createdAt).toLocaleString('vi-VN')
                      : fb.createdAt}
                  </div>

                  {fb.replies && fb.replies.length > 0 ? (
                    <div className="cfb-reply-box" style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
                      {fb.replies.map((rep) => (
                        <div key={rep.id} style={{ borderBottom: '1px dashed #cbd5e1', paddingBottom: '8px' }}>
                          <div className="cfb-reply-header" style={{ flexWrap: 'wrap', gap: '6px' }}>
                            <UserCheck size={15} />
                            <strong>Phản hồi từ {rep.senderName || 'Kỹ sư LikeNew'}</strong>
                            {rep.createdAt && !isNaN(new Date(rep.createdAt).getTime()) && (
                              <span>• {new Date(rep.createdAt).toLocaleString('vi-VN')}</span>
                            )}
                            {Array.isArray(rep.channels) && rep.channels.length > 0 && (
                              <span style={{ fontSize: '0.72rem', color: '#1d4ed8', fontWeight: 600 }}>
                                ({rep.channels.join(', ')})
                              </span>
                            )}
                          </div>
                          <p style={{ marginTop: '4px' }}>{rep.message}</p>
                        </div>
                      ))}
                    </div>
                  ) : fb.reply ? (
                    <div className="cfb-reply-box">
                      <div className="cfb-reply-header">
                        <UserCheck size={15} />
                        <strong>Phản hồi từ {fb.repliedBy || 'Kỹ sư LikeNew'}</strong>
                        {fb.replyAt && !isNaN(new Date(fb.replyAt).getTime()) && (
                          <span>• {new Date(fb.replyAt).toLocaleString('vi-VN')}</span>
                        )}
                      </div>
                      <p>{fb.reply}</p>
                    </div>
                  ) : null}
                </article>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
};
