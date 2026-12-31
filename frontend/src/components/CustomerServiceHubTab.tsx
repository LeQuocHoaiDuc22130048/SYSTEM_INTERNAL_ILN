import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  ClipboardCheck,
  Clock,
  Info,
  MessageSquare,
  Phone,
  RefreshCw,
  Search,
  User,
  Wrench,
  X,
  XCircle,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import type {
  CustomerRepairRequest,
  CustomerRepairRequestStatus,
} from '../types/customerRepairRequest';
import { getAuthHeaders } from '../utils/auth';
import {
  reviewCustomerRepairRequest,
  searchCustomerRepairRequests,
} from '../utils/customerRepairRequestApi';
import { hasPermission } from '../utils/permissions';
import { CustomerFeedbackSection } from './CustomerFeedbackSection';
import { CustomerSupportChatAdminPanel } from './CustomerSupportChatAdminPanel';
import { SupportChatFaqAdminPanel } from './SupportChatFaqAdminPanel';
import './CustomerServiceHubTab.css';

interface AssigneeOption {
  id: string;
  fullName: string;
  department?: string;
}

interface CustomerServiceHubTabProps {
  showToast?: (message: string) => void;
  currentUser?: UserInfo | null;
  refreshTrigger?: number;
  onNavigateToTab?: (tab: string) => void;
  unreadSupportChatCount?: number;
  onSupportChatUnreadChange?: (count: number) => void;
}

type HubSection = 'REPAIR_REQUESTS' | 'FEEDBACKS' | 'SUPPORT_CHAT' | 'FAQ_PRESETS';
type RequestFilter = 'ALL' | CustomerRepairRequestStatus | 'URGENT';

const formatDateTime = (iso?: string | null) => {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '—';
  return d.toLocaleString('vi-VN', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
};

export const CustomerServiceHubTab: React.FC<CustomerServiceHubTabProps> = ({
  showToast,
  currentUser,
  refreshTrigger = 0,
  onNavigateToTab,
  unreadSupportChatCount = 0,
  onSupportChatUnreadChange,
}) => {
  const [activeSection, setActiveSection] = useState<HubSection>('REPAIR_REQUESTS');
  const [chatTargetCustomerId, setChatTargetCustomerId] = useState<string | null>(null);
  const [requests, setRequests] = useState<CustomerRepairRequest[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filter, setFilter] = useState<RequestFilter>('ALL');
  const [selectedId, setSelectedId] = useState<string>('');

  // Approval state
  const [assignees, setAssignees] = useState<AssigneeOption[]>([]);
  const [selectedAssigneeId, setSelectedAssigneeId] = useState<string>('');
  const [reviewNote, setReviewNote] = useState<string>('');
  const [showRejectBox, setShowRejectBox] = useState<boolean>(false);
  const [rejectionReason, setRejectionReason] = useState<string>('');
  const [acting, setActing] = useState<boolean>(false);
  const [previewImg, setPreviewImg] = useState<string | null>(null);

  const canReview = useMemo(() => {
    return hasPermission(currentUser ?? null, 'CUSTOMER_REQUEST_REVIEW');
  }, [currentUser]);

  const fetchRequests = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    const res = await searchCustomerRepairRequests({ page: 0, size: 200 });
    if (res.success && res.data) {
      const list = res.data.content || [];
      setRequests(list);
      setSelectedId((prev) => {
        if (prev && list.some((r) => r.id === prev)) return prev;
        return list[0]?.id ?? '';
      });
    } else if (!silent) {
      showToast?.(res.message || 'Không thể tải danh sách yêu cầu sửa chữa');
    }
    setLoading(false);
  }, [showToast]);

  const fetchAssignees = useCallback(async () => {
    try {
      const res = await fetch('/api/v1/employees/repair-assignees', {
        headers: getAuthHeaders(),
      });
      if (!res.ok) return;
      const json = await res.json().catch(() => null);
      const list = Array.isArray(json?.data) ? json.data : [];
      setAssignees(
        list.map((u: any) => ({
          id: u.id,
          fullName: u.fullName || u.username || 'Kỹ thuật viên',
          department: u.department,
        }))
      );
    } catch {
      // Optional list
    }
  }, []);

  useEffect(() => {
    void fetchRequests();
    void fetchAssignees();
  }, [fetchRequests, fetchAssignees, refreshTrigger]);

  const stats = useMemo(() => {
    let pending = 0;
    let approved = 0;
    let rejected = 0;
    let urgent = 0;
    for (const r of requests) {
      if (r.status === 'PENDING') pending += 1;
      if (r.status === 'APPROVED') approved += 1;
      if (r.status === 'REJECTED') rejected += 1;
      if (r.urgent && r.status === 'PENDING') urgent += 1;
    }
    return { total: requests.length, pending, approved, rejected, urgent };
  }, [requests]);

  const filteredRequests = useMemo(() => {
    const kw = searchTerm.trim().toLowerCase();
    return requests.filter((r) => {
      if (filter === 'URGENT') {
        if (!r.urgent || r.status !== 'PENDING') return false;
      } else if (filter !== 'ALL' && r.status !== filter) {
        return false;
      }
      if (!kw) return true;
      const hay = [
        r.requestCode,
        r.customerName,
        r.customerPhone || '',
        r.deviceName,
        r.deviceType || '',
        r.serialNumber || '',
        r.issueDescription,
        r.linkedOrderCode || '',
      ]
        .join(' ')
        .toLowerCase();
      return hay.includes(kw);
    });
  }, [requests, filter, searchTerm]);

  const selectedRequest = useMemo(
    () =>
      filteredRequests.find((r) => r.id === selectedId) ||
      filteredRequests[0] ||
      null,
    [filteredRequests, selectedId]
  );

  const handleSelectRequest = (req: CustomerRepairRequest) => {
    setSelectedId(req.id);
    setSelectedAssigneeId('');
    setReviewNote('');
    setShowRejectBox(false);
    setRejectionReason('');
  };

  const handleApprove = async (req: CustomerRepairRequest) => {
    setActing(true);
    const res = await reviewCustomerRepairRequest(req.id, {
      approved: true,
      reviewNote: reviewNote.trim() || undefined,
      assignedTo: selectedAssigneeId || null,
    });
    setActing(false);
    if (res.success && res.data) {
      showToast?.(
        res.message || `Đã duyệt yêu cầu ${req.requestCode} và tạo đơn ${res.data.linkedOrderCode}`
      );
      setReviewNote('');
      setSelectedAssigneeId('');
      await fetchRequests(true);
    } else {
      showToast?.(res.message || 'Không thể duyệt yêu cầu sửa chữa');
    }
  };

  const handleReject = async (req: CustomerRepairRequest) => {
    if (!rejectionReason.trim()) {
      showToast?.('Vui lòng nhập lý do từ chối yêu cầu');
      return;
    }
    setActing(true);
    const res = await reviewCustomerRepairRequest(req.id, {
      approved: false,
      rejectionReason: rejectionReason.trim(),
      reviewNote: reviewNote.trim() || undefined,
    });
    setActing(false);
    if (res.success) {
      showToast?.(`Đã từ chối yêu cầu ${req.requestCode}`);
      setShowRejectBox(false);
      setRejectionReason('');
      setReviewNote('');
      await fetchRequests(true);
    } else {
      showToast?.(res.message || 'Không thể từ chối yêu cầu');
    }
  };

  const getStatusClass = (status: CustomerRepairRequestStatus) => {
    switch (status) {
      case 'APPROVED':
        return 'approved';
      case 'REJECTED':
        return 'rejected';
      case 'CANCELLED':
        return 'cancelled';
      default:
        return 'pending';
    }
  };

  return (
    <div className="csh-container">
      {/* Header & Section Switcher */}
      <div className="csh-header-card">
        <div>
          <div style={{ fontSize: '1.02rem', fontWeight: 800, color: '#0f172a' }}>
            Trung tâm tiếp nhận &amp; chăm sóc khách hàng
          </div>
          <div style={{ fontSize: '0.8rem', color: '#64748b', marginTop: 2 }}>
            Quản lý yêu cầu sửa chữa thiết bị (duyệt tạo đơn sửa chữa) và xử lý đánh giá / bảo hành — các yêu cầu đặt lịch dịch vụ được quản lý riêng tại mục <strong>Dịch vụ</strong>.
          </div>
        </div>

        <div className="csh-tab-pills" role="tablist" aria-label="Chức năng chăm sóc khách hàng">
          <button
            type="button"
            role="tab"
            aria-selected={activeSection === 'REPAIR_REQUESTS'}
            className={`csh-tab-btn ${activeSection === 'REPAIR_REQUESTS' ? 'active' : ''}`}
            onClick={() => setActiveSection('REPAIR_REQUESTS')}
          >
            <Wrench size={15} />
            <span>Yêu cầu sửa chữa thiết bị</span>
            {stats.pending > 0 && <span className="csh-count-badge">{stats.pending}</span>}
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeSection === 'FEEDBACKS'}
            className={`csh-tab-btn ${activeSection === 'FEEDBACKS' ? 'active' : ''}`}
            onClick={() => setActiveSection('FEEDBACKS')}
          >
            <MessageSquare size={15} />
            <span>Đánh giá của khách hàng</span>
          </button>
          {canReview && (
            <button
              type="button"
              role="tab"
              aria-selected={activeSection === 'SUPPORT_CHAT'}
              className={`csh-tab-btn ${activeSection === 'SUPPORT_CHAT' ? 'active' : ''}`}
              onClick={() => setActiveSection('SUPPORT_CHAT')}
            >
              <span className="csh-tab-icon-wrap">
                <MessageSquare size={15} />
                {unreadSupportChatCount > 0 && (
                  <span
                    className="csh-tab-icon-badge"
                    aria-label={`${unreadSupportChatCount} tin nhắn chưa đọc`}
                  >
                    {unreadSupportChatCount > 9 ? '9+' : unreadSupportChatCount}
                  </span>
                )}
              </span>
              <span>Chat trực tiếp khách hàng</span>
            </button>
          )}
          <button
            type="button"
            role="tab"
            aria-selected={activeSection === 'FAQ_PRESETS'}
            className={`csh-tab-btn ${activeSection === 'FAQ_PRESETS' ? 'active' : ''}`}
            onClick={() => setActiveSection('FAQ_PRESETS')}
          >
            <Info size={15} />
            <span>Câu hỏi &amp; trả lời sẵn</span>
          </button>
        </div>
      </div>

      {activeSection === 'FAQ_PRESETS' ? (
        <SupportChatFaqAdminPanel
          currentUser={currentUser}
          showToast={showToast}
        />
      ) : activeSection === 'SUPPORT_CHAT' && canReview ? (
        <CustomerSupportChatAdminPanel
          currentUser={currentUser}
          initialCustomerId={chatTargetCustomerId}
          onClearInitialCustomer={() => setChatTargetCustomerId(null)}
          showToast={showToast}
          onUnreadCountChanged={onSupportChatUnreadChange}
        />
      ) : activeSection === 'FEEDBACKS' ? (
        <CustomerFeedbackSection
          showToast={showToast ?? (() => {})}
          currentUser={currentUser}
          onOpenDirectChat={(customerId) => {
            setChatTargetCustomerId(customerId);
            setActiveSection('SUPPORT_CHAT');
          }}
        />
      ) : (
        <>
          {/* Summary Stats */}
          <div className="csh-stats-grid">
            <button
              type="button"
              className={`csh-stat-card ${filter === 'ALL' ? 'active' : ''}`}
              onClick={() => setFilter('ALL')}
            >
              <span className="csh-stat-value">{stats.total}</span>
              <span className="csh-stat-label">Tổng yêu cầu</span>
            </button>
            <button
              type="button"
              className={`csh-stat-card ${filter === 'PENDING' ? 'active' : ''}`}
              onClick={() => setFilter('PENDING')}
            >
              <span className="csh-stat-value" style={{ color: '#b45309' }}>
                {stats.pending}
              </span>
              <span className="csh-stat-label">Chờ duyệt tiếp nhận</span>
            </button>
            <button
              type="button"
              className={`csh-stat-card ${filter === 'URGENT' ? 'active' : ''}`}
              onClick={() => setFilter('URGENT')}
            >
              <span className="csh-stat-value" style={{ color: '#dc2626' }}>
                {stats.urgent}
              </span>
              <span className="csh-stat-label">Khẩn cấp chờ duyệt</span>
            </button>
            <button
              type="button"
              className={`csh-stat-card ${filter === 'APPROVED' ? 'active' : ''}`}
              onClick={() => setFilter('APPROVED')}
            >
              <span className="csh-stat-value" style={{ color: '#15803d' }}>
                {stats.approved}
              </span>
              <span className="csh-stat-label">Đã duyệt tạo đơn</span>
            </button>
            <button
              type="button"
              className={`csh-stat-card ${filter === 'REJECTED' ? 'active' : ''}`}
              onClick={() => setFilter('REJECTED')}
            >
              <span className="csh-stat-value" style={{ color: '#be123c' }}>
                {stats.rejected}
              </span>
              <span className="csh-stat-label">Đã từ chối</span>
            </button>
          </div>

          {/* Master-Detail Split */}
          <div className="csh-split-layout">
            {/* Left Panel: Request List */}
            <div className="csh-list-panel">
              <div className="csh-search-row">
                <div className="csh-search-box">
                  <Search size={15} />
                  <input
                    type="text"
                    placeholder="Tìm mã RQ, tên máy, S/N, khách hàng..."
                    value={searchTerm}
                    onChange={(e) => setSearchTerm(e.target.value)}
                  />
                </div>
                <button
                  type="button"
                  className="csh-btn"
                  onClick={() => void fetchRequests()}
                  disabled={loading}
                  title="Tải lại"
                >
                  <RefreshCw size={14} className={loading ? 'spin' : ''} />
                </button>
              </div>

              <div className="csh-request-list">
                {loading ? (
                  <div style={{ textAlign: 'center', padding: 32, color: '#64748b', fontSize: '0.84rem' }}>
                    Đang tải danh sách yêu cầu sửa chữa...
                  </div>
                ) : filteredRequests.length === 0 ? (
                  <div style={{ textAlign: 'center', padding: 32, color: '#64748b', fontSize: '0.84rem' }}>
                    Không có yêu cầu sửa chữa nào khớp bộ lọc hiện tại.
                  </div>
                ) : (
                  filteredRequests.map((req) => (
                    <button
                      key={req.id}
                      type="button"
                      className={`csh-request-item ${selectedRequest?.id === req.id ? 'selected' : ''}`}
                      onClick={() => handleSelectRequest(req)}
                    >
                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                          <span className="csh-code-pill">{req.requestCode}</span>
                          {req.urgent && <span className="csh-urgent-pill">KHẨN</span>}
                        </div>
                        <span className={`csh-status-pill ${getStatusClass(req.status)}`}>
                          {req.statusLabel}
                        </span>
                      </div>

                      <div style={{ fontWeight: 700, fontSize: '0.88rem', color: '#0f172a' }}>
                        {req.deviceName}
                      </div>

                      <div style={{ fontSize: '0.78rem', color: '#475569', display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                        <span>{req.customerName}</span>
                        {req.customerPhone && <span>• {req.customerPhone}</span>}
                      </div>

                      <div
                        style={{
                          fontSize: '0.76rem',
                          color: '#64748b',
                          display: '-webkit-box',
                          WebkitLineClamp: 2,
                          WebkitBoxOrient: 'vertical',
                          overflow: 'hidden',
                        }}
                      >
                        {req.issueDescription}
                      </div>

                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: '0.72rem', color: '#94a3b8' }}>
                        <span>{formatDateTime(req.createdAt)}</span>
                        {req.linkedOrderCode && (
                          <span style={{ color: '#15803d', fontWeight: 700 }}>
                            Đơn: {req.linkedOrderCode}
                          </span>
                        )}
                      </div>
                    </button>
                  ))
                )}
              </div>
            </div>

            {/* Right Panel: Selected Request Detail & Approval */}
            <div className="csh-detail-panel">
              {!selectedRequest ? (
                <div style={{ textAlign: 'center', padding: '64px 24px', color: '#64748b' }}>
                  <ClipboardCheck size={34} style={{ color: '#94a3b8', marginBottom: 8 }} />
                  <div style={{ fontSize: '0.88rem' }}>
                    Chọn một yêu cầu sửa chữa bên trái để xem chi tiết và duyệt tiếp nhận.
                  </div>
                </div>
              ) : (
                <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', flexWrap: 'wrap', gap: 10 }}>
                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                        <span className="csh-code-pill">{selectedRequest.requestCode}</span>
                        <span className={`csh-status-pill ${getStatusClass(selectedRequest.status)}`}>
                          {selectedRequest.statusLabel}
                        </span>
                        {selectedRequest.urgent && (
                          <span className="csh-urgent-pill" style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                            <AlertTriangle size={11} />
                            KHẨN CẤP
                          </span>
                        )}
                      </div>
                      <h3 style={{ margin: '8px 0 4px', fontSize: '1.08rem', color: '#0f172a' }}>
                        {selectedRequest.deviceName}
                      </h3>
                      <div style={{ fontSize: '0.8rem', color: '#64748b', display: 'flex', gap: 10, flexWrap: 'wrap' }}>
                        {selectedRequest.deviceType && <span>Loại: <strong>{selectedRequest.deviceType}</strong></span>}
                        {selectedRequest.serialNumber && <span>S/N: <strong>{selectedRequest.serialNumber}</strong></span>}
                        <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                          <Clock size={12} /> Gửi lúc {formatDateTime(selectedRequest.createdAt)}
                        </span>
                      </div>
                    </div>
                  </div>

                  {/* Customer Info */}
                  <div className="csh-detail-section">
                    <div style={{ fontSize: '0.76rem', fontWeight: 700, color: '#64748b', marginBottom: 6, textTransform: 'uppercase' }}>
                      Thông tin khách hàng gửi yêu cầu
                    </div>
                    <div style={{ display: 'flex', gap: 16, flexWrap: 'wrap', fontSize: '0.85rem', color: '#0f172a' }}>
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontWeight: 700 }}>
                        <User size={14} color="#25437a" />
                        {selectedRequest.customerName}
                      </span>
                      {selectedRequest.customerPhone && (
                        <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                          <Phone size={14} color="#25437a" />
                          {selectedRequest.customerPhone}
                        </span>
                      )}
                    </div>
                  </div>

                  {/* Issue description & images */}
                  <div className="csh-detail-section">
                    <div style={{ fontSize: '0.76rem', fontWeight: 700, color: '#64748b', marginBottom: 6, textTransform: 'uppercase' }}>
                      Mô tả tình trạng / Lỗi thiết bị
                    </div>
                    <div style={{ fontSize: '0.86rem', color: '#1e293b', whiteSpace: 'pre-wrap', lineHeight: 1.55 }}>
                      {selectedRequest.issueDescription}
                    </div>

                    {selectedRequest.images && selectedRequest.images.length > 0 && (
                      <div style={{ marginTop: 12 }}>
                        <div style={{ fontSize: '0.76rem', fontWeight: 700, color: '#64748b', marginBottom: 6 }}>
                          Ảnh hiện trạng khách chụp ({selectedRequest.images.length})
                        </div>
                        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                          {selectedRequest.images.map((url, idx) => (
                            <img
                              key={`${selectedRequest.id}-img-${idx}`}
                              src={url}
                              alt={`Ảnh lỗi ${idx + 1}`}
                              onClick={() => setPreviewImg(url)}
                              style={{
                                width: 84,
                                height: 84,
                                objectFit: 'cover',
                                borderRadius: 10,
                                border: '1px solid #cbd5e1',
                                cursor: 'pointer',
                              }}
                            />
                          ))}
                        </div>
                      </div>
                    )}
                  </div>

                  {/* Approval Controls */}
                  {selectedRequest.status === 'PENDING' && canReview && (
                    <div className="csh-approval-box">
                      <div style={{ fontWeight: 800, fontSize: '0.9rem', color: '#143266' }}>
                        Duyệt yêu cầu sửa chữa &amp; tạo đơn tiếp nhận
                      </div>
                      <div style={{ fontSize: '0.79rem', color: '#475569' }}>
                        Khi bấm <strong>Chấp nhận &amp; Tạo đơn</strong>, hệ thống sẽ tự động tạo đơn sửa chữa mới liên kết sẵn khách hàng, đính kèm ảnh khách chụp và gửi thông báo cho khách theo dõi tiến độ.
                      </div>

                      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 10 }}>
                        <div>
                          <label style={{ display: 'block', fontSize: '0.76rem', fontWeight: 700, color: '#334155', marginBottom: 4 }}>
                            Phân công kỹ thuật viên ngay (tùy chọn)
                          </label>
                          <select
                            value={selectedAssigneeId}
                            onChange={(e) => setSelectedAssigneeId(e.target.value)}
                            style={{
                              width: '100%',
                              padding: '8px 10px',
                              borderRadius: 8,
                              border: '1px solid #cbd5e1',
                              fontSize: '0.82rem',
                              background: '#ffffff',
                            }}
                          >
                            <option value="">-- Chưa phân công (để phân công sau) --</option>
                            {assignees.map((a) => (
                              <option key={a.id} value={a.id}>
                                {a.fullName}{a.department ? ` (${a.department})` : ''}
                              </option>
                            ))}
                          </select>
                        </div>
                        <div>
                          <label style={{ display: 'block', fontSize: '0.76rem', fontWeight: 700, color: '#334155', marginBottom: 4 }}>
                            Ghi chú tiếp nhận (tùy chọn)
                          </label>
                          <input
                            type="text"
                            placeholder="VD: Hẹn khách gửi máy qua chành xe sáng mai..."
                            value={reviewNote}
                            onChange={(e) => setReviewNote(e.target.value)}
                            style={{
                              width: '100%',
                              padding: '8px 10px',
                              borderRadius: 8,
                              border: '1px solid #cbd5e1',
                              fontSize: '0.82rem',
                              boxSizing: 'border-box',
                            }}
                          />
                        </div>
                      </div>

                      {showRejectBox ? (
                        <div style={{ display: 'flex', flexDirection: 'column', gap: 8, marginTop: 4 }}>
                          <textarea
                            rows={2}
                            placeholder="Nhập lý do từ chối yêu cầu (sẽ gửi tới khách hàng)..."
                            value={rejectionReason}
                            onChange={(e) => setRejectionReason(e.target.value)}
                            style={{
                              width: '100%',
                              padding: '8px 10px',
                              borderRadius: 8,
                              border: '1px solid #fda4af',
                              fontSize: '0.82rem',
                              boxSizing: 'border-box',
                            }}
                          />
                          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                            <button
                              type="button"
                              className="csh-btn danger"
                              disabled={acting}
                              onClick={() => void handleReject(selectedRequest)}
                            >
                              <XCircle size={15} />
                              Xác nhận từ chối yêu cầu
                            </button>
                            <button
                              type="button"
                              className="csh-btn"
                              disabled={acting}
                              onClick={() => {
                                setShowRejectBox(false);
                                setRejectionReason('');
                              }}
                            >
                              Hủy
                            </button>
                          </div>
                        </div>
                      ) : (
                        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 4 }}>
                          <button
                            type="button"
                            className="csh-btn primary"
                            disabled={acting}
                            onClick={() => void handleApprove(selectedRequest)}
                          >
                            <CheckCircle2 size={15} />
                            {acting ? 'Đang xử lý...' : 'Chấp nhận & Tạo đơn sửa chữa'}
                          </button>
                          <button
                            type="button"
                            className="csh-btn danger"
                            disabled={acting}
                            onClick={() => setShowRejectBox(true)}
                          >
                            <XCircle size={15} />
                            Từ chối yêu cầu
                          </button>
                        </div>
                      )}
                    </div>
                  )}

                  {/* Approved Summary */}
                  {selectedRequest.status === 'APPROVED' && (
                    <div
                      style={{
                        background: '#f0fdf4',
                        border: '1px solid #bbf7d0',
                        borderRadius: 12,
                        padding: '12px 14px',
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'center',
                        flexWrap: 'wrap',
                        gap: 10,
                      }}
                    >
                      <div style={{ fontSize: '0.84rem', color: '#166534' }}>
                        <div>
                          <strong>Đã duyệt tạo đơn sửa chữa:</strong>{' '}
                          <span className="csh-code-pill">{selectedRequest.linkedOrderCode}</span>
                        </div>
                        <div style={{ fontSize: '0.77rem', marginTop: 4 }}>
                          Người duyệt: {selectedRequest.reviewedByName || 'Quản lý'} •{' '}
                          {formatDateTime(selectedRequest.reviewedAt)}
                          {selectedRequest.reviewNote ? ` • Ghi chú: ${selectedRequest.reviewNote}` : ''}
                        </div>
                      </div>
                      {onNavigateToTab && (
                        <button
                          type="button"
                          className="csh-btn navy"
                          onClick={() => onNavigateToTab('orders')}
                        >
                          Mở trang Đơn sửa chữa
                          <ArrowRight size={14} />
                        </button>
                      )}
                    </div>
                  )}

                  {/* Rejected Summary */}
                  {selectedRequest.status === 'REJECTED' && (
                    <div
                      style={{
                        background: '#fef2f2',
                        border: '1px solid #fecaca',
                        borderRadius: 12,
                        padding: '12px 14px',
                        fontSize: '0.84rem',
                        color: '#991b1b',
                      }}
                    >
                      <div>
                        <strong>Đã từ chối yêu cầu:</strong> {selectedRequest.rejectionReason}
                      </div>
                      <div style={{ fontSize: '0.77rem', marginTop: 4 }}>
                        Người xử lý: {selectedRequest.reviewedByName || 'Quản lý'} •{' '}
                        {formatDateTime(selectedRequest.reviewedAt)}
                      </div>
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        </>
      )}

      {/* Lightbox Image Preview */}
      {previewImg && (
        <div
          onClick={() => setPreviewImg(null)}
          style={{
            position: 'fixed',
            inset: 0,
            background: 'rgba(15, 23, 42, 0.8)',
            zIndex: 9999,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: 20,
          }}
        >
          <div style={{ position: 'relative', maxWidth: '90vw', maxHeight: '90vh' }} onClick={(e) => e.stopPropagation()}>
            <button
              type="button"
              onClick={() => setPreviewImg(null)}
              style={{
                position: 'absolute',
                top: -12,
                right: -12,
                width: 32,
                height: 32,
                borderRadius: '50%',
                border: 'none',
                background: '#ffffff',
                color: '#0f172a',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <X size={16} />
            </button>
            <img
              src={previewImg}
              alt="Ảnh chi tiết"
              style={{ maxWidth: '90vw', maxHeight: '85vh', borderRadius: 12, display: 'block' }}
            />
          </div>
        </div>
      )}
    </div>
  );
};
