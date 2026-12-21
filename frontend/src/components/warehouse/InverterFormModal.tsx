import React, { useState, useEffect } from 'react';
import { X, Zap, Search, User } from '@/components/icons';
import { getJsonAuthHeaders } from '../../utils/auth';
import { getCustomers } from '../../utils/customerApi';
import type { Customer } from '../../types/customer';
import type { Inverter, LocationInfo } from '../../types/warehouse';

interface InverterFormModalProps {
  isOpen: boolean;
  editingInverter: Inverter | null;
  locations: LocationInfo[];
  onClose: () => void;
  onSuccess: (createdOrUpdated: Inverter[]) => void;
  showToast: (msg: string) => void;
}

const CONDITION_OPTIONS = [
  { value: 'NEW', label: 'Mới 100%' },
  { value: 'LIKENEW', label: 'Likenew' },
  { value: 'REPAIRED', label: 'Đã sửa chữa' },
  { value: 'USED', label: 'Đã qua sử dụng' },
  { value: 'FAULTY', label: 'Đang lỗi' },
  { value: 'SCRAP', label: 'Xác máy' },
];

const STATUS_OPTIONS = [
  { value: 'AVAILABLE', label: 'Sẵn sàng trong kho' },
  { value: 'MAINTENANCE', label: 'Đang kiểm tra / bảo trì' },
  { value: 'SOLD', label: 'Đã bán / bàn giao' },
  { value: 'SCRAPPED', label: 'Thanh lý / hủy' },
];

export const InverterFormModal: React.FC<InverterFormModalProps> = ({
  isOpen,
  editingInverter,
  locations,
  onClose,
  onSuccess,
  showToast,
}) => {
  const [serialNumber, setSerialNumber] = useState('');
  const [name, setName] = useState('');
  const [brand, setBrand] = useState('');
  const [powerRating, setPowerRating] = useState('');
  const [voltageSpec, setVoltageSpec] = useState('');
  const [conditionStatus, setConditionStatus] = useState('LIKENEW');
  const [status, setStatus] = useState('AVAILABLE');
  const [location, setLocation] = useState('');
  const [sourceOrderCode, setSourceOrderCode] = useState('');
  const [selectedCustomer, setSelectedCustomer] = useState<{
    id?: string;
    name: string;
    phone?: string;
    code?: string;
  } | null>(null);
  const [customerCleared, setCustomerCleared] = useState(false);
  const [customerSearch, setCustomerSearch] = useState('');
  const [customerResults, setCustomerResults] = useState<Customer[]>([]);
  const [searchingCustomers, setSearchingCustomers] = useState(false);
  const [showCustomerList, setShowCustomerList] = useState(false);
  const [receivedDate, setReceivedDate] = useState('');
  const [quantity, setQuantity] = useState<number>(1);
  const [description, setDescription] = useState('');
  const [note, setNote] = useState('');
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (!isOpen) return;
    if (editingInverter) {
      setSerialNumber(editingInverter.serialNumber || editingInverter.qrCode || '');
      setName(editingInverter.name || '');
      setBrand(editingInverter.brand || '');
      setPowerRating(editingInverter.powerRating || '');
      setVoltageSpec(editingInverter.voltageSpec || '');
      setConditionStatus(editingInverter.conditionStatus || 'LIKENEW');
      setStatus(editingInverter.status || 'AVAILABLE');
      setLocation(editingInverter.currentLocationCode || editingInverter.location || '');
      setSourceOrderCode(editingInverter.sourceOrderCode || '');
      if (editingInverter.customerId || editingInverter.customerName) {
        setSelectedCustomer({
          id: editingInverter.customerId,
          name: editingInverter.customerName || 'Khách hàng liên kết',
          phone: editingInverter.customerPhone,
        });
      } else {
        setSelectedCustomer(null);
      }
      setCustomerCleared(false);
      setCustomerSearch('');
      setShowCustomerList(false);
      setReceivedDate(editingInverter.receivedDate || '');
      setQuantity(1);
      setDescription(editingInverter.description || '');
      setNote(editingInverter.note || '');
    } else {
      setSerialNumber('');
      setName('');
      setBrand('');
      setPowerRating('');
      setVoltageSpec('');
      setConditionStatus('LIKENEW');
      setStatus('AVAILABLE');
      setLocation('');
      setSourceOrderCode('');
      setSelectedCustomer(null);
      setCustomerCleared(false);
      setCustomerSearch('');
      setShowCustomerList(false);
      setReceivedDate('');
      setQuantity(1);
      setDescription('');
      setNote('');
    }
  }, [isOpen, editingInverter]);

  useEffect(() => {
    if (!isOpen || !showCustomerList) return;
    let active = true;
    const timer = setTimeout(async () => {
      setSearchingCustomers(true);
      const res = await getCustomers({
        keyword: customerSearch.trim() || undefined,
        active: true,
        size: 15,
      });
      if (active) {
        setCustomerResults(res.success && res.data ? res.data.content : []);
        setSearchingCustomers(false);
      }
    }, 250);
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [isOpen, showCustomerList, customerSearch]);

  if (!isOpen) return null;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!serialNumber.trim()) {
      showToast('Số Serial (S/N) không được để trống');
      return;
    }

    setSubmitting(true);
    try {
      if (editingInverter) {
        const payload: Record<string, any> = {
          serialNumber: serialNumber.trim(),
          name: name.trim() || undefined,
          brand: brand.trim(),
          powerRating: powerRating.trim(),
          voltageSpec: voltageSpec.trim(),
          conditionStatus,
          location: location.trim(),
          sourceOrderCode: sourceOrderCode.trim(),
          receivedDate: receivedDate || undefined,
          description: description.trim(),
          note: note.trim(),
        };
        if (customerCleared && !selectedCustomer) {
          payload.clearCustomer = true;
        } else if (selectedCustomer?.id) {
          payload.customerId = selectedCustomer.id;
        }
        if (editingInverter.status !== 'CHECKED_OUT' && status !== 'CHECKED_OUT') {
          payload.status = status;
        }
        const res = await fetch(`/api/v1/inverters/${editingInverter.id}`, {
          method: 'PUT',
          headers: getJsonAuthHeaders(),
          body: JSON.stringify(payload),
        });
        const json = await res.json().catch(() => ({}));
        if (res.ok && json?.data) {
          showToast('Đã cập nhật thông tin biến tần!');
          onSuccess([json.data]);
          onClose();
        } else {
          showToast(json?.message || 'Cập nhật biến tần thất bại');
        }
      } else {
        const res = await fetch('/api/v1/inverters', {
          method: 'POST',
          headers: getJsonAuthHeaders(),
          body: JSON.stringify({
            serialNumber: serialNumber.trim(),
            name: name.trim() || undefined,
            brand: brand.trim() || undefined,
            powerRating: powerRating.trim() || undefined,
            voltageSpec: voltageSpec.trim() || undefined,
            conditionStatus,
            location: location.trim() || undefined,
            sourceOrderCode: sourceOrderCode.trim() || undefined,
            customerId: selectedCustomer?.id || undefined,
            receivedDate: receivedDate || undefined,
            description: description.trim() || undefined,
            note: note.trim() || undefined,
            quantity: Math.max(1, Math.min(100, quantity || 1)),
          }),
        });
        const json = await res.json().catch(() => ({}));
        if (res.ok && json?.data?.items) {
          const items: Inverter[] = json.data.items;
          showToast(`Đã thêm ${items.length} biến tần vào kho & sinh ${items.length} mã QR!`);
          onSuccess(items);
          onClose();
        } else {
          showToast(json?.message || 'Không thể thêm biến tần');
        }
      }
    } catch {
      showToast('Lỗi kết nối máy chủ');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="w-modal-overlay" onClick={onClose}>
      <div className="w-modal-card" onClick={(e) => e.stopPropagation()} style={{ maxWidth: '640px', maxHeight: '90vh', overflowY: 'auto' }}>
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <Zap size={20} style={{ color: '#0284c7' }} />
            <h3 style={{ margin: 0 }}>
              {editingInverter ? 'Chỉnh sửa biến tần' : 'Thêm biến tần mới vào kho (Bắt buộc S/N)'}
            </h3>
          </div>
          <button type="button" className="close-modal-btn" onClick={onClose}>
            <X size={20} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="modal-form">
          <div className="form-row-grid">
            <div className="form-group">
              <label>
                {!editingInverter && quantity > 1
                  ? `Số Serial (S/N) * (nhập đúng ${quantity} mã cách nhau bằng dấu phẩy)`
                  : 'Số Serial (S/N — Bắt buộc, dùng làm mã QR) *'}
              </label>
              <input
                type="text"
                required
                value={serialNumber}
                onChange={(e) => setSerialNumber(e.target.value)}
                placeholder={!editingInverter && quantity > 1 ? 'SN001, SN002...' : 'Nhập số S/N biến tần'}
                style={{ fontFamily: 'monospace', fontWeight: 700 }}
              />
            </div>
            {!editingInverter ? (
              <div className="form-group">
                <label>Số lượng máy (mỗi máy 1 S/N & 1 QR)</label>
                <input
                  type="number"
                  min={1}
                  max={100}
                  value={quantity}
                  onChange={(e) => setQuantity(parseInt(e.target.value, 10) || 1)}
                />
              </div>
            ) : editingInverter.status !== 'CHECKED_OUT' ? (
              <div className="form-group">
                <label>Trạng thái kho</label>
                <select value={status} onChange={(e) => setStatus(e.target.value)}>
                  {STATUS_OPTIONS.map((opt) => (
                    <option key={opt.value} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                </select>
              </div>
            ) : null}
          </div>

          <div className="form-group">
            <label>Tên biến tần (tùy chọn — để trống tự đặt theo S/N)</label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="VD: Biến tần Delta VFD-E 7.5kW 3P 380V"
            />
          </div>

          <div className="form-group">
            <label>Hãng sản xuất (tùy chọn)</label>
            <input
              type="text"
              value={brand}
              onChange={(e) => setBrand(e.target.value)}
              placeholder="VD: Delta, Yaskawa, ABB, Siemens..."
            />
          </div>

          <div className="form-row-grid">
            <div className="form-group">
              <label>Công suất (tùy chọn)</label>
              <input
                type="text"
                value={powerRating}
                onChange={(e) => setPowerRating(e.target.value)}
                placeholder="VD: 7.5kW / 10HP"
              />
            </div>
            <div className="form-group">
              <label>Điện áp (tùy chọn)</label>
              <input
                type="text"
                value={voltageSpec}
                onChange={(e) => setVoltageSpec(e.target.value)}
                placeholder="VD: 3P 380V"
              />
            </div>
          </div>

          <div className="form-row-grid">
            <div className="form-group">
              <label>Vị trí lưu kho (tùy chọn)</label>
              <input
                type="text"
                list="inverter-form-locations"
                value={location}
                onChange={(e) => setLocation(e.target.value)}
                placeholder="VD: KHO-BT1 (Chọn hoặc nhập mới)"
              />
              <datalist id="inverter-form-locations">
                {locations.map((loc) => (
                  <option key={loc.id} value={loc.code}>
                    {loc.name}
                  </option>
                ))}
              </datalist>
            </div>
            <div className="form-group">
              <label>Tình trạng máy</label>
              <select value={conditionStatus} onChange={(e) => setConditionStatus(e.target.value)}>
                {CONDITION_OPTIONS.map((opt) => (
                  <option key={opt.value} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {/* Liên kết Khách hàng trong hệ thống, Đơn hàng & Ngày nhận (tùy chọn) */}
          <div style={{ backgroundColor: '#f8fafc', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '10px 12px', marginBottom: '12px' }}>
            <div style={{ fontSize: '0.8rem', fontWeight: 700, color: '#334155', marginBottom: '8px' }}>
              Liên kết Khách hàng hệ thống, Đơn hàng & Ngày nhận (để trống nếu không có)
            </div>
            <div className="form-row-grid">
              <div className="form-group" style={{ marginBottom: '8px' }}>
                <label>Mã đơn hàng liên kết</label>
                <input
                  type="text"
                  value={sourceOrderCode}
                  onChange={(e) => setSourceOrderCode(e.target.value)}
                  placeholder="VD: SC-2026-0099"
                />
              </div>
              <div className="form-group" style={{ marginBottom: '8px' }}>
                <label>Ngày nhận</label>
                <input
                  type="date"
                  value={receivedDate}
                  onChange={(e) => setReceivedDate(e.target.value)}
                />
              </div>
            </div>

            <div className="form-group" style={{ marginBottom: 0 }}>
              <label>Khách hàng trong hệ thống</label>
              {selectedCustomer ? (
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: '8px',
                    padding: '8px 10px',
                    borderRadius: '8px',
                    backgroundColor: '#eff6ff',
                    border: '1px solid #bfdbfe',
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '0.85rem' }}>
                    <User size={15} style={{ color: '#2563eb' }} />
                    <div>
                      <strong style={{ color: '#0f172a' }}>{selectedCustomer.name}</strong>
                      {selectedCustomer.phone && (
                        <span style={{ color: '#475569', marginLeft: '6px' }}>· {selectedCustomer.phone}</span>
                      )}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => {
                      setSelectedCustomer(null);
                      setCustomerCleared(true);
                    }}
                    style={{
                      background: 'none',
                      border: 'none',
                      color: '#dc2626',
                      fontSize: '0.78rem',
                      fontWeight: 600,
                      cursor: 'pointer',
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '3px',
                    }}
                  >
                    <X size={14} /> Bỏ liên kết
                  </button>
                </div>
              ) : (
                <div style={{ position: 'relative' }}>
                  <div style={{ position: 'relative' }}>
                    <Search
                      size={14}
                      style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: '#94a3b8' }}
                    />
                    <input
                      type="text"
                      value={customerSearch}
                      onFocus={() => setShowCustomerList(true)}
                      onChange={(e) => {
                        setCustomerSearch(e.target.value);
                        setShowCustomerList(true);
                      }}
                      placeholder="Tìm & chọn khách hàng trong hệ thống (để trống nếu không có)..."
                      style={{ paddingLeft: '30px' }}
                    />
                  </div>
                  {showCustomerList && (
                    <div
                      style={{
                        marginTop: '4px',
                        maxHeight: '160px',
                        overflowY: 'auto',
                        backgroundColor: '#ffffff',
                        border: '1px solid #cbd5e1',
                        borderRadius: '8px',
                        boxShadow: '0 4px 12px rgba(15, 23, 42, 0.08)',
                      }}
                    >
                      {searchingCustomers ? (
                        <div style={{ padding: '10px', fontSize: '0.82rem', color: '#64748b', textAlign: 'center' }}>
                          Đang tìm khách hàng...
                        </div>
                      ) : customerResults.length === 0 ? (
                        <div style={{ padding: '10px', fontSize: '0.82rem', color: '#64748b', textAlign: 'center' }}>
                          Không tìm thấy khách hàng phù hợp (có thể để trống)
                        </div>
                      ) : (
                        customerResults.map((c) => (
                          <button
                            key={c.id}
                            type="button"
                            onClick={() => {
                              setSelectedCustomer({
                                id: c.id,
                                name: c.customerName,
                                phone: c.phone || undefined,
                                code: c.customerCode || undefined,
                              });
                              setCustomerCleared(false);
                              setShowCustomerList(false);
                              setCustomerSearch('');
                            }}
                            style={{
                              width: '100%',
                              textAlign: 'left',
                              padding: '8px 10px',
                              border: 'none',
                              borderBottom: '1px solid #f1f5f9',
                              backgroundColor: 'transparent',
                              cursor: 'pointer',
                              fontSize: '0.84rem',
                            }}
                          >
                            <div style={{ fontWeight: 600, color: '#0f172a' }}>
                              {c.customerName}
                              {c.customerCode ? ` (${c.customerCode})` : ''}
                            </div>
                            {c.phone && <div style={{ fontSize: '0.76rem', color: '#64748b' }}>SĐT: {c.phone}</div>}
                          </button>
                        ))
                      )}
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>

          <div className="form-group">
            <label>Mô tả / thông số bổ sung (tùy chọn)</label>
            <textarea
              rows={2}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Ghi chú tình trạng ngoại quan, bo mạch, quạt làm mát..."
            />
          </div>

          <div className="form-group">
            <label>Ghi chú nội bộ (tùy chọn)</label>
            <input
              type="text"
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder="Nguồn gốc nhập, bảo hành..."
            />
          </div>

          <div className="modal-actions-footer">
            <button type="button" className="btn-cancel" onClick={onClose} disabled={submitting}>
              Hủy
            </button>
            <button type="submit" className="btn-submit" disabled={submitting}>
              {submitting
                ? 'Đang lưu...'
                : editingInverter
                  ? 'Lưu thay đổi'
                  : `Thêm ${quantity > 1 ? `${quantity} biến tần` : 'biến tần'} & Tạo QR`}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
