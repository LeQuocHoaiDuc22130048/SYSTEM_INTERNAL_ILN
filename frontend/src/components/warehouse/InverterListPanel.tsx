import React from 'react';
import {
  Search,
  Plus,
  Zap,
  MapPin,
  QrCode,
  Printer,
  CheckCircle2,
  Clock,
} from '@/components/icons';
import { usePermissionCheck } from '../../utils/permissionContext';
import type { Inverter } from '../../types/warehouse';

interface InverterListPanelProps {
  inverters: Inverter[];
  loading: boolean;
  searchTerm: string;
  setSearchTerm: (s: string) => void;
  statusFilter: string;
  setStatusFilter: (s: string) => void;
  selectedInverter: Inverter | null;
  onSelectInverter: (inv: Inverter) => void;
  onAddInverter: () => void;
  onPrintAllQr: (items: Inverter[]) => void;
  pendingTransfersCount: number;
  activeSubTab: 'INVENTORY' | 'TRANSFERS';
  setActiveSubTab: (tab: 'INVENTORY' | 'TRANSFERS') => void;
}

export const getInverterStatusMeta = (status: string) => {
  switch (status) {
    case 'AVAILABLE':
      return { label: 'Sẵn sàng', bg: '#dcfce7', color: '#15803d', border: '#86efac' };
    case 'CHECKED_OUT':
      return { label: 'Đang xuất / mượn', bg: '#ffedd5', color: '#c2410c', border: '#fdba74' };
    case 'MAINTENANCE':
      return { label: 'Bảo trì / Kiểm tra', bg: '#fef3c7', color: '#b45309', border: '#fcd34d' };
    case 'SOLD':
      return { label: 'Đã bán', bg: '#e0e7ff', color: '#4338ca', border: '#a5b4fc' };
    case 'SCRAPPED':
      return { label: 'Đã thanh lý', bg: '#f1f5f9', color: '#475569', border: '#cbd5e1' };
    default:
      return { label: status, bg: '#f1f5f9', color: '#475569', border: '#cbd5e1' };
  }
};

export const getInverterConditionLabel = (cond: string) => {
  switch (cond) {
    case 'NEW': return 'Mới 100%';
    case 'LIKENEW': return 'Likenew';
    case 'REPAIRED': return 'Đã sửa chữa';
    case 'USED': return 'Đã sử dụng';
    case 'FAULTY': return 'Đang lỗi';
    case 'SCRAP': return 'Xác máy';
    default: return cond;
  }
};

export const InverterListPanel: React.FC<InverterListPanelProps> = ({
  inverters,
  loading,
  searchTerm,
  setSearchTerm,
  statusFilter,
  setStatusFilter,
  selectedInverter,
  onSelectInverter,
  onAddInverter,
  onPrintAllQr,
  pendingTransfersCount,
  activeSubTab,
  setActiveSubTab,
}) => {
  const canAction = usePermissionCheck();
  const canCreate = canAction('BOARD_CREATE') || canAction('WAREHOUSE_MANAGE');

  const q = searchTerm.trim().toLowerCase();
  const filtered = inverters.filter((inv) => {
    if (statusFilter !== 'ALL' && inv.status !== statusFilter) return false;
    if (!q) return true;
    return (
      inv.name.toLowerCase().includes(q) ||
      inv.qrCode.toLowerCase().includes(q) ||
      (inv.serialNumber || '').toLowerCase().includes(q) ||
      (inv.brand || '').toLowerCase().includes(q) ||
      (inv.model || '').toLowerCase().includes(q) ||
      (inv.powerRating || '').toLowerCase().includes(q) ||
      (inv.location || '').toLowerCase().includes(q) ||
      (inv.sourceOrderCode || '').toLowerCase().includes(q) ||
      (inv.customerName || '').toLowerCase().includes(q) ||
      (inv.customerPhone || '').toLowerCase().includes(q)
    );
  });

  const availableCount = inverters.filter((i) => i.status === 'AVAILABLE').length;
  const checkedOutCount = inverters.filter((i) => i.status === 'CHECKED_OUT').length;

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
      {/* Sub-tabs: Danh sách Kho vs Yêu cầu chuyển kho */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '10px' }}>
        <div style={{ display: 'flex', gap: '8px' }}>
          <button
            type="button"
            onClick={() => setActiveSubTab('INVENTORY')}
            style={{
              padding: '8px 14px',
              borderRadius: '8px',
              border: activeSubTab === 'INVENTORY' ? '1.5px solid #0284c7' : '1px solid #cbd5e1',
              backgroundColor: activeSubTab === 'INVENTORY' ? '#e0f2fe' : '#ffffff',
              color: activeSubTab === 'INVENTORY' ? '#0369a1' : '#334155',
              fontWeight: 700,
              fontSize: '0.86rem',
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
            }}
          >
            <Zap size={15} />
            Biến tần trong kho ({inverters.length})
          </button>
          <button
            type="button"
            onClick={() => setActiveSubTab('TRANSFERS')}
            style={{
              padding: '8px 14px',
              borderRadius: '8px',
              border: activeSubTab === 'TRANSFERS' ? '1.5px solid #d97706' : '1px solid #cbd5e1',
              backgroundColor: activeSubTab === 'TRANSFERS' ? '#fef3c7' : '#ffffff',
              color: activeSubTab === 'TRANSFERS' ? '#b45309' : '#334155',
              fontWeight: 700,
              fontSize: '0.86rem',
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '6px',
            }}
          >
            <Clock size={15} />
            Yêu cầu chuyển qua kho
            {pendingTransfersCount > 0 && (
              <span
                style={{
                  backgroundColor: '#ef4444',
                  color: '#ffffff',
                  borderRadius: '999px',
                  padding: '1px 7px',
                  fontSize: '0.75rem',
                  fontWeight: 800,
                }}
              >
                {pendingTransfersCount}
              </span>
            )}
          </button>
        </div>

        <div style={{ display: 'flex', gap: '8px' }}>
          {filtered.length > 0 && canAction('WAREHOUSE_QR_PRINT') && (
            <button
              type="button"
              onClick={() => onPrintAllQr(filtered)}
              style={{
                backgroundColor: '#ffffff',
                color: '#0369a1',
                border: '1px solid #bae6fd',
                borderRadius: '8px',
                padding: '7px 12px',
                fontWeight: 600,
                fontSize: '0.84rem',
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
              }}
            >
              <Printer size={15} />
              In QR ({filtered.length})
            </button>
          )}
          {canCreate && (
            <button
              type="button"
              onClick={onAddInverter}
              style={{
                backgroundColor: '#0284c7',
                color: '#ffffff',
                border: 'none',
                borderRadius: '8px',
                padding: '8px 14px',
                fontWeight: 600,
                fontSize: '0.85rem',
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px',
              }}
            >
              <Plus size={16} />
              Thêm biến tần
            </button>
          )}
        </div>
      </div>

      {/* Stats */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: '10px' }}>
        <div
          onClick={() => setStatusFilter('ALL')}
          style={{
            background: '#ffffff',
            border: '1px solid #e2e8f0',
            borderRadius: '10px',
            padding: '10px 14px',
            cursor: 'pointer',
          }}
        >
          <div style={{ fontSize: '0.75rem', color: '#64748b', fontWeight: 600 }}>TỔNG BIẾN TẦN</div>
          <div style={{ fontSize: '1.35rem', fontWeight: 800, color: '#0f172a' }}>{inverters.length}</div>
        </div>
        <div
          onClick={() => setStatusFilter('AVAILABLE')}
          style={{
            background: '#f0fdf4',
            border: '1px solid #bbf7d0',
            borderRadius: '10px',
            padding: '10px 14px',
            cursor: 'pointer',
          }}
        >
          <div style={{ fontSize: '0.75rem', color: '#15803d', fontWeight: 600 }}>SẴN SÀNG TRONG KHO</div>
          <div style={{ fontSize: '1.35rem', fontWeight: 800, color: '#15803d' }}>{availableCount}</div>
        </div>
        <div
          onClick={() => setStatusFilter('CHECKED_OUT')}
          style={{
            background: '#fff7ed',
            border: '1px solid #fed7aa',
            borderRadius: '10px',
            padding: '10px 14px',
            cursor: 'pointer',
          }}
        >
          <div style={{ fontSize: '0.75rem', color: '#c2410c', fontWeight: 600 }}>ĐANG XUẤT / MƯỢN</div>
          <div style={{ fontSize: '1.35rem', fontWeight: 800, color: '#c2410c' }}>{checkedOutCount}</div>
        </div>
      </div>

      {/* Search & Filter */}
      <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
        <div style={{ flex: 1, minWidth: '220px', position: 'relative' }}>
          <Search size={16} style={{ position: 'absolute', left: '10px', top: '50%', transform: 'translateY(-50%)', color: '#94a3b8' }} />
          <input
            type="text"
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            placeholder="Tìm theo tên, hãng, số S/N, mã QR, khách hàng, vị trí, mã đơn..."
            style={{
              width: '100%',
              padding: '8px 12px 8px 34px',
              borderRadius: '8px',
              border: '1px solid #cbd5e1',
              fontSize: '0.88rem',
            }}
          />
        </div>
        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          style={{ padding: '8px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '0.88rem' }}
        >
          <option value="ALL">Tất cả trạng thái</option>
          <option value="AVAILABLE">Sẵn sàng</option>
          <option value="CHECKED_OUT">Đang xuất / mượn</option>
          <option value="MAINTENANCE">Bảo trì / Kiểm tra</option>
          <option value="SOLD">Đã bán</option>
          <option value="SCRAPPED">Đã thanh lý</option>
        </select>
      </div>

      {/* List */}
      {loading ? (
        <div style={{ padding: '32px', textAlign: 'center', color: '#64748b' }}>Đang tải kho biến tần...</div>
      ) : filtered.length === 0 ? (
        <div style={{ padding: '40px 20px', textAlign: 'center', color: '#64748b', background: '#f8fafc', borderRadius: '12px', border: '1px dashed #cbd5e1' }}>
          <Zap size={36} style={{ opacity: 0.35, marginBottom: '8px' }} />
          <div style={{ fontWeight: 600 }}>Chưa có biến tần nào phù hợp</div>
          <div style={{ fontSize: '0.84rem', marginTop: '4px' }}>
            Thêm biến tần mới hoặc duyệt yêu cầu chuyển kho từ Đơn hàng sửa chữa.
          </div>
        </div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
          {filtered.map((inv) => {
            const st = getInverterStatusMeta(inv.status);
            const isSelected = selectedInverter?.id === inv.id;
            return (
              <div
                key={inv.id}
                onClick={() => onSelectInverter(inv)}
                style={{
                  backgroundColor: isSelected ? '#f0f9ff' : '#ffffff',
                  border: isSelected ? '2px solid #0284c7' : '1px solid #e2e8f0',
                  borderRadius: '12px',
                  padding: '12px 14px',
                  cursor: 'pointer',
                  transition: 'all 0.15s ease',
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '8px' }}>
                  <div>
                    <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '0.96rem' }}>{inv.name}</div>
                    <div style={{ fontSize: '0.82rem', color: '#475569', marginTop: '2px' }}>
                      {[inv.brand, inv.powerRating, inv.voltageSpec].filter(Boolean).join(' · ') || 'Biến tần công nghiệp'}
                    </div>
                  </div>
                  <span
                    style={{
                      backgroundColor: st.bg,
                      color: st.color,
                      border: `1px solid ${st.border}`,
                      borderRadius: '999px',
                      padding: '2px 9px',
                      fontSize: '0.75rem',
                      fontWeight: 700,
                      whiteSpace: 'nowrap',
                    }}
                  >
                    {st.label}
                  </span>
                </div>

                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '10px', marginTop: '8px', fontSize: '0.8rem', color: '#475569' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', fontFamily: 'monospace', fontWeight: 700, color: '#0369a1' }}>
                    <QrCode size={13} /> {inv.qrCode}
                  </span>
                  {inv.serialNumber && inv.serialNumber !== inv.qrCode && (
                    <span>S/N: <strong>{inv.serialNumber}</strong></span>
                  )}
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '3px' }}>
                    <MapPin size={13} /> {inv.currentLocationCode || inv.location || 'Chưa xếp kệ'}
                  </span>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '3px' }}>
                    <CheckCircle2 size={13} /> {getInverterConditionLabel(inv.conditionStatus)}
                  </span>
                  {inv.sourceOrderCode && (
                    <span style={{ color: '#7c3aed', fontWeight: 600 }}>
                      Đơn: {inv.sourceOrderCode}
                    </span>
                  )}
                  {inv.customerName && (
                    <span style={{ color: '#0f172a', fontWeight: 600 }}>
                      KH: {inv.customerName}
                    </span>
                  )}
                  {inv.receivedDate && (
                    <span style={{ color: '#64748b' }}>
                      Nhận: {new Date(inv.receivedDate).toLocaleDateString('vi-VN')}
                    </span>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
