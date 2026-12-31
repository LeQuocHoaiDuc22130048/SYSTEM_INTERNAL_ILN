import React, { useCallback, useEffect, useState } from 'react';
import {
  AlertTriangle,
  Calendar,
  CheckCircle2,
  Clock,
  FilePlus2,
  History,
  Layers,
  MapPin,
  RefreshCw,
  Send,
  XCircle,
} from '@/components/icons';
import type { ServiceCatalogItem } from '../ServiceCatalogTab';
import type { ServiceRequest } from '../../types/serviceRequest';
import {
  cancelMyServiceRequest,
  createMyServiceRequest,
  getMyServiceRequests,
  getPublicServiceCatalog,
} from '../../utils/serviceRequestApi';
import './CustomerFeedbackPortalTab.css';

interface CustomerServicesPortalTabProps {
  customerPhone?: string | null;
  onPhoneSaved?: () => void;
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

export const CustomerServicesPortalTab: React.FC<CustomerServicesPortalTabProps> = ({
  customerPhone,
  onPhoneSaved,
}) => {
  const [viewMode, setViewMode] = useState<'BOOK' | 'HISTORY'>('BOOK');
  const [catalog, setCatalog] = useState<ServiceCatalogItem[]>([]);
  const [requests, setRequests] = useState<ServiceRequest[]>([]);
  const [loading, setLoading] = useState(false);

  const [selectedServiceCode, setSelectedServiceCode] = useState<string>('');
  const [equipmentScope, setEquipmentScope] = useState<string>('');
  const [preferredSchedule, setPreferredSchedule] = useState<string>('Sớm nhất');
  const [serviceAddress, setServiceAddress] = useState<string>('');
  const [contactPhone, setContactPhone] = useState<string>('');
  const [notes, setNotes] = useState<string>('');
  const [priority, setPriority] = useState<'NORMAL' | 'URGENT'>('NORMAL');
  const [submitting, setSubmitting] = useState(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [successMsg, setSuccessMsg] = useState<string | null>(null);

  const missingPhone = !customerPhone || !customerPhone.trim();

  const loadData = useCallback(async () => {
    setLoading(true);
    const [catalogRes, reqRes] = await Promise.all([
      getPublicServiceCatalog(),
      getMyServiceRequests(50),
    ]);
    if (catalogRes.success && catalogRes.data) {
      setCatalog(catalogRes.data);
      setSelectedServiceCode((prev) =>
        prev && catalogRes.data!.some((s) => s.code === prev)
          ? prev
          : catalogRes.data![0]?.code || ''
      );
    }
    if (reqRes.success && reqRes.data) {
      setRequests(reqRes.data);
    }
    setLoading(false);
  }, []);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const selectedService = catalog.find((s) => s.code === selectedServiceCode) || null;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedService && !selectedServiceCode) {
      setErrorMsg('Vui lòng chọn gói dịch vụ cần đặt.');
      return;
    }
    if (!notes.trim()) {
      setErrorMsg('Vui lòng mô tả yêu cầu chi tiết để kỹ thuật viên hỗ trợ chính xác.');
      return;
    }
    if (missingPhone && !/^[0-9+\s.-]{9,15}$/.test(contactPhone.trim())) {
      setErrorMsg('Vui lòng nhập số điện thoại liên hệ hợp lệ (tối thiểu 9 chữ số).');
      return;
    }

    setSubmitting(true);
    setErrorMsg(null);
    setSuccessMsg(null);

    const res = await createMyServiceRequest({
      serviceCatalogId: selectedService?.id,
      serviceCode: selectedService?.code || selectedServiceCode,
      serviceTitle: selectedService?.title,
      equipmentScope: equipmentScope.trim() || undefined,
      preferredSchedule: preferredSchedule.trim() || undefined,
      serviceAddress: serviceAddress.trim() || undefined,
      notes: notes.trim(),
      priority,
      ...(missingPhone ? { contactPhone: contactPhone.trim() } : {}),
    });

    setSubmitting(false);
    if (res.success && res.data) {
      if (missingPhone && onPhoneSaved) {
        onPhoneSaved();
      }
      setSuccessMsg(
        res.message ||
          `Đã gửi yêu cầu dịch vụ ${res.data.requestCode}. Bộ phận kỹ thuật sẽ liên hệ xác nhận lịch sớm nhất.`
      );
      setEquipmentScope('');
      setServiceAddress('');
      setContactPhone('');
      setNotes('');
      setPriority('NORMAL');
      setPreferredSchedule('Sớm nhất');
      await loadData();
      setViewMode('HISTORY');
    } else {
      setErrorMsg(res.message || 'Không thể gửi yêu cầu đặt dịch vụ.');
    }
  };

  const handleCancel = async (req: ServiceRequest) => {
    if (!window.confirm(`Bạn muốn hủy yêu cầu dịch vụ ${req.requestCode}?`)) return;
    const res = await cancelMyServiceRequest(req.id);
    if (res.success) {
      await loadData();
    } else {
      setErrorMsg(res.message || 'Không thể hủy yêu cầu dịch vụ.');
    }
  };

  const renderStatusPill = (req: ServiceRequest) => {
    const styleMap: Record<string, { bg: string; color: string; icon: React.ReactNode }> = {
      PENDING: { bg: '#fef3c7', color: '#92400e', icon: <Clock size={13} /> },
      CONFIRMED: { bg: '#dbeafe', color: '#1e40af', icon: <Calendar size={13} /> },
      IN_PROGRESS: { bg: '#e0e7ff', color: '#3730a3', icon: <Clock size={13} /> },
      COMPLETED: { bg: '#dcfce7', color: '#166534', icon: <CheckCircle2 size={13} /> },
      REJECTED: { bg: '#fee2e2', color: '#991b1b', icon: <XCircle size={13} /> },
      CANCELLED: { bg: '#e2e8f0', color: '#475569', icon: null },
    };
    const meta = styleMap[req.status] || styleMap.PENDING;
    return (
      <span
        style={{
          display: 'inline-flex',
          alignItems: 'center',
          gap: 4,
          padding: '3px 10px',
          borderRadius: 999,
          background: meta.bg,
          color: meta.color,
          fontSize: '0.76rem',
          fontWeight: 700,
        }}
      >
        {meta.icon}
        {req.statusLabel}
      </span>
    );
  };

  return (
    <div className="cfb-portal-container">
      <div className="cfb-mode-switcher">
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'BOOK' ? 'active' : ''}`}
          onClick={() => setViewMode('BOOK')}
        >
          <FilePlus2 size={16} />
          <span>Đặt lịch dịch vụ</span>
        </button>
        <button
          type="button"
          className={`cfb-mode-btn ${viewMode === 'HISTORY' ? 'active' : ''}`}
          onClick={() => {
            setViewMode('HISTORY');
            void loadData();
          }}
        >
          <History size={16} />
          <span>Lịch sử dịch vụ ({requests.length})</span>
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

      {viewMode === 'BOOK' ? (
        <form onSubmit={handleSubmit} className="cfb-form-card">
          <div className="cfb-card-header">
            <h3 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <Layers size={18} color="#4778b8" />
              Đặt lịch dịch vụ kỹ thuật
            </h3>
            <p>
              Chọn gói dịch vụ bạn cần (lắp đặt, bảo trì, bảo dưỡng tận nơi, bảo hành, tư vấn). Yêu cầu được xử lý trực tiếp bởi bộ phận dịch vụ.
            </p>
          </div>

          <div className="cfb-fields-grid">
            <div className="cfb-field">
              <label className="cfb-label">Gói dịch vụ *</label>
              <select
                className="cfb-input"
                value={selectedServiceCode}
                onChange={(e) => setSelectedServiceCode(e.target.value)}
                required
              >
                {catalog.length === 0 ? (
                  <option value="">Đang tải danh sách dịch vụ...</option>
                ) : (
                  catalog.map((s) => (
                    <option key={s.id} value={s.code}>
                      {s.title}
                    </option>
                  ))
                )}
              </select>
            </div>
            <div className="cfb-field">
              <label className="cfb-label">Thời gian mong muốn</label>
              <select
                className="cfb-input"
                value={preferredSchedule}
                onChange={(e) => setPreferredSchedule(e.target.value)}
              >
                <option value="Sớm nhất">Sớm nhất</option>
                <option value="Ngày mai">Ngày mai</option>
                <option value="Trong tuần này">Trong tuần này</option>
                <option value="Cuối tuần / Ngoài giờ">Cuối tuần / Ngoài giờ</option>
              </select>
            </div>
            <div className="cfb-field">
              <label className="cfb-label">Thiết bị / Công suất / Quy mô (tùy chọn)</label>
              <input
                type="text"
                className="cfb-input"
                placeholder="VD: Hệ thống áp mái 100kWp, 04 tủ biến tần..."
                value={equipmentScope}
                onChange={(e) => setEquipmentScope(e.target.value)}
              />
            </div>
            <div className="cfb-field">
              <label className="cfb-label">Địa chỉ thực hiện (tùy chọn)</label>
              <input
                type="text"
                className="cfb-input"
                placeholder="Nhập địa chỉ nhà xưởng / công trình..."
                value={serviceAddress}
                onChange={(e) => setServiceAddress(e.target.value)}
              />
            </div>
            {missingPhone && (
              <div className="cfb-field">
                <label className="cfb-label">Số điện thoại liên hệ *</label>
                <input
                  type="tel"
                  className="cfb-input"
                  required
                  placeholder="Nhập SĐT để bộ phận dịch vụ liên hệ..."
                  value={contactPhone}
                  onChange={(e) => setContactPhone(e.target.value)}
                />
              </div>
            )}
          </div>

          {selectedService && (selectedService.subtitle || selectedService.processingTime) && (
            <div
              style={{
                padding: '10px 12px',
                borderRadius: 10,
                background: '#f8fafc',
                border: '1px solid #e2e8f0',
                fontSize: '0.82rem',
                color: '#334155',
              }}
            >
              <strong>{selectedService.title}</strong>
              {selectedService.subtitle ? ` — ${selectedService.subtitle}` : ''}
              {selectedService.processingTime ? ` • Dự kiến: ${selectedService.processingTime}` : ''}
            </div>
          )}

          <div className="cfb-field">
            <label className="cfb-label">Yêu cầu chi tiết *</label>
            <textarea
              className="cfb-textarea"
              rows={4}
              required
              placeholder="Mô tả nhu cầu, hiện trạng thiết bị hoặc lưu ý cho đội ngũ kỹ thuật..."
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>

          <div className="cfb-field">
            <label className="cfb-label">Mức độ ưu tiên</label>
            <div className="cfb-priority-row">
              <button
                type="button"
                onClick={() => setPriority('NORMAL')}
                className={`cfb-priority-btn normal ${priority === 'NORMAL' ? 'active' : ''}`}
              >
                Bình thường
              </button>
              <button
                type="button"
                onClick={() => setPriority('URGENT')}
                className={`cfb-priority-btn urgent ${priority === 'URGENT' ? 'active' : ''}`}
              >
                <AlertTriangle size={14} />
                Khẩn cấp
              </button>
            </div>
          </div>

          <div className="cfb-submit-row">
            <button type="submit" className="cfb-submit-btn" disabled={submitting}>
              <Send size={15} />
              <span>{submitting ? 'Đang gửi yêu cầu...' : 'Gửi yêu cầu đặt dịch vụ'}</span>
            </button>
          </div>
        </form>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <strong style={{ fontSize: '0.92rem', color: '#0f172a' }}>
              Danh sách yêu cầu dịch vụ của bạn ({requests.length})
            </strong>
            <button
              type="button"
              onClick={() => void loadData()}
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
              Đang tải danh sách yêu cầu dịch vụ...
            </div>
          ) : requests.length === 0 ? (
            <div className="cfb-form-card" style={{ textAlign: 'center', color: '#64748b' }}>
              Bạn chưa đặt yêu cầu dịch vụ nào.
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
                  {req.serviceTitle}
                </div>

                <div style={{ display: 'flex', gap: 14, flexWrap: 'wrap', fontSize: '0.8rem', color: '#475569' }}>
                  {req.preferredSchedule && (
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <Calendar size={13} /> {req.preferredSchedule}
                    </span>
                  )}
                  {req.serviceAddress && (
                    <span style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                      <MapPin size={13} /> {req.serviceAddress}
                    </span>
                  )}
                </div>

                {req.equipmentScope && (
                  <div style={{ fontSize: '0.82rem', color: '#334155' }}>
                    <strong>Quy mô / Thiết bị:</strong> {req.equipmentScope}
                  </div>
                )}

                <div style={{ fontSize: '0.84rem', color: '#334155', whiteSpace: 'pre-wrap' }}>
                  {req.notes}
                </div>

                {req.adminNote && (
                  <div
                    style={{
                      padding: '8px 12px',
                      borderRadius: 8,
                      background: '#eff6ff',
                      border: '1px solid #bfdbfe',
                      fontSize: '0.82rem',
                      color: '#1e3a8a',
                    }}
                  >
                    <strong>Phản hồi bộ phận dịch vụ:</strong> {req.adminNote}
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
