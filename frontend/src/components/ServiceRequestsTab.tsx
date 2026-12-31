import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  Calendar,
  CheckCircle2,
  Clock,
  Info,
  Layers,
  MapPin,
  Phone,
  Play,
  RefreshCw,
  Search,
  User,
  XCircle,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import type {
  ServiceRequest,
  ServiceRequestStatus,
} from '../types/serviceRequest';
import { getAuthHeaders } from '../utils/auth';
import {
  searchServiceRequests,
  updateServiceRequestStatus,
} from '../utils/serviceRequestApi';
import { hasPermission } from '../utils/permissions';
import './ServiceRequestsTab.css';

interface AssigneeOption {
  id: string;
  fullName: string;
  department?: string;
}

interface ServiceRequestsTabProps {
  showToast?: (message: string) => void;
  currentUser?: UserInfo | null;
  refreshTrigger?: number;
  onOpenServiceCatalog?: () => void;
  onPendingCountChange?: (count: number) => void;
}

type RequestFilter =
  | 'ALL'
  | 'PENDING'
  | 'CONFIRMED'
  | 'IN_PROGRESS'
  | 'COMPLETED'
  | 'CLOSED';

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

export const ServiceRequestsTab: React.FC<ServiceRequestsTabProps> = ({
  showToast,
  currentUser,
  refreshTrigger = 0,
  onOpenServiceCatalog,
  onPendingCountChange,
}) => {
  const [requests, setRequests] = useState<ServiceRequest[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [filter, setFilter] = useState<RequestFilter>('ALL');
  const [serviceFilter, setServiceFilter] = useState<string>('ALL');
  const [selectedId, setSelectedId] = useState<string>('');

  // Action states
  const [assignees, setAssignees] = useState<AssigneeOption[]>([]);
  const [selectedAssigneeId, setSelectedAssigneeId] = useState<string>('');
  const [confirmedSchedule, setConfirmedSchedule] = useState<string>('');
  const [adminNote, setAdminNote] = useState<string>('');
  const [showRejectBox, setShowRejectBox] = useState<boolean>(false);
  const [rejectionReason, setRejectionReason] = useState<string>('');
  const [acting, setActing] = useState<boolean>(false);

  const canManage = useMemo(
    () =>
      hasPermission(currentUser ?? null, 'SERVICE_CATALOG_UPDATE') ||
      hasPermission(currentUser ?? null, 'CUSTOMER_REQUEST_REVIEW'),
    [currentUser]
  );

  const canViewCatalog = useMemo(
    () => hasPermission(currentUser ?? null, 'SERVICE_CATALOG_VIEW'),
    [currentUser]
  );

  const fetchRequests = useCallback(
    async (silent = false) => {
      if (!silent) setLoading(true);
      const res = await searchServiceRequests({ page: 0, size: 200 });
      if (res.success && res.data) {
        const list = res.data.content || [];
        setRequests(list);
        const pendingCount = list.filter((r) => r.status === 'PENDING').length;
        onPendingCountChange?.(pendingCount);
        setSelectedId((prev) => {
          if (prev && list.some((r) => r.id === prev)) return prev;
          return list[0]?.id ?? '';
        });
      } else if (!silent) {
        showToast?.(res.message || 'Không thể tải danh sách yêu cầu dịch vụ');
      }
      setLoading(false);
    },
    [showToast, onPendingCountChange]
  );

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

  const serviceOptions = useMemo(() => {
    const map = new Map<string, string>();
    for (const r of requests) {
      const key = r.serviceCode || r.serviceTitle;
      if (key && !map.has(key)) {
        map.set(key, r.serviceTitle);
      }
    }
    return Array.from(map.entries()).map(([code, title]) => ({ code, title }));
  }, [requests]);

  const stats = useMemo(() => {
    let pending = 0;
    let confirmed = 0;
    let inProgress = 0;
    let completed = 0;
    let closed = 0;
    for (const r of requests) {
      if (r.status === 'PENDING') pending += 1;
      else if (r.status === 'CONFIRMED') confirmed += 1;
      else if (r.status === 'IN_PROGRESS') inProgress += 1;
      else if (r.status === 'COMPLETED') completed += 1;
      else if (r.status === 'REJECTED' || r.status === 'CANCELLED') closed += 1;
    }
    return {
      total: requests.length,
      pending,
      confirmed,
      inProgress,
      completed,
      closed,
    };
  }, [requests]);

  const filteredRequests = useMemo(() => {
    const kw = searchTerm.trim().toLowerCase();
    return requests.filter((r) => {
      if (filter === 'CLOSED') {
        if (r.status !== 'REJECTED' && r.status !== 'CANCELLED') return false;
      } else if (filter !== 'ALL' && r.status !== filter) {
        return false;
      }

      if (serviceFilter !== 'ALL') {
        const key = r.serviceCode || r.serviceTitle;
        if (key !== serviceFilter) return false;
      }

      if (!kw) return true;
      const hay = [
        r.requestCode,
        r.serviceTitle,
        r.customerName,
        r.customerPhone || '',
        r.equipmentScope || '',
        r.serviceAddress || '',
        r.preferredSchedule || '',
        r.notes || '',
        r.assignedToName || '',
      ]
        .join(' ')
        .toLowerCase();
      return hay.includes(kw);
    });
  }, [requests, filter, serviceFilter, searchTerm]);

  const selectedRequest = useMemo(
    () =>
      filteredRequests.find((r) => r.id === selectedId) ||
      filteredRequests[0] ||
      null,
    [filteredRequests, selectedId]
  );

  useEffect(() => {
    if (!selectedRequest) return;
    setSelectedAssigneeId(selectedRequest.assignedTo || '');
    setConfirmedSchedule(selectedRequest.preferredSchedule || '');
    setAdminNote(selectedRequest.adminNote || '');
    setShowRejectBox(false);
    setRejectionReason('');
  }, [selectedRequest?.id]); // eslint-disable-line react-hooks/exhaustive-deps

  const handleStatusChange = async (
    req: ServiceRequest,
    targetStatus: ServiceRequestStatus
  ) => {
    if (targetStatus === 'REJECTED' && !rejectionReason.trim()) {
      showToast?.('Vui lòng nhập lý do từ chối yêu cầu dịch vụ');
      return;
    }
    setActing(true);
    const res = await updateServiceRequestStatus(req.id, {
      status: targetStatus,
      assignedTo: selectedAssigneeId || null,
      preferredSchedule: confirmedSchedule.trim() || undefined,
      adminNote: adminNote.trim() || undefined,
      rejectionReason:
        targetStatus === 'REJECTED' ? rejectionReason.trim() : undefined,
    });
    setActing(false);
    if (res.success && res.data) {
      showToast?.(
        res.message ||
          `Đã cập nhật trạng thái ${req.requestCode}: ${res.data.statusLabel}`
      );
      setShowRejectBox(false);
      setRejectionReason('');
      await fetchRequests(true);
    } else {
      showToast?.(res.message || 'Không thể cập nhật trạng thái yêu cầu dịch vụ');
    }
  };

  const getStatusClass = (status: ServiceRequestStatus) => status.toLowerCase();

  return (
    <div className="srq-container">
      {/* Header */}
      <div className="srq-header-card">
        <div>
          <h2 className="srq-header-title">
            <Layers size={20} />
            <span>Quản lý Yêu cầu Dịch vụ</span>
          </h2>
          <p className="srq-header-sub">
            Tiếp nhận, phân công và theo dõi lịch dịch vụ khách hàng đặt (lắp đặt, bảo trì, bảo dưỡng tận nơi, bảo hành, tư vấn) — tách biệt hoàn toàn với đơn sửa chữa.
          </p>
        </div>

        <div className="srq-header-actions">
          <button
            type="button"
            className="srq-btn"
            onClick={() => void fetchRequests()}
            disabled={loading}
          >
            <RefreshCw size={15} className={loading ? 'spin' : ''} />
            <span>Làm mới</span>
          </button>
          {canViewCatalog && onOpenServiceCatalog && (
            <button
              type="button"
              className="srq-btn primary"
              onClick={onOpenServiceCatalog}
            >
              <Layers size={15} />
              <span>Danh mục dịch vụ</span>
            </button>
          )}
        </div>
      </div>

      {/* Stat Cards */}
      <div className="srq-stats-grid">
        <button
          type="button"
          className={`srq-stat-card ${filter === 'ALL' ? 'active' : ''}`}
          onClick={() => setFilter('ALL')}
        >
          <span className="srq-stat-value">{stats.total}</span>
          <span className="srq-stat-label">Tổng yêu cầu</span>
        </button>
        <button
          type="button"
          className={`srq-stat-card ${filter === 'PENDING' ? 'active' : ''}`}
          onClick={() => setFilter('PENDING')}
        >
          <span className="srq-stat-value" style={{ color: '#b45309' }}>
            {stats.pending}
          </span>
          <span className="srq-stat-label">Chờ tiếp nhận</span>
        </button>
        <button
          type="button"
          className={`srq-stat-card ${filter === 'CONFIRMED' ? 'active' : ''}`}
          onClick={() => setFilter('CONFIRMED')}
        >
          <span className="srq-stat-value" style={{ color: '#1d4ed8' }}>
            {stats.confirmed}
          </span>
          <span className="srq-stat-label">Đã xác nhận lịch</span>
        </button>
        <button
          type="button"
          className={`srq-stat-card ${filter === 'IN_PROGRESS' ? 'active' : ''}`}
          onClick={() => setFilter('IN_PROGRESS')}
        >
          <span className="srq-stat-value" style={{ color: '#4338ca' }}>
            {stats.inProgress}
          </span>
          <span className="srq-stat-label">Đang triển khai</span>
        </button>
        <button
          type="button"
          className={`srq-stat-card ${filter === 'COMPLETED' ? 'active' : ''}`}
          onClick={() => setFilter('COMPLETED')}
        >
          <span className="srq-stat-value" style={{ color: '#15803d' }}>
            {stats.completed}
          </span>
          <span className="srq-stat-label">Hoàn thành</span>
        </button>
        <button
          type="button"
          className={`srq-stat-card ${filter === 'CLOSED' ? 'active' : ''}`}
          onClick={() => setFilter('CLOSED')}
        >
          <span className="srq-stat-value" style={{ color: '#be123c' }}>
            {stats.closed}
          </span>
          <span className="srq-stat-label">Từ chối / Đã hủy</span>
        </button>
      </div>

      {/* Master-Detail Split */}
      <div className="srq-split-layout">
        {/* Left List Panel */}
        <div className="srq-list-panel">
          <div className="srq-filter-bar">
            <div className="srq-search-row">
              <div className="srq-search-box">
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Tìm mã DV, tên dịch vụ, KH, SĐT, địa chỉ..."
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                />
              </div>
              <button
                type="button"
                className="srq-btn"
                onClick={() => void fetchRequests()}
                disabled={loading}
                title="Tải lại"
              >
                <RefreshCw size={14} className={loading ? 'spin' : ''} />
              </button>
            </div>
            {serviceOptions.length > 0 && (
              <select
                className="srq-select"
                value={serviceFilter}
                onChange={(e) => setServiceFilter(e.target.value)}
                aria-label="Lọc theo loại dịch vụ"
              >
                <option value="ALL">Tất cả gói dịch vụ</option>
                {serviceOptions.map((opt) => (
                  <option key={opt.code} value={opt.code}>
                    {opt.title}
                  </option>
                ))}
              </select>
            )}
          </div>

          <div className="srq-request-list">
            {loading ? (
              <div style={{ textAlign: 'center', padding: 32, color: 'var(--text-secondary, #64748b)', fontSize: '0.84rem' }}>
                Đang tải danh sách yêu cầu dịch vụ...
              </div>
            ) : filteredRequests.length === 0 ? (
              <div style={{ textAlign: 'center', padding: 32, color: 'var(--text-secondary, #64748b)', fontSize: '0.84rem' }}>
                Không có yêu cầu dịch vụ nào phù hợp bộ lọc hiện tại.
              </div>
            ) : (
              filteredRequests.map((req) => (
                <button
                  key={req.id}
                  type="button"
                  className={`srq-request-item ${selectedRequest?.id === req.id ? 'selected' : ''}`}
                  onClick={() => setSelectedId(req.id)}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                      <span className="srq-code-pill">{req.requestCode}</span>
                      {req.urgent && <span className="srq-urgent-pill">KHẨN</span>}
                    </div>
                    <span className={`srq-status-pill ${getStatusClass(req.status)}`}>
                      {req.statusLabel}
                    </span>
                  </div>

                  <div style={{ fontWeight: 700, fontSize: '0.89rem', color: 'var(--text-primary, #0f172a)' }}>
                    {req.serviceTitle}
                  </div>

                  <div style={{ fontSize: '0.78rem', color: 'var(--text-secondary, #475569)', display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                    <span>{req.customerName}</span>
                    {req.customerPhone && <span>• {req.customerPhone}</span>}
                  </div>

                  <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap', fontSize: '0.74rem', color: 'var(--text-secondary, #64748b)' }}>
                    {req.preferredSchedule && (
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                        <Calendar size={12} /> {req.preferredSchedule}
                      </span>
                    )}
                    {req.assignedToName && (
                      <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4, color: '#1d4ed8', fontWeight: 600 }}>
                        <User size={12} /> {req.assignedToName}
                      </span>
                    )}
                  </div>

                  <div style={{ fontSize: '0.72rem', color: '#94a3b8' }}>
                    {formatDateTime(req.createdAt)}
                  </div>
                </button>
              ))
            )}
          </div>
        </div>

        {/* Right Detail Panel */}
        <div className="srq-detail-panel">
          {!selectedRequest ? (
            <div style={{ textAlign: 'center', padding: '64px 24px', color: 'var(--text-secondary, #64748b)' }}>
              <Layers size={34} style={{ color: '#94a3b8', marginBottom: 8 }} />
              <div style={{ fontSize: '0.88rem' }}>
                Chọn một yêu cầu dịch vụ bên trái để xem chi tiết và cập nhật lịch xử lý.
              </div>
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
              {/* Title & status */}
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                  <span className="srq-code-pill">{selectedRequest.requestCode}</span>
                  <span className={`srq-status-pill ${getStatusClass(selectedRequest.status)}`}>
                    {selectedRequest.statusLabel}
                  </span>
                  {selectedRequest.urgent && (
                    <span className="srq-urgent-pill" style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <AlertTriangle size={11} />
                      KHẨN CẤP
                    </span>
                  )}
                </div>
                <h3 style={{ margin: '8px 0 4px', fontSize: '1.1rem', color: 'var(--text-primary, #0f172a)' }}>
                  {selectedRequest.serviceTitle}
                </h3>
                <div style={{ fontSize: '0.8rem', color: 'var(--text-secondary, #64748b)', display: 'flex', gap: 10, flexWrap: 'wrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                    <Clock size={12} /> Gửi lúc {formatDateTime(selectedRequest.createdAt)}
                  </span>
                  {selectedRequest.serviceCode && (
                    <span>Mã gói: <strong>{selectedRequest.serviceCode}</strong></span>
                  )}
                </div>
              </div>

              {/* Customer info */}
              <div className="srq-detail-section">
                <div className="srq-detail-label">Thông tin khách hàng</div>
                <div style={{ display: 'flex', gap: 16, flexWrap: 'wrap', fontSize: '0.86rem', color: 'var(--text-primary, #0f172a)' }}>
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

              {/* Booking details */}
              <div className="srq-detail-section">
                <div className="srq-detail-label">Chi tiết đặt dịch vụ</div>
                <div className="srq-meta-grid" style={{ marginBottom: 12 }}>
                  <div className="srq-meta-item">
                    <span className="srq-meta-key">Dịch vụ đăng ký</span>
                    <span className="srq-meta-val">{selectedRequest.serviceTitle}</span>
                  </div>
                  <div className="srq-meta-item">
                    <span className="srq-meta-key">Thời gian mong muốn / Lịch hẹn</span>
                    <span className="srq-meta-val" style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                      <Calendar size={14} color="#1b70e8" />
                      {selectedRequest.preferredSchedule || 'Chưa xác định'}
                    </span>
                  </div>
                  <div className="srq-meta-item">
                    <span className="srq-meta-key">Thiết bị / Quy mô</span>
                    <span className="srq-meta-val">{selectedRequest.equipmentScope || '—'}</span>
                  </div>
                  <div className="srq-meta-item">
                    <span className="srq-meta-key">Địa chỉ thực hiện</span>
                    <span className="srq-meta-val" style={{ display: 'inline-flex', alignItems: 'flex-start', gap: 5 }}>
                      <MapPin size={14} color="#1b70e8" style={{ marginTop: 2, flexShrink: 0 }} />
                      <span>{selectedRequest.serviceAddress || '—'}</span>
                    </span>
                  </div>
                </div>
                <div>
                  <span className="srq-meta-key">Yêu cầu chi tiết</span>
                  <div style={{ marginTop: 4, fontSize: '0.86rem', color: 'var(--text-primary, #1e293b)', whiteSpace: 'pre-wrap', lineHeight: 1.55 }}>
                    {selectedRequest.notes}
                  </div>
                </div>
              </div>

              {/* Action box for active requests */}
              {canManage &&
                (selectedRequest.status === 'PENDING' ||
                  selectedRequest.status === 'CONFIRMED' ||
                  selectedRequest.status === 'IN_PROGRESS') && (
                  <div className="srq-action-box">
                    <div style={{ fontWeight: 800, fontSize: '0.9rem', color: 'var(--text-primary, #143266)' }}>
                      Xử lý &amp; Điều phối yêu cầu dịch vụ
                    </div>
                    <div className="srq-info-note">
                      <Info size={15} style={{ color: '#1b70e8', marginTop: 1, flexShrink: 0 }} />
                      <span>
                        Yêu cầu dịch vụ được xử lý riêng trên trang <strong>Dịch vụ</strong>, không tạo đơn sửa chữa biến tần để tránh nhầm lẫn.
                      </span>
                    </div>

                    <div className="srq-meta-grid">
                      <div>
                        <label className="srq-field-label">Nhân sự / Kỹ thuật viên phụ trách</label>
                        <select
                          className="srq-select"
                          value={selectedAssigneeId}
                          onChange={(e) => setSelectedAssigneeId(e.target.value)}
                        >
                          <option value="">-- Chưa phân công --</option>
                          {assignees.map((a) => (
                            <option key={a.id} value={a.id}>
                              {a.fullName}
                              {a.department ? ` (${a.department})` : ''}
                            </option>
                          ))}
                        </select>
                      </div>
                      <div>
                        <label className="srq-field-label">Lịch hẹn xác nhận với khách</label>
                        <input
                          type="text"
                          className="srq-input"
                          placeholder="VD: 09:00 ngày 05/01/2027"
                          value={confirmedSchedule}
                          onChange={(e) => setConfirmedSchedule(e.target.value)}
                        />
                      </div>
                    </div>

                    <div>
                      <label className="srq-field-label">Ghi chú xử lý nội bộ / phản hồi khách</label>
                      <input
                        type="text"
                        className="srq-input"
                        placeholder="VD: Đã liên hệ khách xác nhận khảo sát tại nhà xưởng..."
                        value={adminNote}
                        onChange={(e) => setAdminNote(e.target.value)}
                      />
                    </div>

                    {showRejectBox ? (
                      <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                        <textarea
                          rows={2}
                          className="srq-textarea"
                          placeholder="Nhập lý do từ chối yêu cầu dịch vụ (sẽ gửi tới khách hàng)..."
                          value={rejectionReason}
                          onChange={(e) => setRejectionReason(e.target.value)}
                        />
                        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                          <button
                            type="button"
                            className="srq-btn danger"
                            disabled={acting}
                            onClick={() =>
                              void handleStatusChange(selectedRequest, 'REJECTED')
                            }
                          >
                            <XCircle size={15} />
                            Xác nhận từ chối
                          </button>
                          <button
                            type="button"
                            className="srq-btn"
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
                      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                        {selectedRequest.status === 'PENDING' && (
                          <button
                            type="button"
                            className="srq-btn primary"
                            disabled={acting}
                            onClick={() =>
                              void handleStatusChange(selectedRequest, 'CONFIRMED')
                            }
                          >
                            <Calendar size={15} />
                            {acting ? 'Đang xử lý...' : 'Xác nhận lịch'}
                          </button>
                        )}
                        {(selectedRequest.status === 'PENDING' ||
                          selectedRequest.status === 'CONFIRMED') && (
                          <button
                            type="button"
                            className="srq-btn navy"
                            disabled={acting}
                            onClick={() =>
                              void handleStatusChange(selectedRequest, 'IN_PROGRESS')
                            }
                          >
                            <Play size={14} />
                            Bắt đầu triển khai
                          </button>
                        )}
                        {selectedRequest.status === 'CONFIRMED' && (
                          <button
                            type="button"
                            className="srq-btn"
                            disabled={acting}
                            onClick={() =>
                              void handleStatusChange(selectedRequest, 'CONFIRMED')
                            }
                          >
                            Cập nhật lịch / phân công
                          </button>
                        )}
                        {(selectedRequest.status === 'CONFIRMED' ||
                          selectedRequest.status === 'IN_PROGRESS') && (
                          <button
                            type="button"
                            className="srq-btn success"
                            disabled={acting}
                            onClick={() =>
                              void handleStatusChange(selectedRequest, 'COMPLETED')
                            }
                          >
                            <CheckCircle2 size={15} />
                            Đánh dấu hoàn thành
                          </button>
                        )}
                        <button
                          type="button"
                          className="srq-btn danger"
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

              {/* Terminal summaries */}
              {selectedRequest.status === 'COMPLETED' && (
                <div className="srq-summary-banner completed">
                  <div>
                    <strong>Yêu cầu dịch vụ đã hoàn thành.</strong>
                  </div>
                  <div style={{ fontSize: '0.78rem', marginTop: 4 }}>
                    Người xử lý: {selectedRequest.handledByName || 'Quản lý'} •{' '}
                    {formatDateTime(selectedRequest.handledAt)}
                    {selectedRequest.assignedToName
                      ? ` • Phụ trách: ${selectedRequest.assignedToName}`
                      : ''}
                    {selectedRequest.adminNote
                      ? ` • Ghi chú: ${selectedRequest.adminNote}`
                      : ''}
                  </div>
                </div>
              )}

              {selectedRequest.status === 'REJECTED' && (
                <div className="srq-summary-banner rejected">
                  <div>
                    <strong>Đã từ chối yêu cầu:</strong>{' '}
                    {selectedRequest.rejectionReason}
                  </div>
                  <div style={{ fontSize: '0.78rem', marginTop: 4 }}>
                    Người xử lý: {selectedRequest.handledByName || 'Quản lý'} •{' '}
                    {formatDateTime(selectedRequest.handledAt)}
                  </div>
                </div>
              )}

              {selectedRequest.status === 'CANCELLED' && (
                <div className="srq-summary-banner cancelled">
                  Khách hàng đã hủy yêu cầu dịch vụ này.
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
