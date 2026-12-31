import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { createPortal } from 'react-dom';
import {
  Edit,
  Eye,
  EyeOff,
  MessageSquare,
  Plus,
  RefreshCw,
  Save,
  Search,
  Sparkles,
  Tag,
  Trash2,
  X,
  Zap,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import { hasPermission } from '../utils/permissions';
import {
  createAdminSupportChatFaq,
  deleteAdminSupportChatFaq,
  listAdminSupportChatFaqs,
  updateAdminSupportChatFaq,
  type SupportChatFaqCategory,
  type SupportChatFaqItem,
} from '../utils/supportChatApi';
import './SupportChatFaqAdminPanel.css';

interface SupportChatFaqAdminPanelProps {
  currentUser?: UserInfo | null;
  showToast?: (message: string) => void;
}

const CATEGORY_OPTIONS: { value: SupportChatFaqCategory; label: string }[] = [
  { value: 'GENERAL', label: 'Chung' },
  { value: 'WARRANTY', label: 'Bảo hành' },
  { value: 'ORDER', label: 'Đơn hàng & lịch hẹn' },
  { value: 'BILLING', label: 'Báo giá & hóa đơn VAT' },
  { value: 'TECHNICAL', label: 'Kỹ thuật & thiết bị' },
];

const getCategoryLabel = (cat: SupportChatFaqCategory) =>
  CATEGORY_OPTIONS.find((c) => c.value === cat)?.label || 'Chung';

export const SupportChatFaqAdminPanel: React.FC<SupportChatFaqAdminPanelProps> = ({
  currentUser,
  showToast,
}) => {
  const canManage = useMemo(
    () => hasPermission(currentUser ?? null, 'CUSTOMER_REQUEST_REVIEW'),
    [currentUser]
  );

  const [faqs, setFaqs] = useState<SupportChatFaqItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'ACTIVE' | 'INACTIVE'>('ALL');

  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<SupportChatFaqItem | null>(null);
  const [saving, setSaving] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  // Form fields
  const [question, setQuestion] = useState('');
  const [shortLabel, setShortLabel] = useState('');
  const [answer, setAnswer] = useState('');
  const [category, setCategory] = useState<SupportChatFaqCategory>('GENERAL');
  const [displayOrder, setDisplayOrder] = useState<number>(1);
  const [showAsQuickChip, setShowAsQuickChip] = useState<boolean>(false);
  const [isActive, setIsActive] = useState<boolean>(true);

  const loadFaqs = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    const res = await listAdminSupportChatFaqs();
    if (res.success && res.data) {
      setFaqs(res.data);
    } else if (!silent) {
      showToast?.(res.message || 'Không thể tải danh sách câu hỏi có sẵn');
    }
    if (!silent) setLoading(false);
  }, [showToast]);

  useEffect(() => {
    void loadFaqs();
  }, [loadFaqs]);

  const stats = useMemo(() => {
    const active = faqs.filter((f) => f.isActive).length;
    const quickChips = faqs.filter((f) => f.isActive && f.showAsQuickChip).length;
    return { total: faqs.length, active, quickChips };
  }, [faqs]);

  const filteredFaqs = useMemo(() => {
    const kw = searchTerm.trim().toLowerCase();
    return faqs.filter((item) => {
      if (statusFilter === 'ACTIVE' && !item.isActive) return false;
      if (statusFilter === 'INACTIVE' && item.isActive) return false;
      if (!kw) return true;
      const hay = `${item.question} ${item.shortLabel || ''} ${item.answer} ${getCategoryLabel(item.category)}`.toLowerCase();
      return hay.includes(kw);
    });
  }, [faqs, searchTerm, statusFilter]);

  const openCreateModal = () => {
    const nextOrder = faqs.length > 0 ? Math.max(...faqs.map((f) => f.displayOrder)) + 1 : 1;
    setEditing(null);
    setQuestion('');
    setShortLabel('');
    setAnswer('');
    setCategory('GENERAL');
    setDisplayOrder(nextOrder);
    setShowAsQuickChip(false);
    setIsActive(true);
    setModalOpen(true);
  };

  const openEditModal = (item: SupportChatFaqItem) => {
    setEditing(item);
    setQuestion(item.question);
    setShortLabel(item.shortLabel || '');
    setAnswer(item.answer);
    setCategory(item.category);
    setDisplayOrder(item.displayOrder);
    setShowAsQuickChip(item.showAsQuickChip);
    setIsActive(item.isActive);
    setModalOpen(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!question.trim() || !answer.trim()) {
      showToast?.('Vui lòng nhập đầy đủ câu hỏi và câu trả lời có sẵn');
      return;
    }

    setSaving(true);
    const payload = {
      question: question.trim(),
      shortLabel: shortLabel.trim() || undefined,
      answer: answer.trim(),
      category,
      displayOrder: Number.isFinite(displayOrder) ? displayOrder : 0,
      showAsQuickChip,
      isActive,
    };

    const res = editing
      ? await updateAdminSupportChatFaq(editing.id, payload)
      : await createAdminSupportChatFaq(payload);

    setSaving(false);
    if (res.success) {
      showToast?.(editing ? 'Đã cập nhật câu hỏi & câu trả lời sẵn' : 'Đã thêm câu hỏi & câu trả lời sẵn mới');
      setModalOpen(false);
      await loadFaqs(true);
    } else {
      showToast?.(res.message || 'Không thể lưu câu hỏi');
    }
  };

  const handleToggleActive = async (item: SupportChatFaqItem) => {
    if (!canManage) return;
    const res = await updateAdminSupportChatFaq(item.id, {
      question: item.question,
      shortLabel: item.shortLabel || undefined,
      answer: item.answer,
      category: item.category,
      displayOrder: item.displayOrder,
      showAsQuickChip: item.showAsQuickChip,
      isActive: !item.isActive,
    });
    if (res.success) {
      showToast?.(!item.isActive ? 'Đã kích hoạt hiển thị câu hỏi' : 'Đã tạm ẩn câu hỏi');
      await loadFaqs(true);
    } else {
      showToast?.(res.message || 'Không thể cập nhật trạng thái');
    }
  };

  const handleDelete = async (item: SupportChatFaqItem) => {
    if (!canManage) return;
    const confirmed = window.confirm(`Xóa câu hỏi "${item.question}"? Khách hàng sẽ không thấy câu hỏi này nữa.`);
    if (!confirmed) return;
    setDeletingId(item.id);
    const res = await deleteAdminSupportChatFaq(item.id);
    setDeletingId(null);
    if (res.success) {
      showToast?.('Đã xóa câu hỏi thường gặp');
      await loadFaqs(true);
    } else {
      showToast?.(res.message || 'Không thể xóa câu hỏi');
    }
  };

  return (
    <div className="faq-admin-root">
      <div className="faq-admin-stats">
        <div className="faq-stat-card">
          <span className="faq-stat-label">Tổng câu hỏi có sẵn</span>
          <span className="faq-stat-value">{stats.total}</span>
        </div>
        <div className="faq-stat-card">
          <span className="faq-stat-label">Đang hiển thị cho khách</span>
          <span className="faq-stat-value active">{stats.active}</span>
        </div>
        <div className="faq-stat-card">
          <span className="faq-stat-label">Ghim chip gợi ý nhanh</span>
          <span className="faq-stat-value chip">{stats.quickChips}</span>
        </div>
      </div>

      <div className="faq-admin-toolbar">
        <div className="faq-admin-toolbar-left">
          <div className="faq-search-box">
            <Search size={15} />
            <input
              type="text"
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              placeholder="Tìm câu hỏi, nhãn ngắn hoặc nội dung câu trả lời..."
            />
          </div>

          <div className="faq-filter-pills" role="group" aria-label="Lọc trạng thái câu hỏi">
            {(
              [
                ['ALL', 'Tất cả'],
                ['ACTIVE', 'Đang bật'],
                ['INACTIVE', 'Đang ẩn'],
              ] as const
            ).map(([val, label]) => (
              <button
                key={val}
                type="button"
                className={`faq-filter-pill ${statusFilter === val ? 'active' : ''}`}
                onClick={() => setStatusFilter(val)}
              >
                {label}
              </button>
            ))}
          </div>
        </div>

        <div className="faq-admin-toolbar-right">
          <button
            type="button"
            className="faq-btn-secondary"
            onClick={() => void loadFaqs()}
          >
            <RefreshCw size={14} />
            <span>Làm mới</span>
          </button>
          {canManage && (
            <button
              type="button"
              className="faq-btn-primary"
              onClick={openCreateModal}
            >
              <Plus size={15} />
              <span>Thêm câu hỏi sẵn</span>
            </button>
          )}
        </div>
      </div>

      {loading ? (
        <div className="faq-empty-box">
          <span>Đang tải danh sách câu hỏi &amp; câu trả lời sẵn...</span>
        </div>
      ) : filteredFaqs.length === 0 ? (
        <div className="faq-empty-box">
          <MessageSquare size={32} />
          <strong>Chưa có câu hỏi nào phù hợp</strong>
          <span>Thêm câu hỏi và câu trả lời mẫu để hệ thống tự động phản hồi ngay khi khách hàng chọn trong khung chat.</span>
          {canManage && (
            <button type="button" className="faq-btn-primary" onClick={openCreateModal}>
              <Plus size={15} />
              <span>Tạo câu hỏi đầu tiên</span>
            </button>
          )}
        </div>
      ) : (
        <div className="faq-list-grid">
          {filteredFaqs.map((item) => (
            <div
              key={item.id}
              className={`faq-item-card ${item.isActive ? '' : 'inactive'}`}
            >
              <div className="faq-item-top">
                <div className="faq-item-badges">
                  <span className="faq-order-badge">#{item.displayOrder}</span>
                  <span className="faq-cat-badge">{getCategoryLabel(item.category)}</span>
                  {item.showAsQuickChip && (
                    <span className="faq-chip-badge">
                      <Zap size={11} />
                      Chip nhanh
                    </span>
                  )}
                </div>
                <span className={`faq-status-badge ${item.isActive ? 'active' : 'inactive'}`}>
                  {item.isActive ? 'Đang bật' : 'Đang ẩn'}
                </span>
              </div>

              <div className="faq-item-question">{item.question}</div>

              {item.shortLabel && (
                <div className="faq-item-short-label">
                  <Tag size={12} />
                  <span>Nhãn chip: <strong>{item.shortLabel}</strong></span>
                </div>
              )}

              <div className="faq-item-answer-box">{item.answer}</div>

              {canManage && (
                <div className="faq-item-actions">
                  <button
                    type="button"
                    className="faq-icon-btn"
                    onClick={() => void handleToggleActive(item)}
                  >
                    {item.isActive ? <EyeOff size={13} /> : <Eye size={13} />}
                    <span>{item.isActive ? 'Ẩn' : 'Bật'}</span>
                  </button>
                  <button
                    type="button"
                    className="faq-icon-btn"
                    onClick={() => openEditModal(item)}
                  >
                    <Edit size={13} />
                    <span>Sửa</span>
                  </button>
                  <button
                    type="button"
                    className="faq-icon-btn danger"
                    disabled={deletingId === item.id}
                    onClick={() => void handleDelete(item)}
                  >
                    <Trash2 size={13} />
                    <span>Xóa</span>
                  </button>
                </div>
              )}
            </div>
          ))}
        </div>
      )}

      {modalOpen &&
        createPortal(
          <div className="faq-modal-backdrop" onClick={() => !saving && setModalOpen(false)}>
            <div className="faq-modal-card" onClick={(e) => e.stopPropagation()}>
              <div className="faq-modal-header">
                <h3>
                  {editing ? 'Chỉnh sửa câu hỏi & câu trả lời sẵn' : 'Thêm câu hỏi & câu trả lời sẵn'}
                </h3>
                <button
                  type="button"
                  className="faq-icon-btn"
                  onClick={() => !saving && setModalOpen(false)}
                  aria-label="Đóng"
                >
                  <X size={16} />
                </button>
              </div>

              <form onSubmit={handleSave}>
                <div className="faq-modal-body">
                  <div className="faq-form-field">
                    <label htmlFor="faq-question-input">Câu hỏi hiển thị cho khách hàng *</label>
                    <input
                      id="faq-question-input"
                      type="text"
                      value={question}
                      onChange={(e) => setQuestion(e.target.value)}
                      maxLength={300}
                      placeholder="VD: Thời gian bảo hành linh kiện thay thế là bao lâu?"
                      required
                    />
                  </div>

                  <div className="faq-form-field">
                    <label htmlFor="faq-short-label-input">
                      Nhãn ngắn cho chip gợi ý (tùy chọn)
                    </label>
                    <input
                      id="faq-short-label-input"
                      type="text"
                      value={shortLabel}
                      onChange={(e) => setShortLabel(e.target.value)}
                      maxLength={120}
                      placeholder="VD: Chính sách bảo hành"
                    />
                  </div>

                  <div className="faq-form-row">
                    <div className="faq-form-field">
                      <label htmlFor="faq-category-select">Danh mục</label>
                      <select
                        id="faq-category-select"
                        value={category}
                        onChange={(e) => setCategory(e.target.value as SupportChatFaqCategory)}
                      >
                        {CATEGORY_OPTIONS.map((opt) => (
                          <option key={opt.value} value={opt.value}>
                            {opt.label}
                          </option>
                        ))}
                      </select>
                    </div>

                    <div className="faq-form-field">
                      <label htmlFor="faq-order-input">Thứ tự</label>
                      <input
                        id="faq-order-input"
                        type="number"
                        min={0}
                        max={999}
                        value={displayOrder}
                        onChange={(e) => setDisplayOrder(Number(e.target.value))}
                      />
                    </div>
                  </div>

                  <div className="faq-form-field">
                    <label htmlFor="faq-answer-input">Câu trả lời tự động có sẵn *</label>
                    <textarea
                      id="faq-answer-input"
                      value={answer}
                      onChange={(e) => setAnswer(e.target.value)}
                      maxLength={4000}
                      placeholder="Nhập nội dung trả lời tự động sẽ hiển thị ngay khi khách chọn câu hỏi này..."
                      required
                    />
                  </div>

                  <div className="faq-checkbox-group">
                    <label className="faq-checkbox-row">
                      <input
                        type="checkbox"
                        checked={showAsQuickChip}
                        onChange={(e) => setShowAsQuickChip(e.target.checked)}
                      />
                      <span>Ghim thành chip gợi ý nhanh ngay phía trên khung nhập chat</span>
                    </label>

                    <label className="faq-checkbox-row">
                      <input
                        type="checkbox"
                        checked={isActive}
                        onChange={(e) => setIsActive(e.target.checked)}
                      />
                      <span>Kích hoạt hiển thị cho khách hàng trên App &amp; Web Portal</span>
                    </label>
                  </div>

                  {(question.trim() || answer.trim()) && (
                    <div className="faq-preview-box">
                      <div className="faq-preview-title">
                        <Sparkles size={12} style={{ marginRight: 4, verticalAlign: 'middle' }} />
                        Xem trước hiển thị trong khung chat
                      </div>
                      {question.trim() && (
                        <div className="faq-preview-user-bubble">{question.trim()}</div>
                      )}
                      {answer.trim() && (
                        <div className="faq-preview-bot-bubble">
                          <div>
                            <span className="faq-preview-auto-tag">Trả lời tự động</span>
                          </div>
                          {answer.trim()}
                        </div>
                      )}
                    </div>
                  )}
                </div>

                <div className="faq-modal-footer">
                  <button
                    type="button"
                    className="faq-btn-secondary"
                    disabled={saving}
                    onClick={() => setModalOpen(false)}
                  >
                    Hủy
                  </button>
                  <button type="submit" className="faq-btn-primary" disabled={saving}>
                    <Save size={15} />
                    <span>{saving ? 'Đang lưu...' : editing ? 'Lưu thay đổi' : 'Tạo câu hỏi'}</span>
                  </button>
                </div>
              </form>
            </div>
          </div>,
          document.body
        )}
    </div>
  );
};
