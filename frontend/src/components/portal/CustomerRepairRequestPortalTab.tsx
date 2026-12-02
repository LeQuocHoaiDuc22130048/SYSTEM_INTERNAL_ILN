import React, { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  Camera,
  CheckCircle2,
  Clock,
  FilePlus2,
  History,
  RefreshCw,
  Send,
  Trash2,
  Wrench,
  XCircle,
} from '@/components/icons';
import type { CustomerRepairRequest } from '../../types/customerRepairRequest';
import {
  cancelMyRepairRequest,
  createMyRepairRequest,
  getMyRepairRequests,
  uploadMyRepairRequestImage,
} from '../../utils/customerRepairRequestApi';
import './CustomerFeedbackPortalTab.css';

interface CustomerRepairRequestPortalTabProps {
  onPreviewImage?: (url: string, caption?: string) => void;
  onOpenOrderById?: (orderId: string) => void;
}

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

export const CustomerRepairRequestPortalTab: React.FC<CustomerRepairRequestPortalTabProps> = ({
  onPreviewImage,
  onOpenOrderById,
}) => {
  const [viewMode, setViewMode] = useState<'CREATE' | 'HISTORY'>('CREATE');
  const [requests, setRequests] = useState<CustomerRepairRequest[]>([]);
  const [loading, setLoading] = useState(false);

  // Form state
  const [deviceName, setDeviceName] = useState('');
  const [deviceType, setDeviceType] = useState('');
  const [serialNumber, setSerialNumber] = useState('');
  const [issueDescription, setIssueDescription] = useState('');
  const [priority, setPriority] = useState<'NORMAL' | 'URGENT'>('NORMAL');
  const [images, setImages] = useState<string[]>([]);
  const [uploading, setUploading] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);

  const loadHistory = useCallback(async () => {
    setLoading(true);
    const res = await getMyRepairRequests(50);
    if (res.success && res.data) {
      setRequests(res.data);
    }
    setLoading(false);
  }, []);

  useEffect(() => {
    void loadHistory();
  }, [loadHistory]);

  const handleImageSelect = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = e.target.files;
    if (!files || files.length === 0) return;
    setUploading(true);
    setErrorMsg(null);
    const uploaded: string[] = [];
    for (let i = 0; i < files.length; i++) {
      const res = await uploadMyRepairRequestImage(files[i]);
      if (res.success && res.data) {
        uploaded.push(res.data);
      } else {
        setErrorMsg(res.message || 'Không thể tải một số ảnh lên');
      }
    }
    if (uploaded.length > 0) {
      setImages((prev) => [...prev, ...uploaded].slice(0, 6));
    }
    setUploading(false);
    e.target.value = '';
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!deviceName.trim() || !issueDescription.trim()) {
      setErrorMsg('Vui lòng nhập đầy đủ Tên thiết bị và Mô tả tình trạng lỗi.');
      return;
    }
    setSubmitting(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    const res = await createMyRepairRequest({
      deviceName: deviceName.trim(),
      deviceType: deviceType.trim() || undefined,
      serialNumber: serialNumber.trim() || undefined,
      issueDescription: issueDescription.trim(),
      priority,
      images,
    });
    setSubmitting(false);
    if (res.success && res.data) {
      setSuccessMsg(
        res.message ||
          `Đã gửi yêu cầu ${res.data.requestCode}. Quản lý sẽ kiểm tra và tiếp nhận tạo đơn sớm nhất.`
      );
      setDeviceName('');
      setDeviceType('');
      setSerialNumber('');
      setIssueDescription('');
      setPriority('NORMAL');
      setImages([]);
      await loadHistory();
      setViewMode('HISTORY');
    } else {
      setErrorMsg(res.message || 'Không thể gửi yêu cầu sửa chữa');
    }
  };

  const handleCancel = async (req: CustomerRepairRequest) => {
    if (!window.confirm(`Bạn muốn hủy yêu cầu sửa chữa ${req.requestCode}?`)) return;
    const res = await cancelMyRepairRequest(req.id);
    if (res.success) {
      await loadHistory();
    } else {
      setErrorMsg(res.message || 'Không thể hủy yêu cầu');
    }
  };

  const renderStatusPill = (req: CustomerRepairRequest) => {
    if (req.status === 'APPROVED') {
      return (
        <span
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 4,
            padding: '3px 10px',
            borderRadius: 999,
            background: '#dcfce7',
            color: '#166534',
            fontSize: '0.76rem',
            fontWeight: 700,
          }}
        >
          <CheckCircle2 size={13} />
          {req.statusLabel}
        </span>
      );
    }
    if (req.status === 'REJECTED') {
      return (
        <span
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 4,
            padding: '3px 10px',
            borderRadius: 999,
            background: '#fee2e2',
            color: '#991b1b',
            fontSize: '0.76rem',
            fontWeight: 700,
          }}
        >
          <XCircle size={13} />
          {req.statusLabel}
        </span>
      );
    }
    if (req.status === 'CANCELLED') {
      return (
        <span
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 4,
            padding: '3px 10px',
            borderRadius: 999,
            background: '#e2e8f0',
            color: '#475569',
            fontSize: '0.76rem',
            fontWeight: 700,
          }}
        >
          {req.statusLabel}
        </span>
      );
    }
    return (
      <span
        style={{
          display: 'inline-flex',
          alignItems: 'center',
          gap: 4,
          padding: '3px 10px',
          borderRadius: 999,
          background: '#fef3c7',
          color: '#92400e',
          fontSize: '0.76rem',
          fontWeight: 700,
        }}
      >
        <Clock size={13} />
        {req.statusLabel}
      </span>
    );
  };

  return (
    <div className="cfb-portal-container">
      <div className="cfb-mode-switcher">
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'CREATE' ? 'active' : ''}`}
          onClick={() => setViewMode('CREATE')}
        >
          <FilePlus2 size={16} />
          <span>Gửi yêu cầu sửa chữa mới</span>
        </button>
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'HISTORY' ? 'active' : ''}`}
          onClick={() => {
            setViewMode('HISTORY');
            void loadHistory();
          }}
        >
          <History size={16} />
          <span>Yêu cầu đã gửi ({requests.length})</span>
        </button>
      </div>

      {successMsg && (
        <div
          style={{
            padding: '10px 14px',
            borderRadius: 12,
            background: '#ecfdf5',
            border: '1px solid #a7f3d0',
            color: '#065f46',
            fontSize: '0.84rem',
            fontWeight: 600,
            marginBottom: 14,
            display: 'flex',
            alignItems: 'center',
            gap: 8,
          }}
        >
          <CheckCircle2 size={16} />
          <span>{successMsg}</span>
        </div>
      )}

      {errorMsg && (
        <div
          style={{
            padding: '10px 14px',
            borderRadius: 12,
            background: '#fef2f2',
            border: '1px solid #fecaca',
            color: '#991b1b',
            fontSize: '0.84rem',
            fontWeight: 600,
            marginBottom: 14,
          }}
        >
          {errorMsg}
        </div>
      )}

      {viewMode === 'CREATE' ? (
        <form onSubmit={handleSubmit} className="cfb-form-card">
          <div style={{ marginBottom: 16 }}>
            <h3 style={{ margin: '0 0 4px', fontSize: '1.05rem', color: '#0f172a', display: 'flex', alignItems: 'center', gap: 8 }}>
              <Wrench size={18} color="#25437a" />
              Gửi yêu cầu sửa chữa thiết bị mới
            </h3>
            <p style={{ margin: 0, fontSize: '0.82rem', color: '#64748b' }}>
              Mô tả thiết bị và tình trạng lỗi. Quản lý kỹ thuật sẽ kiểm tra, duyệt tiếp nhận và tự động mở đơn sửa chữa cho bạn theo dõi tiến độ.
            </p>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 12 }}>
            <div className="cfb-field">
              <label className="cfb-label">Tên thiết bị cần sửa *</label>
              <input
                type="text"
                className="cfb-input"
                required
                placeholder="VD: Biến tần Huawei SUN2000-100KTL"
                value={deviceName}
                onChange={(e) => setDeviceName(e.target.value)}
              />
            </div>
            <div className="cfb-field">
              <label className="cfb-label">Loại thiết bị (tùy chọn)</label>
              <input
                type="text"
                className="cfb-input"
                placeholder="VD: Biến tần hòa lưới / Hybrid / Inverter"
                value={deviceType}
                onChange={(e) => setDeviceType(e.target.value)}
              />
            </div>
            <div className="cfb-field">
              <label className="cfb-label">Số Serial (S/N) (tùy chọn)</label>
              <input
                type="text"
                className="cfb-input"
                placeholder="VD: SN-2026001234"
                value={serialNumber}
                onChange={(e) => setSerialNumber(e.target.value)}
              />
            </div>
          </div>

          <div className="cfb-field" style={{ marginTop: 12 }}>
            <label className="cfb-label">Mô tả tình trạng / mã lỗi gặp phải *</label>
            <textarea
              className="cfb-textarea"
              rows={4}
              required
              placeholder="Mô tả chi tiết lỗi: báo mã lỗi gì trên màn hình, mất nguồn, không hòa lưới, có mùi khét..."
              value={issueDescription}
              onChange={(e) => setIssueDescription(e.target.value)}
            />
          </div>

          <div className="cfb-field" style={{ marginTop: 12 }}>
            <label className="cfb-label">Mức độ ưu tiên</label>
            <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
              <button
                type="button"
                onClick={() => setPriority('NORMAL')}
                style={{
                  padding: '8px 14px',
                  borderRadius: 10,
                  border: priority === 'NORMAL' ? '2px solid #25437a' : '1px solid #cbd5e1',
                  background: priority === 'NORMAL' ? '#eff6ff' : '#ffffff',
                  color: '#0f172a',
                  fontWeight: 600,
                  fontSize: '0.82rem',
                  cursor: 'pointer',
                }}
              >
                Bình thường
              </button>
              <button
                type="button"
                onClick={() => setPriority('URGENT')}
                style={{
                  padding: '8px 14px',
                  borderRadius: 10,
                  border: priority === 'URGENT' ? '2px solid #dc2626' : '1px solid #cbd5e1',
                  background: priority === 'URGENT' ? '#fef2f2' : '#ffffff',
                  color: priority === 'URGENT' ? '#b91c1c' : '#0f172a',
                  fontWeight: 700,
                  fontSize: '0.82rem',
                  cursor: 'pointer',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 6,
                }}
              >
                <AlertTriangle size={14} />
                Khẩn cấp (máy dừng sản xuất)
              </button>
            </div>
          </div>

          <div className="cfb-field" style={{ marginTop: 12 }}>
            <label className="cfb-label">Ảnh chụp hiện trạng / tem máy / màn hình báo lỗi (tối đa 6 ảnh)</label>
            <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap', alignItems: 'center' }}>
              <label
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 6,
                  padding: '8px 14px',
                  borderRadius: 10,
                  border: '1px dashed #94a3b8',
                  background: '#f8fafc',
                  cursor: uploading ? 'not-allowed' : 'pointer',
                  fontSize: '0.82rem',
                  fontWeight: 600,
                  color: '#334155',
                }}
              >
                <Camera size={15} />
                {uploading ? 'Đang tải ảnh...' : 'Chọn ảnh đính kèm'}
                <input
                  type="file"
                  accept="image/*"
                  multiple
                  disabled={uploading || images.length >= 6}
                  style={{ display: 'none' }}
                  onChange={handleImageSelect}
                />
              </label>

              {images.map((url, idx) => (
                <div
                  key={`${url}-${idx}`}
                  style={{ position: 'relative', width: 64, height: 64, borderRadius: 10, overflow: 'hidden', border: '1px solid #cbd5e1' }}
                >
                  <img
                    src={url}
                    alt={`Ảnh ${idx + 1}`}
                    style={{ width: '100%', height: '100%', objectFit: 'cover', cursor: 'pointer' }}
                    onClick={() => onPreviewImage?.(url, `Ảnh yêu cầu sửa chữa #${idx + 1}`)}
                  />
                  <button
                    type="button"
                    onClick={() => setImages((prev) => prev.filter((_, i) => i !== idx))}
                    style={{
                      position: 'absolute',
                      top: 2,
                      right: 2,
                      width: 20,
                      height: 20,
                      borderRadius: '50%',
                      border: 'none',
                      background: 'rgba(15,23,42,0.72)',
                      color: '#fff',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      cursor: 'pointer',
                    }}
                    title="Xóa ảnh"
                  >
                    <Trash2 size={11} />
                  </button>
                </div>
              ))}
            </div>
          </div>

          <div style={{ marginTop: 18, display: 'flex', justifyContent: 'flex-end' }}>
            <button
              type="submit"
              className="cfb-submit-btn"
              disabled={submitting || uploading}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}
            >
              <Send size={15} />
              <span>{submitting ? 'Đang gửi yêu cầu...' : 'Gửi yêu cầu sửa chữa'}</span>
            </button>
          </div>
        </form>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <strong style={{ fontSize: '0.92rem', color: '#0f172a' }}>
              Danh sách yêu cầu sửa chữa của bạn ({requests.length})
            </strong>
            <button
              type="button"
              onClick={() => void loadHistory()}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                padding: '6px 12px',
                borderRadius: 8,
                border: '1px solid #cbd5e1',
                background: '#fff',
                fontSize: '0.8rem',
                cursor: 'pointer',
              }}
            >
              <RefreshCw size={13} className={loading ? 'animate-spin' : ''} />
              Làm mới
            </button>
          </div>

          {loading ? (
            <div className="cfb-form-card" style={{ textAlign: 'center', color: '#64748b' }}>
              Đang tải danh sách yêu cầu...
            </div>
          ) : requests.length === 0 ? (
            <div className="cfb-form-card" style={{ textAlign: 'center', color: '#64748b' }}>
              Bạn chưa gửi yêu cầu sửa chữa nào.
            </div>
          ) : (
            requests.map((req) => (
              <div
                key={req.id}
                className="cfb-form-card"
                style={{ display: 'flex', flexDirection: 'column', gap: 8 }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 8 }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
                    <span
                      style={{
                        fontFamily: 'monospace',
                        fontWeight: 700,
                        fontSize: '0.8rem',
                        padding: '2px 8px',
                        borderRadius: 6,
                        background: '#eef2f8',
                        color: '#25437a',
                      }}
                    >
                      {req.requestCode}
                    </span>
                    {req.urgent && (
                      <span
                        style={{
                          padding: '2px 8px',
                          borderRadius: 999,
                          background: '#fee2e2',
                          color: '#b91c1c',
                          fontSize: '0.72rem',
                          fontWeight: 700,
                        }}
                      >
                        KHẨN CẤP
                      </span>
                    )}
                    <span style={{ fontSize: '0.76rem', color: '#64748b' }}>
                      Gửi lúc {formatDateTime(req.createdAt)}
                    </span>
                  </div>
                  {renderStatusPill(req)}
                </div>

                <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '0.94rem' }}>
                  {req.deviceName}
                  {req.deviceType ? ` • ${req.deviceType}` : ''}
                  {req.serialNumber ? ` (S/N: ${req.serialNumber})` : ''}
                </div>

                <div style={{ fontSize: '0.84rem', color: '#334155', whiteSpace: 'pre-wrap' }}>
                  {req.issueDescription}
                </div>

                {req.images && req.images.length > 0 && (
                  <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', marginTop: 4 }}>
                    {req.images.map((url, idx) => (
                      <img
                        key={`${req.id}-img-${idx}`}
                        src={url}
                        alt={`Ảnh #${idx + 1}`}
                        style={{
                          width: 60,
                          height: 60,
                          objectFit: 'cover',
                          borderRadius: 8,
                          border: '1px solid #cbd5e1',
                          cursor: 'pointer',
                        }}
                        onClick={() => onPreviewImage?.(url, `${req.requestCode} - Ảnh #${idx + 1}`)}
                      />
                    ))}
                  </div>
                )}

                {req.status === 'APPROVED' && req.linkedOrderCode && (
                  <div
                    style={{
                      padding: '8px 12px',
                      borderRadius: 8,
                      background: '#f0fdf4',
                      border: '1px solid #bbf7d0',
                      fontSize: '0.82rem',
                      color: '#166534',
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      flexWrap: 'wrap',
                      gap: 8,
                    }}
                  >
                    <span>
                      Đã duyệt tiếp nhận thành đơn sửa chữa <strong>{req.linkedOrderCode}</strong>
                      {req.reviewNote ? ` • Ghi chú: ${req.reviewNote}` : ''}
                    </span>
                    {req.linkedOrderId && onOpenOrderById && (
                      <button
                        type="button"
                        onClick={() => onOpenOrderById(req.linkedOrderId!)}
                        style={{
                          padding: '5px 10px',
                          borderRadius: 8,
                          border: 'none',
                          background: '#15803d',
                          color: '#fff',
                          fontWeight: 600,
                          fontSize: '0.78rem',
                          cursor: 'pointer',
                        }}
                      >
                        Xem tiến độ đơn →
                      </button>
                    )}
                  </div>
                )}

                {req.status === 'REJECTED' && req.rejectionReason && (
                  <div
                    style={{
                      padding: '8px 12px',
                      borderRadius: 8,
                      background: '#fef2f2',
                      border: '1px solid #fecaca',
                      fontSize: '0.82rem',
                      color: '#991b1b',
                    }}
                  >
                    <strong>Lý do từ chối:</strong> {req.rejectionReason}
                  </div>
                )}

                {req.status === 'PENDING' && (
                  <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
                    <button
                      type="button"
                      onClick={() => void handleCancel(req)}
                      style={{
                        padding: '6px 12px',
                        borderRadius: 8,
                        border: '1px solid #fca5a5',
                        background: '#fff',
                        color: '#b91c1c',
                        fontSize: '0.78rem',
                        fontWeight: 600,
                        cursor: 'pointer',
                      }}
                    >
                      Hủy yêu cầu
                    </button>
                  </div>
                )}
              </div>
            ))
          )}
        </div>
      )}
    </div>
  );
};
