import React, { useState } from 'react';
import { Check, X, Clock, CheckCircle2, AlertTriangle, MapPin, QrCode, Zap } from '@/components/icons';
import { getJsonAuthHeaders } from '../../utils/auth';
import type { InverterTransferRequest, LocationInfo } from '../../types/warehouse';
import { getInverterConditionLabel } from './InverterListPanel';

interface InverterTransferRequestsPanelProps {
  requests: InverterTransferRequest[];
  loading: boolean;
  isAdmin: boolean;
  locations: LocationInfo[];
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
    <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
        <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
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
              style={{
                padding: '6px 12px',
                borderRadius: '999px',
                border: statusFilter === tab.id ? '1.5px solid #0284c7' : '1px solid #cbd5e1',
                backgroundColor: statusFilter === tab.id ? '#e0f2fe' : '#ffffff',
                color: statusFilter === tab.id ? '#0369a1' : '#475569',
                fontWeight: 600,
                fontSize: '0.82rem',
                cursor: 'pointer',
              }}
            >
              {tab.label}
            </button>
          ))}
        </div>
        {!isAdmin && (
          <span style={{ fontSize: '0.8rem', color: '#64748b' }}>
            Chỉ tài khoản Admin mới có quyền duyệt yêu cầu chuyển kho.
          </span>
        )}
      </div>

      {loading ? (
        <div style={{ padding: '28px', textAlign: 'center', color: '#64748b' }}>Đang tải danh sách yêu cầu...</div>
      ) : filtered.length === 0 ? (
        <div style={{ padding: '36px 20px', textAlign: 'center', color: '#64748b', background: '#f8fafc', borderRadius: '12px', border: '1px dashed #cbd5e1' }}>
          <Zap size={32} style={{ opacity: 0.35, marginBottom: '6px' }} />
          <div style={{ fontWeight: 600 }}>Không có yêu cầu chuyển kho nào</div>
        </div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
          {filtered.map((req) => {
            const isPending = req.status === 'PENDING';
            const isApproved = req.status === 'APPROVED';
            return (
              <div
                key={req.id}
                style={{
                  backgroundColor: '#ffffff',
                  border: isPending ? '1.5px solid #f59e0b' : '1px solid #e2e8f0',
                  borderRadius: '12px',
                  padding: '14px',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '8px',
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '8px', flexWrap: 'wrap' }}>
                  <div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                      <span style={{ fontFamily: 'monospace', fontWeight: 800, color: '#1d4ed8', fontSize: '0.88rem' }}>
                        {req.orderCode}
                      </span>
                      <strong style={{ color: '#0f172a', fontSize: '0.96rem' }}>{req.inverterName}</strong>
                    </div>
                    <div style={{ fontSize: '0.82rem', color: '#475569', marginTop: '2px' }}>
                      {[req.brand, req.powerRating, req.voltageSpec].filter(Boolean).join(' · ')}
                      {req.serialNumber ? ` · S/N: ${req.serialNumber}` : ''}
                    </div>
                  </div>

                  <span
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '4px',
                      padding: '3px 10px',
                      borderRadius: '999px',
                      fontSize: '0.76rem',
                      fontWeight: 700,
                      backgroundColor: isPending ? '#fef3c7' : isApproved ? '#dcfce7' : '#fee2e2',
                      color: isPending ? '#b45309' : isApproved ? '#15803d' : '#b91c1c',
                    }}
                  >
                    {isPending ? <Clock size={12} /> : isApproved ? <CheckCircle2 size={12} /> : <AlertTriangle size={12} />}
                    {isPending ? 'Chờ Admin duyệt' : isApproved ? 'Đã chuyển vào kho' : 'Đã từ chối'}
                  </span>
                </div>

                <div style={{ fontSize: '0.82rem', color: '#334155', display: 'flex', flexWrap: 'wrap', gap: '12px' }}>
                  {req.customerName && (
                    <span>
                      Khách hàng: <strong>{req.customerName}</strong>
                      {req.customerPhone ? ` (${req.customerPhone})` : ''}
                    </span>
                  )}
                  {req.receivedDate && (
                    <span>
                      Ngày nhận: <strong>{new Date(req.receivedDate).toLocaleDateString('vi-VN')}</strong>
                    </span>
                  )}
                  <span>Người yêu cầu: <strong>{req.requestedByName}</strong></span>
                  <span>Tình trạng: <strong>{getInverterConditionLabel(req.conditionStatus)}</strong></span>
                  {req.targetLocation && (
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: '3px' }}>
                      <MapPin size={13} /> Vị trí: <strong>{req.targetLocation}</strong>
                    </span>
                  )}
                  <span style={{ color: '#64748b' }}>
                    {new Date(req.requestedAt).toLocaleString('vi-VN')}
                  </span>
                </div>

                {req.reason && (
                  <div style={{ fontSize: '0.83rem', color: '#334155', background: '#f8fafc', padding: '8px 10px', borderRadius: '8px' }}>
                    <strong>Lý do:</strong> {req.reason}
                    {req.note ? ` · Ghi chú: ${req.note}` : ''}
                  </div>
                )}

                {req.createdInverterQrCode && (
                  <div style={{ fontSize: '0.82rem', color: '#0369a1', display: 'inline-flex', alignItems: 'center', gap: '5px', fontWeight: 700 }}>
                    <QrCode size={14} /> Mã QR trong kho: {req.createdInverterQrCode}
                  </div>
                )}

                {req.reviewedByName && (
                  <div style={{ fontSize: '0.8rem', color: '#64748b' }}>
                    Admin xử lý: <strong>{req.reviewedByName}</strong>
                    {req.reviewedAt ? ` lúc ${new Date(req.reviewedAt).toLocaleString('vi-VN')}` : ''}
                    {req.reviewNote ? ` — "${req.reviewNote}"` : ''}
                  </div>
                )}

                {isPending && isAdmin && (
                  <div style={{ display: 'flex', gap: '8px', justifyContent: 'flex-end', marginTop: '4px' }}>
                    <button
                      type="button"
                      onClick={() => openReviewModal(req, 'REJECT')}
                      style={{
                        backgroundColor: '#ffffff',
                        color: '#dc2626',
                        border: '1px solid #fecaca',
                        borderRadius: '8px',
                        padding: '6px 12px',
                        fontWeight: 600,
                        fontSize: '0.84rem',
                        cursor: 'pointer',
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '5px',
                      }}
                    >
                      <X size={14} /> Từ chối
                    </button>
                    <button
                      type="button"
                      onClick={() => openReviewModal(req, 'APPROVE')}
                      style={{
                        backgroundColor: '#16a34a',
                        color: '#ffffff',
                        border: 'none',
                        borderRadius: '8px',
                        padding: '6px 14px',
                        fontWeight: 700,
                        fontSize: '0.84rem',
                        cursor: 'pointer',
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: '5px',
                      }}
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
              <div style={{ background: '#f8fafc', padding: '10px', borderRadius: '8px', fontSize: '0.84rem', marginBottom: '10px' }}>
                <div><strong>Đơn hàng:</strong> {reviewingReq.orderCode}</div>
                <div><strong>Biến tần:</strong> {reviewingReq.inverterName}</div>
                {reviewingReq.serialNumber && <div><strong>S/N:</strong> {reviewingReq.serialNumber}</div>}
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
                  rows={2}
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
