import React, { useState, useEffect } from 'react';
import {
  Edit2,
  Trash2,
  QrCode,
  Printer,
  Copy,
  MapPin,
  ArrowUpRight,
  RotateCcw,
  Clock,
  Zap,
} from '@/components/icons';
import { usePermissionCheck } from '../../utils/permissionContext';
import { generateQrDataUrl } from '../../utils/pdf';
import type { Inverter, InverterHistoryItem } from '../../types/warehouse';
import { getInverterConditionLabel, getInverterStatusMeta } from './InverterListPanel';

interface InverterDetailPanelProps {
  inverter: Inverter;
  history: InverterHistoryItem[];
  loadingHistory: boolean;
  onEdit: (inv: Inverter) => void;
  onDelete: (inv: Inverter) => void;
  onCheckout: (inv: Inverter) => void;
  onReturn: (inv: Inverter) => void;
  onPrintQr: (inv: Inverter) => void;
  showToast: (msg: string) => void;
}

export const InverterDetailPanel: React.FC<InverterDetailPanelProps> = ({
  inverter,
  history,
  loadingHistory,
  onEdit,
  onDelete,
  onCheckout,
  onReturn,
  onPrintQr,
  showToast,
}) => {
  const canAction = usePermissionCheck();
  const [qrDataUrl, setQrDataUrl] = useState<string>('');
  const st = getInverterStatusMeta(inverter.status);

  useEffect(() => {
    let active = true;
    generateQrDataUrl(inverter.qrCode)
      .then((url) => {
        if (active) setQrDataUrl(url);
      })
      .catch(() => {});
    return () => {
      active = false;
    };
  }, [inverter.qrCode]);

  const handleCopyQr = () => {
    navigator.clipboard?.writeText(inverter.qrCode);
    showToast(`Đã sao chép mã QR: ${inverter.qrCode}`);
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '16px', padding: '16px' }}>
      {/* Header */}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '10px' }}>
        <div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
            <span
              style={{
                backgroundColor: st.bg,
                color: st.color,
                border: `1px solid ${st.border}`,
                borderRadius: '999px',
                padding: '2px 10px',
                fontSize: '0.76rem',
                fontWeight: 700,
              }}
            >
              {st.label}
            </span>
            <span style={{ fontSize: '0.78rem', color: '#64748b', fontWeight: 600 }}>
              {getInverterConditionLabel(inverter.conditionStatus)}
            </span>
            {inverter.sourceOrderCode && (
              <span style={{ fontSize: '0.76rem', color: '#6d28d9', backgroundColor: '#f3e8ff', padding: '2px 8px', borderRadius: '6px', fontWeight: 700 }}>
                Chuyển từ đơn {inverter.sourceOrderCode}
              </span>
            )}
          </div>
          <h3 style={{ margin: '8px 0 4px', color: '#0f172a', fontSize: '1.15rem' }}>{inverter.name}</h3>
          <div style={{ fontSize: '0.84rem', color: '#475569' }}>
            {[inverter.brand, inverter.powerRating, inverter.voltageSpec].filter(Boolean).join(' · ') || 'Thông số chưa cập nhật'}
          </div>
        </div>

        <div style={{ display: 'flex', gap: '6px' }}>
          {(canAction('BOARD_UPDATE') || canAction('WAREHOUSE_MANAGE')) && (
            <button
              type="button"
              className="btn-action-outline"
              onClick={() => onEdit(inverter)}
              title="Chỉnh sửa"
            >
              <Edit2 size={14} /> Sửa
            </button>
          )}
          {(canAction('BOARD_DELETE') || canAction('WAREHOUSE_DELETE') || canAction('WAREHOUSE_MANAGE')) &&
            inverter.status !== 'CHECKED_OUT' && (
              <button
                type="button"
                className="btn-action-outline danger"
                onClick={() => onDelete(inverter)}
                title="Xóa biến tần"
              >
                <Trash2 size={14} />
              </button>
            )}
        </div>
      </div>

      {/* QR Card */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: '14px',
          backgroundColor: '#f8fafc',
          border: '1px solid #cbd5e1',
          borderRadius: '12px',
          padding: '12px',
        }}
      >
        {qrDataUrl ? (
          <img
            src={qrDataUrl}
            alt={inverter.qrCode}
            style={{ width: '96px', height: '96px', borderRadius: '8px', border: '1px solid #e2e8f0', background: '#fff', padding: '4px' }}
          />
        ) : (
          <div style={{ width: '96px', height: '96px', display: 'flex', alignItems: 'center', justifyContent: 'center', background: '#e2e8f0', borderRadius: '8px' }}>
            <QrCode size={32} />
          </div>
        )}
        <div style={{ flex: 1 }}>
          <div style={{ fontSize: '0.75rem', color: '#64748b', fontWeight: 600 }}>MÃ QR ĐỊNH DANH BIẾN TẦN</div>
          <div style={{ fontFamily: 'monospace', fontSize: '1.05rem', fontWeight: 800, color: '#0369a1', margin: '2px 0 8px' }}>
            {inverter.qrCode}
          </div>
          <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
            <button
              type="button"
              onClick={handleCopyQr}
              style={{
                background: '#ffffff',
                border: '1px solid #cbd5e1',
                borderRadius: '6px',
                padding: '5px 10px',
                fontSize: '0.8rem',
                fontWeight: 600,
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '4px',
              }}
            >
              <Copy size={13} /> Sao chép
            </button>
            {canAction('WAREHOUSE_QR_PRINT') && (
              <button
                type="button"
                onClick={() => onPrintQr(inverter)}
                style={{
                  background: '#0284c7',
                  color: '#ffffff',
                  border: 'none',
                  borderRadius: '6px',
                  padding: '5px 10px',
                  fontSize: '0.8rem',
                  fontWeight: 600,
                  cursor: 'pointer',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '4px',
                }}
              >
                <Printer size={13} /> In tem QR
              </button>
            )}
          </div>
        </div>
      </div>

      {/* Primary Action Buttons */}
      <div style={{ display: 'flex', gap: '8px' }}>
        {inverter.status === 'AVAILABLE' && (canAction('BOARD_CHECKOUT') || canAction('WAREHOUSE_MANAGE')) && (
          <button
            type="button"
            onClick={() => onCheckout(inverter)}
            style={{
              flex: 1,
              backgroundColor: '#ea580c',
              color: '#ffffff',
              border: 'none',
              borderRadius: '8px',
              padding: '10px 14px',
              fontWeight: 700,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '6px',
            }}
          >
            <ArrowUpRight size={16} /> Xuất / Cho mượn biến tần
          </button>
        )}
        {inverter.status === 'CHECKED_OUT' && (canAction('BOARD_RETURN') || canAction('WAREHOUSE_MANAGE')) && (
          <button
            type="button"
            onClick={() => onReturn(inverter)}
            style={{
              flex: 1,
              backgroundColor: '#16a34a',
              color: '#ffffff',
              border: 'none',
              borderRadius: '8px',
              padding: '10px 14px',
              fontWeight: 700,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              gap: '6px',
            }}
          >
            <RotateCcw size={16} /> Nhận trả biến tần về kho
          </button>
        )}
      </div>

      {/* Active Checkout Banner */}
      {inverter.activeCheckoutInfo && (
        <div style={{ backgroundColor: '#fff7ed', border: '1px solid #fdba74', borderRadius: '10px', padding: '10px 12px', fontSize: '0.84rem' }}>
          <div style={{ fontWeight: 700, color: '#9a3412', marginBottom: '4px' }}>
            Đang xuất cho: {inverter.activeCheckoutInfo.takenByName}
            {inverter.activeCheckoutInfo.takenByEmployeeCode ? ` (${inverter.activeCheckoutInfo.takenByEmployeeCode})` : ''}
          </div>
          {inverter.activeCheckoutInfo.purpose && <div>Mục đích: {inverter.activeCheckoutInfo.purpose}</div>}
          {inverter.activeCheckoutInfo.customerOrProject && <div>Khách hàng / Dự án: {inverter.activeCheckoutInfo.customerOrProject}</div>}
          {inverter.activeCheckoutInfo.notes && <div>Ghi chú: {inverter.activeCheckoutInfo.notes}</div>}
        </div>
      )}

      {/* Mapped Order / Customer / Received Date Info */}
      {(inverter.sourceOrderCode || inverter.customerName || inverter.customerPhone || inverter.receivedDate) && (
        <div
          style={{
            backgroundColor: '#f5f3ff',
            border: '1px solid #ddd6fe',
            borderRadius: '10px',
            padding: '10px 12px',
            display: 'grid',
            gridTemplateColumns: '1fr 1fr',
            gap: '6px 10px',
            fontSize: '0.84rem',
          }}
        >
          <div style={{ gridColumn: '1 / -1', fontWeight: 700, color: '#5b21b6', fontSize: '0.82rem' }}>
            Thông tin Đơn hàng, Khách hàng & Ngày nhận
          </div>
          <div>
            <span style={{ color: '#64748b' }}>Mã đơn hàng:</span>{' '}
            <strong>{inverter.sourceOrderCode || '—'}</strong>
          </div>
          <div>
            <span style={{ color: '#64748b' }}>Ngày nhận:</span>{' '}
            <strong>
              {inverter.receivedDate
                ? new Date(inverter.receivedDate).toLocaleDateString('vi-VN')
                : '—'}
            </strong>
          </div>
          <div>
            <span style={{ color: '#64748b' }}>Khách hàng:</span>{' '}
            <strong>{inverter.customerName || '—'}</strong>
          </div>
          <div>
            <span style={{ color: '#64748b' }}>SĐT:</span>{' '}
            <strong>{inverter.customerPhone || '—'}</strong>
          </div>
        </div>
      )}

      {/* Specs */}
      <div style={{ backgroundColor: '#ffffff', border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px', fontSize: '0.84rem' }}>
        <div><span style={{ color: '#64748b' }}>Hãng:</span> <strong>{inverter.brand || '—'}</strong></div>
        <div><span style={{ color: '#64748b' }}>Công suất:</span> <strong>{inverter.powerRating || '—'}</strong></div>
        <div><span style={{ color: '#64748b' }}>Điện áp:</span> <strong>{inverter.voltageSpec || '—'}</strong></div>
        <div><span style={{ color: '#64748b' }}>Số S/N:</span> <strong>{inverter.serialNumber || '—'}</strong></div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '4px' }}>
          <MapPin size={13} style={{ color: '#64748b' }} />
          <strong>{inverter.currentLocationCode || inverter.location || 'Chưa xếp kệ'}</strong>
        </div>
        {inverter.description && (
          <div style={{ gridColumn: '1 / -1', marginTop: '4px', paddingTop: '6px', borderTop: '1px solid #f1f5f9' }}>
            <span style={{ color: '#64748b' }}>Mô tả:</span> {inverter.description}
          </div>
        )}
        {inverter.note && (
          <div style={{ gridColumn: '1 / -1' }}>
            <span style={{ color: '#64748b' }}>Ghi chú:</span> {inverter.note}
          </div>
        )}
      </div>

      {/* History */}
      <div>
        <h4 style={{ margin: '0 0 8px', fontSize: '0.9rem', display: 'flex', alignItems: 'center', gap: '6px', color: '#334155' }}>
          <Clock size={15} /> Lịch sử xuất / trả ({history.length})
        </h4>
        {loadingHistory ? (
          <div style={{ fontSize: '0.84rem', color: '#64748b' }}>Đang tải lịch sử...</div>
        ) : history.length === 0 ? (
          <div style={{ fontSize: '0.84rem', color: '#94a3b8', padding: '12px', background: '#f8fafc', borderRadius: '8px', textAlign: 'center' }}>
            <Zap size={18} style={{ opacity: 0.4, marginBottom: '4px' }} />
            <div>Chưa có lượt xuất/nhập nào.</div>
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
            {history.map((h) => (
              <div key={h.id} style={{ border: '1px solid #e2e8f0', borderRadius: '8px', padding: '8px 10px', fontSize: '0.82rem', background: '#ffffff' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', fontWeight: 700 }}>
                  <span>{h.takenByName}</span>
                  <span style={{ color: h.checkoutStatus === 'OPEN' ? '#ea580c' : '#16a34a' }}>
                    {h.checkoutStatus === 'OPEN' ? 'Đang mượn' : 'Đã trả'}
                  </span>
                </div>
                {h.purpose && <div style={{ color: '#334155', marginTop: '2px' }}>{h.purpose}</div>}
                {h.notes && <div style={{ color: '#64748b' }}>Ghi chú: {h.notes}</div>}
                <div style={{ fontSize: '0.75rem', color: '#94a3b8', marginTop: '4px' }}>
                  Xuất: {h.takenAt ? new Date(h.takenAt).toLocaleString('vi-VN') : '—'}
                  {h.returnedAt ? ` · Trả: ${new Date(h.returnedAt).toLocaleString('vi-VN')}` : ''}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};
