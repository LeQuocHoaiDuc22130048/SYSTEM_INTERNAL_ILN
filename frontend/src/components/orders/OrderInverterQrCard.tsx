import React, { useEffect, useState } from 'react';
import { QrCode, Printer, Copy, Check, ExternalLink, X, Zap } from '@/components/icons';
import { exportBoardQrPdfList, generateQrDataUrl } from '../../utils/pdf';
import { buildInverterQrUrl } from '../../utils/portalApi';
import type { RepairOrder } from '../../types/orders';

export function resolveOrderSerialNumber(order: RepairOrder): string {
  const fromDevice = order.devices?.[0]?.serialNumber?.trim();
  if (fromDevice) return fromDevice;
  const fromOrder = order.serialNumber?.trim();
  if (fromOrder) return fromOrder;
  return order.orderCode;
}

export function resolveOrderDeviceName(order: RepairOrder): string {
  return order.devices?.[0]?.deviceName?.trim() || order.deviceName || 'Biến tần';
}

export function resolveOrderDeviceType(order: RepairOrder): string {
  return order.devices?.[0]?.deviceType?.trim() || '';
}

async function printOrderInverterQr(order: RepairOrder) {
  const sn = resolveOrderSerialNumber(order);
  const qrUrl = buildInverterQrUrl(sn);
  const deviceName = resolveOrderDeviceName(order);
  const deviceType = resolveOrderDeviceType(order);

  await exportBoardQrPdfList(
    [
      {
        id: order.id,
        name: deviceName,
        qrCode: qrUrl,
        model: deviceType || undefined,
        location: order.orderCode,
        serialNumber: sn,
      },
    ],
    `Tem_QR_BienTan_${sn}`,
    {
      printerDriver: 'pdf_virtual',
      printerDpi: 203,
      printMode: 'direct_thermal',
      printDarkness: 8,
      printSpeed: 4,
      template: 'mobile_standard',
      presetSize: '50x50',
      widthMm: 50,
      heightMm: 50,
      qrSizePx: 115,
      titleFontSize: 11,
      codeFontSize: 11,
      layoutOrder: 'qr_top',
      textAlign: 'center',
      paddingMm: 2,
      borderWidthPx: 1.5,
      borderRadiusPx: 4,
      showBorder: true,
      showName: true,
      showModel: true,
      showLocation: true,
      showCodeText: false,
      showSerialNumber: true,
    }
  );
}

interface OrderInverterQrCardProps {
  order: RepairOrder;
  showToast?: (msg: string) => void;
}

export const OrderInverterQrCard: React.FC<OrderInverterQrCardProps> = ({
  order,
  showToast,
}) => {
  const sn = resolveOrderSerialNumber(order);
  const qrPayload = buildInverterQrUrl(sn);
  const [qrImg, setQrImg] = useState<string>('');
  const [copiedSn, setCopiedSn] = useState(false);

  useEffect(() => {
    let active = true;
    generateQrDataUrl(qrPayload).then((url) => {
      if (active) setQrImg(url);
    });
    return () => {
      active = false;
    };
  }, [qrPayload]);

  const handleCopySn = () => {
    navigator.clipboard.writeText(sn);
    setCopiedSn(true);
    showToast?.(`Đã sao chép số S/N: ${sn}`);
    setTimeout(() => setCopiedSn(false), 2000);
  };

  const handleOpenCustomerView = () => {
    window.open(qrPayload, '_blank', 'noopener,noreferrer');
  };

  return (
    <div
      style={{
        background: 'linear-gradient(135deg, #f5f3ff 0%, #eff6ff 100%)',
        border: '1.5px solid #c7d2fe',
        borderRadius: '12px',
        padding: '14px',
        display: 'flex',
        alignItems: 'center',
        gap: '14px',
        flexWrap: 'wrap',
      }}
    >
      <div
        style={{
          width: '104px',
          height: '104px',
          background: '#fff',
          borderRadius: '10px',
          border: '1px solid #cbd5e1',
          padding: '6px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          flexShrink: 0,
        }}
      >
        {qrImg ? (
          <img
            src={qrImg}
            alt={`QR ${sn}`}
            style={{ width: '100%', height: '100%', objectFit: 'contain' }}
          />
        ) : (
          <QrCode size={40} color="#94a3b8" />
        )}
      </div>

      <div style={{ flex: 1, minWidth: '190px' }}>
        <div
          style={{
            fontSize: '0.74rem',
            fontWeight: 700,
            color: '#4338ca',
            display: 'flex',
            alignItems: 'center',
            gap: '5px',
          }}
        >
          <Zap size={13} />
          MÃ QR BIẾN TẦN (THEO SỐ S/N)
        </div>
        <div
          style={{
            fontFamily: 'monospace',
            fontSize: '1.12rem',
            fontWeight: 900,
            color: '#0f172a',
            margin: '3px 0 4px 0',
            wordBreak: 'break-all',
          }}
        >
          S/N: {sn}
        </div>
        <div style={{ fontSize: '0.78rem', color: '#475569', marginBottom: '10px' }}>
          Khách hàng quét mã QR này để xem toàn bộ thông tin, trạng thái bảo hành và lịch sử sửa chữa biến tần.
        </div>
        <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => void printOrderInverterQr(order)}
            style={{
              background: '#4f46e5',
              color: '#fff',
              border: 'none',
              padding: '6px 12px',
              borderRadius: '7px',
              fontSize: '0.8rem',
              fontWeight: 600,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '5px',
            }}
          >
            <Printer size={14} />
            In tem QR
          </button>
          <button
            type="button"
            onClick={handleCopySn}
            style={{
              background: copiedSn ? '#ecfdf5' : '#fff',
              color: copiedSn ? '#059669' : '#334155',
              border: `1px solid ${copiedSn ? '#a7f3d0' : '#cbd5e1'}`,
              padding: '6px 10px',
              borderRadius: '7px',
              fontSize: '0.8rem',
              fontWeight: 600,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '5px',
            }}
          >
            {copiedSn ? <Check size={14} /> : <Copy size={14} />}
            {copiedSn ? 'Đã copy S/N' : 'Copy S/N'}
          </button>
          <button
            type="button"
            onClick={handleOpenCustomerView}
            style={{
              background: '#fff',
              color: '#2563eb',
              border: '1px solid #bfdbfe',
              padding: '6px 10px',
              borderRadius: '7px',
              fontSize: '0.8rem',
              fontWeight: 600,
              cursor: 'pointer',
              display: 'inline-flex',
              alignItems: 'center',
              gap: '5px',
            }}
          >
            <ExternalLink size={14} />
            Xem trang khách
          </button>
        </div>
      </div>
    </div>
  );
};

interface OrderInverterQrModalProps {
  order: RepairOrder | null;
  onClose: () => void;
  showToast?: (msg: string) => void;
}

export const OrderInverterQrModal: React.FC<OrderInverterQrModalProps> = ({
  order,
  onClose,
  showToast,
}) => {
  const sn = order ? resolveOrderSerialNumber(order) : '';
  const qrPayload = sn ? buildInverterQrUrl(sn) : '';
  const [qrImg, setQrImg] = useState<string>('');
  const [copiedLink, setCopiedLink] = useState(false);

  useEffect(() => {
    if (!qrPayload) return;
    let active = true;
    generateQrDataUrl(qrPayload).then((url) => {
      if (active) setQrImg(url);
    });
    return () => {
      active = false;
    };
  }, [qrPayload]);

  if (!order) return null;

  const deviceName = resolveOrderDeviceName(order);
  const deviceType = resolveOrderDeviceType(order);

  return (
    <div className="orders-modal-overlay" style={{ zIndex: 1200 }}>
      <div className="orders-modal-card" style={{ maxWidth: '460px', width: '92vw' }}>
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <QrCode size={20} color="#4f46e5" />
            <h3 style={{ margin: 0 }}>Mã QR Biến Tần Đã Được Tạo</h3>
          </div>
          <button type="button" className="close-modal-btn" onClick={onClose}>
            <X size={20} />
          </button>
        </div>

        <div style={{ padding: '18px 20px', textAlign: 'center' }}>
          <div
            style={{
              background: '#f8fafc',
              border: '1.5px solid #e2e8f0',
              borderRadius: '14px',
              padding: '16px',
              marginBottom: '14px',
            }}
          >
            {qrImg ? (
              <img
                src={qrImg}
                alt={`QR ${sn}`}
                style={{ width: '190px', height: '190px', margin: '0 auto', display: 'block' }}
              />
            ) : (
              <div style={{ height: '190px', display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#94a3b8' }}>
                Đang tạo mã QR...
              </div>
            )}

            <div
              style={{
                marginTop: '10px',
                fontFamily: 'monospace',
                fontSize: '1.2rem',
                fontWeight: 900,
                color: '#4338ca',
              }}
            >
              S/N: {sn}
            </div>
            <div style={{ fontWeight: 700, fontSize: '0.98rem', color: '#0f172a', marginTop: '4px' }}>
              {deviceName}
            </div>
            {deviceType && (
              <div style={{ fontSize: '0.82rem', color: '#64748b' }}>Model: {deviceType}</div>
            )}
            <div style={{ fontSize: '0.8rem', color: '#475569', marginTop: '6px' }}>
              Mã đơn: <strong>{order.orderCode}</strong> • KH: <strong>{order.customerName}</strong>
            </div>
          </div>

          <p style={{ fontSize: '0.82rem', color: '#475569', margin: '0 0 14px 0' }}>
            In và dán tem QR này lên biến tần. Khi khách hàng quét mã QR, hệ thống sẽ hiển thị toàn bộ thông tin của máy.
          </p>

          <div style={{ display: 'flex', gap: '8px', justifyContent: 'center', flexWrap: 'wrap' }}>
            <button
              type="button"
              onClick={() => void printOrderInverterQr(order)}
              className="btn-submit"
              style={{ background: '#4f46e5', display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <Printer size={15} />
              In tem QR
            </button>
            <button
              type="button"
              className="btn-cancel"
              onClick={() => {
                navigator.clipboard.writeText(qrPayload);
                setCopiedLink(true);
                showToast?.('Đã sao chép đường dẫn QR biến tần');
                setTimeout(() => setCopiedLink(false), 2000);
              }}
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              {copiedLink ? <Check size={14} /> : <Copy size={14} />}
              {copiedLink ? 'Đã copy link' : 'Copy link QR'}
            </button>
            <button
              type="button"
              className="btn-cancel"
              onClick={() => window.open(qrPayload, '_blank', 'noopener,noreferrer')}
              style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
            >
              <ExternalLink size={14} />
              Xem trước
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
