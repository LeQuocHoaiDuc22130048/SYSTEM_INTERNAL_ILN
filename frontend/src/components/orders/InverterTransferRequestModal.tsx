import React, { useState, useEffect } from 'react';
import { X, Zap, MapPin, Send } from '@/components/icons';
import { getAuthHeaders, getJsonAuthHeaders } from '../../utils/auth';
import type { RepairOrder } from '../../types/orders';
import type { InverterTransferRequest, LocationInfo } from '../../types/warehouse';

interface InverterTransferRequestModalProps {
  isOpen: boolean;
  order: RepairOrder;
  onClose: () => void;
  onSuccess: (created: InverterTransferRequest) => void;
  showToast?: (msg: string) => void;
}

const CONDITION_OPTIONS = [
  { value: 'REPAIRED', label: 'Đã sửa chữa (Hoạt động tốt)' },
  { value: 'LIKENEW', label: 'Likenew (Như mới)' },
  { value: 'NEW', label: 'Mới 100%' },
  { value: 'USED', label: 'Đã qua sử dụng' },
  { value: 'FAULTY', label: 'Đang lỗi / chờ xử lý' },
  { value: 'SCRAP', label: 'Xác máy / lấy linh kiện' },
];

export const InverterTransferRequestModal: React.FC<InverterTransferRequestModalProps> = ({
  isOpen,
  order,
  onClose,
  onSuccess,
  showToast,
}) => {
  const primaryDevice = order.devices?.[0];
  const [inverterName, setInverterName] = useState('');
  const [brand, setBrand] = useState('');
  const [model, setModel] = useState('');
  const [powerRating, setPowerRating] = useState('');
  const [voltageSpec, setVoltageSpec] = useState('');
  const [serialNumber, setSerialNumber] = useState('');
  const [conditionStatus, setConditionStatus] = useState('REPAIRED');
  const [targetLocation, setTargetLocation] = useState('');
  const [reason, setReason] = useState('');
  const [note, setNote] = useState('');
  const [locations, setLocations] = useState<LocationInfo[]>([]);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    if (!isOpen) return;
    setInverterName(primaryDevice?.deviceName || order.deviceName || '');
    setModel(primaryDevice?.deviceType || '');
    setSerialNumber(primaryDevice?.serialNumber || order.serialNumber || '');
    setBrand('');
    setPowerRating('');
    setVoltageSpec('');
    setConditionStatus('REPAIRED');
    setTargetLocation('');
    setReason('');
    setNote('');
    setError('');

    fetch('/api/v1/parts/locations', { headers: getAuthHeaders() })
      .then((r) => (r.ok ? r.json() : null))
      .then((json) => {
        if (Array.isArray(json?.data)) setLocations(json.data);
      })
      .catch(() => {});
  }, [isOpen, order, primaryDevice]);

  if (!isOpen) return null;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!serialNumber.trim()) {
      setError('Số Serial (S/N) biến tần không được để trống');
      return;
    }
    if (!inverterName.trim()) {
      setError('Vui lòng nhập tên biến tần');
      return;
    }
    setSubmitting(true);
    setError('');
    try {
      const res = await fetch('/api/v1/inverters/transfer-requests', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          repairOrderId: order.id,
          inverterName: inverterName.trim(),
          brand: brand.trim() || undefined,
          model: model.trim() || undefined,
          powerRating: powerRating.trim() || undefined,
          voltageSpec: voltageSpec.trim() || undefined,
          serialNumber: serialNumber.trim() || undefined,
          conditionStatus,
          targetLocation: targetLocation.trim() || undefined,
          reason: reason.trim() || undefined,
          note: note.trim() || undefined,
        }),
      });
      const json = await res.json().catch(() => ({}));
      if (res.ok && json?.data) {
        showToast?.('Đã gửi yêu cầu chuyển biến tần qua kho! Admin sẽ nhận thông báo để duyệt.');
        onSuccess(json.data);
        onClose();
      } else {
        setError(json?.message || 'Không thể gửi yêu cầu chuyển kho');
      }
    } catch {
      setError('Lỗi kết nối máy chủ khi gửi yêu cầu chuyển kho');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="modal-overlay" onClick={onClose} style={{ zIndex: 1200 }}>
      <div
        className="modal-content"
        onClick={(e) => e.stopPropagation()}
        style={{ maxWidth: '580px', width: '94vw', maxHeight: '90vh', overflowY: 'auto' }}
      >
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <Zap size={20} style={{ color: '#0284c7' }} />
            <h3 style={{ margin: 0 }}>Yêu cầu chuyển biến tần qua Kho</h3>
          </div>
          <button type="button" className="modal-close-btn" onClick={onClose}>
            <X size={20} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
          <div
            style={{
              backgroundColor: '#eff6ff',
              border: '1px solid #bfdbfe',
              borderRadius: '8px',
              padding: '10px 12px',
              fontSize: '0.84rem',
              color: '#1e40af',
            }}
          >
            Đơn sửa chữa: <strong>{order.orderCode}</strong>
            {order.customerName ? ` · Khách hàng: ${order.customerName}` : ''}
            {order.customerPhone ? ` (${order.customerPhone})` : ''}
            {order.createdAt ? ` · Ngày nhận: ${new Date(order.createdAt).toLocaleDateString('vi-VN')}` : ''}
            {' '}— Toàn bộ thông tin đơn hàng, khách hàng và ngày nhận sẽ được tự động ánh xạ sang <strong>Kho Biến Tần</strong> khi Admin duyệt.
          </div>

          {error && (
            <div style={{ backgroundColor: '#fef2f2', border: '1px solid #fecaca', color: '#b91c1c', padding: '8px 12px', borderRadius: '8px', fontSize: '0.85rem' }}>
              {error}
            </div>
          )}

          <div className="form-group">
            <label>Tên biến tần *</label>
            <input
              type="text"
              required
              value={inverterName}
              onChange={(e) => setInverterName(e.target.value)}
              placeholder="VD: Biến tần Delta VFD-E 7.5kW"
            />
          </div>

          <div className="form-group">
            <label>Hãng sản xuất</label>
            <input
              type="text"
              value={brand}
              onChange={(e) => setBrand(e.target.value)}
              placeholder="VD: Delta, Yaskawa, ABB, Fuji..."
            />
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
            <div className="form-group">
              <label>Công suất</label>
              <input
                type="text"
                value={powerRating}
                onChange={(e) => setPowerRating(e.target.value)}
                placeholder="VD: 7.5kW, 15kW"
              />
            </div>
            <div className="form-group">
              <label>Điện áp</label>
              <input
                type="text"
                value={voltageSpec}
                onChange={(e) => setVoltageSpec(e.target.value)}
                placeholder="VD: 3P 380V, 1P 220V"
              />
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
            <div className="form-group">
              <label>Số Serial (S/N — Bắt buộc, dùng làm mã QR) *</label>
              <input
                type="text"
                required
                value={serialNumber}
                onChange={(e) => setSerialNumber(e.target.value)}
                placeholder="Nhập số S/N biến tần"
              />
            </div>
            <div className="form-group">
              <label>Tình trạng biến tần</label>
              <select value={conditionStatus} onChange={(e) => setConditionStatus(e.target.value)}>
                {CONDITION_OPTIONS.map((opt) => (
                  <option key={opt.value} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="form-group">
            <label style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
              <MapPin size={14} /> Vị trí dự kiến trong Kho Biến Tần
            </label>
            <input
              type="text"
              list="transfer-location-suggestions"
              value={targetLocation}
              onChange={(e) => setTargetLocation(e.target.value)}
              placeholder="Chọn kệ kho có sẵn hoặc nhập mã vị trí mới (VD: KHO-BT1)"
            />
            <datalist id="transfer-location-suggestions">
              {locations.map((loc) => (
                <option key={loc.id} value={loc.code}>
                  {loc.name}
                </option>
              ))}
            </datalist>
          </div>

          <div className="form-group">
            <label>Lý do chuyển qua kho *</label>
            <textarea
              required
              rows={2}
              value={reason}
              onChange={(e) => setReason(e.target.value)}
              placeholder="VD: Khách thanh lý/đổi máy mới, chuyển vào kho biến tần likenew hoặc lưu kho dự phòng..."
            />
          </div>

          <div className="form-group">
            <label>Ghi chú kỹ thuật (tùy chọn)</label>
            <textarea
              rows={2}
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Tình trạng test tải, phụ kiện kèm theo..."
            />
          </div>

          <div className="modal-footer" style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '6px' }}>
            <button type="button" className="btn-secondary" onClick={onClose} disabled={submitting}>
              Hủy
            </button>
            <button
              type="submit"
              className="btn-primary"
              disabled={submitting}
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <Send size={15} />
              {submitting ? 'Đang gửi...' : 'Gửi yêu cầu cho Admin duyệt'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
