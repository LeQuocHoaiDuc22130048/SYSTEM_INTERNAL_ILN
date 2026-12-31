import React, { useState } from 'react';
import { Check, X, Clock, CheckCircle2, AlertTriangle, MapPin, QrCode, Zap } from '@/components/icons';
import { getJsonAuthHeaders } from '../../utils/auth';
import type { InverterTransferRequest, LocationInfo } from '../../types/warehouse';
import { getInverterConditionLabel } from './inverterUtils';

interface InverterTransferRequestsPanelProps {
  requests: InverterTransferRequest[];
  loading: boolean;
  isAdmin: boolean;
  locations: LocationInfo[];
  selectedInverterId?: string | null;
  onSelectRequestInverter?: (req: InverterTransferRequest) => void;
  onRefresh: () => void;
  showToast: (msg: string) => void;
}

const CONDITION_OPTIONS = [
  { value: 'REPAIRED', label: 'Đã sửa chữa' },
  { value: 'LIKENEW', label: 'Likenew' },
  { value: 'NEW', label: 'Mới 100%' },
  { value: 'USED', label: 'Đã qua sử dụng' },
  { value: 'FAULTY', label: 'Đang lỗi' },
  { value: 'SCRAP', label: 'Xác máy' },
];

export const InverterTransferRequestsPanel: React.FC<InverterTransferRequestsPanelProps> = ({
  requests,
  loading,
  isAdmin,
  locations,
  selectedInverterId,
  onSelectRequestInverter,
  onRefresh,
  showToast,
}) => {
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'PENDING' | 'APPROVED' | 'REJECTED'>('ALL');
  const [reviewingReq, setReviewingReq] = useState<InverterTransferRequest | null>(null);
  const [reviewAction, setReviewAction] = useState<'APPROVE' | 'REJECT'>('APPROVE');
  const [targetLocation, setTargetLocation] = useState('');
  const [conditionStatus, setConditionStatus] = useState('REPAIRED');
  const [reviewNote, setReviewNote] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const openReviewModal = (req: InverterTransferRequest, action: 'APPROVE' | 'REJECT') => {
    setReviewingReq(req);
    setReviewAction(action);
    setTargetLocation(req.targetLocation || '');
    setConditionStatus(req.conditionStatus || 'REPAIRED');
    setReviewNote('');
  };

  const handleConfirmReview = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!reviewingReq) return;
    setSubmitting(true);
    try {
      const endpoint =
        reviewAction === 'APPROVE'
          ? `/api/v1/inverters/transfer-requests/${reviewingReq.id}/approve`
          : `/api/v1/inverters/transfer-requests/${reviewingReq.id}/reject`;

      const res = await fetch(endpoint, {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          targetLocation: targetLocation.trim() || undefined,
          conditionStatus,
          reviewNote: reviewNote.trim() || undefined,
        }),
      });
      const json = await res.json().catch(() => ({}));
      if (res.ok && json?.data) {
        showToast(
          reviewAction === 'APPROVE'
            ? `Đã chấp nhận chuyển biến tần vào Kho (QR: ${json.data.createdInverterQrCode || 'đã cấp'})!`
            : 'Đã từ chối yêu cầu chuyển kho và gửi thông báo lại nhân viên.'
        );
        setReviewingReq(null);
        onRefresh();
      } else {
        showToast(json?.message || 'Xử lý yêu cầu thất bại');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ');
    } finally {
      setSubmitting(false);
    }
  };

  const filtered = requests.filter((r) => statusFilter === 'ALL' || r.status === statusFilter);
  const pendingCount = requests.filter((r) => r.status === 'PENDING').length;

  return (
    <div className="w-transfer-panel">
      <div className="w-transfer-toolbar">
        <div className="w-transfer-filter-pills">
          {[
            { id: 'ALL', label: `Tất cả (${requests.length})` },
            { id: 'PENDING', label: `Chờ duyệt (${pendingCount})` },
            { id: 'APPROVED', label: 'Đã chấp nhận' },
            { id: 'REJECTED', label: 'Đã từ chối' },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setStatusFilter(tab.id as any)}
              className={`w-transfer-filter-pill ${statusFilter === tab.id ? 'active' : ''}`}
            >
              {tab.label}
            </button>
          ))}
        </div>
        {!isAdmin && (
          <span className="w-transfer-admin-hint">
            Chỉ tài khoản Admin mới có quyền duyệt yêu cầu chuyển kho.
          </span>
        )}
      </div>

      {loading ? (
        <div className="list-status-msg">Đang tải danh sách yêu cầu...</div>
      ) : filtered.length === 0 ? (
        <div className="empty-state-box">
          <Zap size={32} style={{ opacity: 0.35 }} />
          <div style={{ fontWeight: 600 }}>Không có yêu cầu chuyển kho nào</div>
        </div>
      ) : (
        <div className="w-transfer-list">
          {filtered.map((req) => {
            const isPending = req.status === 'PENDING';
            const isApproved = req.status === 'APPROVED';
            const specsText = [
              req.brand,
              req.powerRating,
              req.voltageSpec,
              req.serialNumber ? `S/N: ${req.serialNumber}` : null,
            ]
              .filter(Boolean)
              .join(' · ');
            const canInspect = Boolean(
              onSelectRequestInverter && (req.createdInverterId || req.createdInverterQrCode)
            );
            const isSelected = Boolean(
              selectedInverterId && req.createdInverterId && selectedInverterId === req.createdInverterId
            );

            return (
              <div
                key={req.id}
                onClick={canInspect ? () => onSelectRequestInverter?.(req) : undefined}
                className={`w-transfer-card ${isPending ? 'is-pending' : ''} ${
                  canInspect ? 'is-clickable' : ''
                } ${isSelected ? 'is-selected' : ''}`}
              >
                <div className="w-transfer-card-head">
                  <div>
                    <div className="w-transfer-title-row">
                      <span className="w-transfer-code">{req.orderCode}</span>
                      <strong className="w-transfer-name">{req.inverterName}</strong>
                    </div>
                    {specsText && <div className="w-transfer-specs">{specsText}</div>}
                  </div>

                  <span
                    className={`w-transfer-status-pill ${
                      isPending ? 'pending' : isApproved ? 'approved' : 'rejected'
                    }`}
                  >
                    {isPending ? <Clock size={12} /> : isApproved ? <CheckCircle2 size={12} /> : <AlertTriangle size={12} />}
                    {isPending ? 'Chờ Admin duyệt' : isApproved ? 'Đã chuyển vào kho' : 'Đã từ chối'}
                  </span>
                </div>

                <div className="w-transfer-meta-grid">
                  {req.customerName && (
                    <span className="w-transfer-meta-item">
                      Khách hàng: <strong>{req.customerName}</strong>
                      {req.customerPhone ? ` (${req.customerPhone})` : ''}
                    </span>
                  )}
                  {req.receivedDate && (
                    <span className="w-transfer-meta-item">
                      Ngày nhận: <strong>{new Date(req.receivedDate).toLocaleDateString('vi-VN')}</strong>
                    </span>
                  )}
                  <span className="w-transfer-meta-item">
                    Người yêu cầu: <strong>{req.requestedByName}</strong>
                  </span>
                  <span className="w-transfer-meta-item">
                    Tình trạng: <strong>{getInverterConditionLabel(req.conditionStatus)}</strong>
                  </span>
                  {req.targetLocation && (
                    <span className="w-transfer-meta-item">
                      <MapPin size={13} /> Vị trí: <strong>{req.targetLocation}</strong>
                    </span>
                  )}
                  <span className="w-transfer-meta-time">
                    {new Date(req.requestedAt).toLocaleString('vi-VN')}
                  </span>
                </div>

                {req.reason && (
                  <div className="w-transfer-reason-box">
                    <strong>Lý do:</strong> {req.reason}
                    {req.note ? ` · Ghi chú: ${req.note}` : ''}
                  </div>
                )}

                {(req.createdInverterQrCode || req.reviewedByName) && (
                  <div className="w-transfer-card-foot">
                    {req.createdInverterQrCode ? (
                      <div className="w-transfer-qr-chip">
                        <QrCode size={14} /> Mã QR trong kho: {req.createdInverterQrCode}
                      </div>
                    ) : (
                      <span />
                    )}

                    {req.reviewedByName && (
                      <div className="w-transfer-audit-line">
                        Admin xử lý: <strong>{req.reviewedByName}</strong>
                        {req.reviewedAt ? ` lúc ${new Date(req.reviewedAt).toLocaleString('vi-VN')}` : ''}
                        {req.reviewNote ? ` — "${req.reviewNote}"` : ''}
                      </div>
                    )}
                  </div>
                )}

                {isPending && isAdmin && (
                  <div
                    className="w-transfer-actions"
                    onClick={(e) => e.stopPropagation()}
                  >
                    <button
                      type="button"
                      className="w-transfer-btn-reject"
                      onClick={() => openReviewModal(req, 'REJECT')}
                    >
                      <X size={14} /> Từ chối
                    </button>
                    <button
                      type="button"
                      className="w-transfer-btn-approve"
                      onClick={() => openReviewModal(req, 'APPROVE')}
                    >
                      <Check size={14} /> Chấp nhận chuyển qua kho
                    </button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}

      {/* Review Modal */}
      {reviewingReq && (
        <div className="w-modal-overlay" onClick={() => setReviewingReq(null)}>
          <div className="w-modal-card small" onClick={(e) => e.stopPropagation()}>
            <div className="modal-header">
              <h3 style={{ margin: 0 }}>
                {reviewAction === 'APPROVE' ? 'Chấp nhận chuyển biến tần vào kho' : 'Từ chối yêu cầu chuyển kho'}
              </h3>
              <button type="button" className="close-modal-btn" onClick={() => setReviewingReq(null)}>
                <X size={20} />
              </button>
            </div>
            <form onSubmit={handleConfirmReview} className="modal-form">
              <div className="w-transfer-summary-box">
                <div className="w-transfer-summary-row">
                  <strong>Đơn hàng:</strong>
                  <span style={{ fontFamily: 'monospace', fontWeight: 700, color: '#1d4ed8' }}>
                    {reviewingReq.orderCode}
                  </span>
                </div>
                <div className="w-transfer-summary-row">
                  <strong>Biến tần:</strong>
                  <span>{reviewingReq.inverterName}</span>
                </div>
                {reviewingReq.serialNumber && (
                  <div className="w-transfer-summary-row">
                    <strong>S/N:</strong>
                    <span style={{ fontFamily: 'monospace' }}>{reviewingReq.serialNumber}</span>
                  </div>
                )}
              </div>

              {reviewAction === 'APPROVE' && (
                <>
                  <div className="form-group">
                    <label>Vị trí lưu kho (Kệ / Ngăn)</label>
                    <input
                      type="text"
                      list="approve-loc-list"
                      value={targetLocation}
                      onChange={(e) => setTargetLocation(e.target.value)}
                      placeholder="VD: KHO-BT1"
                    />
                    <datalist id="approve-loc-list">
                      {locations.map((loc) => (
                        <option key={loc.id} value={loc.code}>{loc.name}</option>
                      ))}
                    </datalist>
                  </div>
                  <div className="form-group">
                    <label>Tình trạng khi nhập kho</label>
                    <select value={conditionStatus} onChange={(e) => setConditionStatus(e.target.value)}>
                      {CONDITION_OPTIONS.map((opt) => (
                        <option key={opt.value} value={opt.value}>{opt.label}</option>
                      ))}
                    </select>
                  </div>
                </>
              )}

              <div className="form-group">
                <label>{reviewAction === 'APPROVE' ? 'Ghi chú duyệt (tùy chọn)' : 'Lý do từ chối *'}</label>
                <textarea
                  rows={3}
                  required={reviewAction === 'REJECT'}
                  value={reviewNote}
                  onChange={(e) => setReviewNote(e.target.value)}
                  placeholder={reviewAction === 'APPROVE' ? 'Ghi chú kiểm nhận kho...' : 'Nhập lý do từ chối yêu cầu chuyển kho...'}
                />
              </div>

              <div className="modal-actions-footer">
                <button type="button" className="btn-cancel" onClick={() => setReviewingReq(null)} disabled={submitting}>
                  Hủy
                </button>
                <button
                  type="submit"
                  className="btn-submit"
                  disabled={submitting}
                  style={reviewAction === 'REJECT' ? { backgroundColor: '#dc2626' } : { backgroundColor: '#16a34a' }}
                >
                  {submitting
                    ? 'Đang xử lý...'
                    : reviewAction === 'APPROVE'
                      ? 'Xác nhận nhập kho'
                      : 'Xác nhận từ chối'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
