import React, { useEffect, useState, useCallback } from 'react';
import {
  Zap,
  QrCode,
  Search,
  ShieldCheck,
  Clock,
  CheckCircle2,
  AlertCircle,
  Wrench,
  Calendar,
  User,
  Image as ImageIcon,
  Phone,
  ArrowLeft,
  X,
  FileText,
} from '@/components/icons';
import type { PublicInverterLookupResponse } from '../../types/customer';
import {
  extractSerialFromQrInput,
  lookupPublicInverterBySerial,
} from '../../utils/portalApi';
import { getPortalSupportConfig } from '../../utils/portalConfigApi';
import { isVideoMediaItem } from '../../utils/statusMediaUtils';

interface PublicInverterViewProps {
  initialSerial: string;
  onNavigatePortal?: () => void;
  onNavigateLogin?: () => void;
}

export const PublicInverterView: React.FC<PublicInverterViewProps> = ({
  initialSerial,
  onNavigatePortal,
  onNavigateLogin,
}) => {
  const [searchSn, setSearchSn] = useState<string>(initialSerial);
  const [data, setData] = useState<PublicInverterLookupResponse | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);
  const [hotline, setHotline] = useState<string>('0964 266 771');
  const [zaloUrl, setZaloUrl] = useState<string>('');
  const [previewMedia, setPreviewMedia] = useState<{ url: string; caption?: string | null; isVideo?: boolean } | null>(null);

  const loadBySerial = useCallback(async (raw: string) => {
    const sn = extractSerialFromQrInput(raw);
    if (!sn) {
      setLoading(false);
      setError('Vui lòng nhập hoặc quét số S/N của biến tần');
      setData(null);
      return;
    }
    setLoading(true);
    setError(null);
    const res = await lookupPublicInverterBySerial(sn);
    if (res.success && res.data) {
      setData(res.data);
      setSearchSn(res.data.serialNumber || sn);
    } else {
      setData(null);
      setError(res.message || `Không tìm thấy thông tin biến tần với số S/N: ${sn}`);
    }
    setLoading(false);
  }, []);

  useEffect(() => {
    setSearchSn(initialSerial);
    void loadBySerial(initialSerial);
  }, [initialSerial, loadBySerial]);

  useEffect(() => {
    getPortalSupportConfig()
      .then((cfg) => {
        if (cfg?.hotlineNumber) setHotline(cfg.hotlineNumber);
        if (cfg?.zaloUrl) setZaloUrl(cfg.zaloUrl);
      })
      .catch(() => {});
  }, []);

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    const sn = extractSerialFromQrInput(searchSn);
    if (!sn) return;
    window.location.hash = `#inverter/${encodeURIComponent(sn)}`;
    void loadBySerial(sn);
  };

  const latest = data?.latestOrder;
  const mainSteps = (latest?.workflowSteps || []).filter((s) => s.stepType !== 'TERMINAL');
  const currentStepIdx = latest
    ? mainSteps.findIndex(
        (s) =>
          (latest.workflowStepId && s.id === latest.workflowStepId) ||
          s.mappedStatus === latest.status
      )
    : -1;

  const formatDate = (val?: string | null) => {
    if (!val) return '—';
    const d = new Date(val);
    if (Number.isNaN(d.getTime())) return val;
    return d.toLocaleDateString('vi-VN');
  };

  const formatDateTime = (val?: string | null) => {
    if (!val) return '—';
    const d = new Date(val);
    if (Number.isNaN(d.getTime())) return val;
    return d.toLocaleString('vi-VN');
  };

  return (
    <div
      style={{
        minHeight: '100vh',
        background: 'linear-gradient(180deg, #f2f6fc 0%, #f4f7fb 100%)',
        color: '#0f172a',
        paddingBottom: '48px',
      }}
    >
      {/* Top Bar */}
      <header
        style={{
          background: '#182944',
          color: '#fff',
          padding: '14px 20px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '12px',
          boxShadow: '0 2px 10px rgba(24, 41, 68, 0.18)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <div
            style={{
              width: '36px',
              height: '36px',
              borderRadius: '10px',
              background: 'linear-gradient(135deg, #263f63, #55c7e8)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
            }}
          >
            <Zap size={20} color="#fff" />
          </div>
          <div>
            <div style={{ fontWeight: 800, fontSize: '1rem', letterSpacing: '0.2px' }}>
              INVERTER LIKENEW
            </div>
            <div style={{ fontSize: '0.75rem', color: '#94a3b8' }}>
              Hồ sơ điện tử & Tra cứu biến tần qua mã QR
            </div>
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          {onNavigatePortal && (
            <button
              type="button"
              onClick={onNavigatePortal}
              style={{
                background: 'rgba(255,255,255,0.1)',
                color: '#fff',
                border: '1px solid rgba(255,255,255,0.2)',
                padding: '7px 12px',
                borderRadius: '8px',
                fontSize: '0.82rem',
                fontWeight: 600,
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '5px',
              }}
            >
              <ArrowLeft size={14} />
              Cổng Khách Hàng
            </button>
          )}
          {onNavigateLogin && (
            <button
              type="button"
              onClick={onNavigateLogin}
              style={{
                background: '#4778b8',
                color: '#fff',
                border: 'none',
                padding: '7px 14px',
                borderRadius: '8px',
                fontSize: '0.82rem',
                fontWeight: 600,
                cursor: 'pointer',
              }}
            >
              Đăng nhập
            </button>
          )}
        </div>
      </header>

      <main style={{ maxWidth: '880px', margin: '0 auto', padding: '20px 16px' }}>
        {/* Search bar */}
        <form
          onSubmit={handleSearch}
          style={{
            display: 'flex',
            gap: '8px',
            marginBottom: '20px',
            background: '#fff',
            padding: '10px',
            borderRadius: '14px',
            border: '1px solid #e2e8f0',
            boxShadow: '0 2px 8px rgba(15, 23, 42, 0.04)',
          }}
        >
          <div style={{ position: 'relative', flex: 1 }}>
            <Search
              size={16}
              style={{
                position: 'absolute',
                left: '12px',
                top: '50%',
                transform: 'translateY(-50%)',
                color: '#94a3b8',
              }}
            />
            <input
              type="text"
              value={searchSn}
              onChange={(e) => setSearchSn(e.target.value)}
              placeholder="Nhập số Serial (S/N) biến tần để tra cứu..."
              style={{
                width: '100%',
                padding: '9px 12px 9px 36px',
                borderRadius: '9px',
                border: '1px solid #cbd5e1',
                fontSize: '0.9rem',
                outline: 'none',
              }}
            />
          </div>
          <button
            type="submit"
            disabled={loading}
            style={{
              background: 'linear-gradient(135deg, #263f63 0%, #4778b8 100%)',
              color: '#fff',
              border: 'none',
              padding: '0 18px',
              borderRadius: '9px',
              fontWeight: 700,
              fontSize: '0.88rem',
              cursor: 'pointer',
            }}
          >
            {loading ? 'Đang tìm...' : 'Tra cứu'}
          </button>
        </form>

        {loading ? (
          <div
            style={{
              background: '#fff',
              borderRadius: '16px',
              padding: '48px 20px',
              textAlign: 'center',
              border: '1px solid #e2e8f0',
            }}
          >
            <QrCode size={42} color="#263f63" style={{ margin: '0 auto 10px' }} />
            <div style={{ fontWeight: 700, fontSize: '1.05rem' }}>
              Đang tải thông tin biến tần...
            </div>
          </div>
        ) : error || !data ? (
          <div
            style={{
              background: '#fff',
              borderRadius: '16px',
              padding: '44px 20px',
              textAlign: 'center',
              border: '1px solid #fecaca',
            }}
          >
            <AlertCircle size={44} color="#dc2626" style={{ margin: '0 auto 10px' }} />
            <div style={{ fontWeight: 700, fontSize: '1.08rem', color: '#991b1b' }}>
              Không tìm thấy thông tin biến tần
            </div>
            <p style={{ color: '#64748b', fontSize: '0.9rem', marginTop: '6px' }}>
              {error || 'Vui lòng kiểm tra lại số Serial (S/N) trên tem QR hoặc liên hệ xưởng.'}
            </p>
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            {/* Hero Summary Card */}
            <section
              style={{
                background: 'linear-gradient(135deg, #0a1628 0%, #263f63 58%, #4778b8 100%)',
                color: '#fff',
                borderRadius: '18px',
                padding: '22px',
                boxShadow: '0 10px 25px rgba(38, 63, 99, 0.24)',
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '12px', flexWrap: 'wrap' }}>
                <div>
                  <div
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '6px',
                      background: 'rgba(255,255,255,0.16)',
                      padding: '4px 10px',
                      borderRadius: '999px',
                      fontFamily: 'monospace',
                      fontWeight: 800,
                      fontSize: '0.84rem',
                      marginBottom: '10px',
                    }}
                  >
                    <QrCode size={14} />
                    S/N: {data.serialNumber}
                  </div>
                  <h1 style={{ margin: 0, fontSize: '1.45rem', fontWeight: 800, lineHeight: 1.25 }}>
                    {data.deviceName || 'Biến tần'}
                  </h1>
                  {data.deviceType && (
                    <div style={{ marginTop: '4px', color: '#c7d2fe', fontSize: '0.92rem' }}>
                      Model / Loại: <strong>{data.deviceType}</strong>
                    </div>
                  )}
                </div>

                <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '6px' }}>
                  {latest && (
                    <span
                      style={{
                        background: latest.workflowStepColor || '#10b981',
                        color: '#fff',
                        padding: '5px 12px',
                        borderRadius: '999px',
                        fontSize: '0.82rem',
                        fontWeight: 700,
                      }}
                    >
                      {latest.workflowStepName || latest.friendlyStatus || latest.statusLabel}
                    </span>
                  )}
                  <span
                    style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '5px',
                      background: data.underWarranty ? 'rgba(16,185,129,0.22)' : 'rgba(255,255,255,0.12)',
                      color: data.underWarranty ? '#a7f3d0' : '#e2e8f0',
                      padding: '4px 10px',
                      borderRadius: '999px',
                      fontSize: '0.78rem',
                      fontWeight: 700,
                    }}
                  >
                    <ShieldCheck size={14} />
                    {data.underWarranty
                      ? `Bảo hành${data.warrantyExpiry ? ` đến ${formatDate(data.warrantyExpiry)}` : ''}`
                      : 'Ngoài thời hạn bảo hành'}
                  </span>
                </div>
              </div>
            </section>

            {/* Detailed Specs Grid */}
            <section
              style={{
                background: '#fff',
                borderRadius: '16px',
                padding: '18px 20px',
                border: '1px solid #e2e8f0',
              }}
            >
              <h2 style={{ margin: '0 0 12px 0', fontSize: '1rem', fontWeight: 800, display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Wrench size={18} color="#4f46e5" />
                Thông tin chi tiết biến tần & đơn tiếp nhận
              </h2>
              <div
                style={{
                  display: 'grid',
                  gridTemplateColumns: 'repeat(auto-fit, minmax(210px, 1fr))',
                  gap: '12px',
                }}
              >
                <InfoTile label="Số Serial (S/N)" value={data.serialNumber} mono />
                <InfoTile label="Tên biến tần" value={data.deviceName || '—'} />
                <InfoTile label="Model / Loại thiết bị" value={data.deviceType || 'Chưa cập nhật'} />
                <InfoTile label="Mã đơn gần nhất" value={latest?.orderCode || '—'} mono />
                <InfoTile label="Khách hàng" value={data.customerName || '—'} />
                <InfoTile
                  label="Trạng thái bảo hành"
                  value={
                    data.underWarranty
                      ? `Có bảo hành${data.warrantyExpiry ? ` (đến ${formatDate(data.warrantyExpiry)})` : ''}`
                      : 'Không áp dụng'
                  }
                />
                <InfoTile label="Ngày tiếp nhận" value={formatDateTime(latest?.receivedAt || latest?.receivedDate)} />
                <InfoTile label="Dự kiến hoàn thành" value={formatDate(latest?.estimatedDone || latest?.expectedDeliveryDate)} />
                {latest?.completedAt && (
                  <InfoTile label="Ngày hoàn thành" value={formatDateTime(latest.completedAt)} />
                )}
                {latest?.deliveredAt && (
                  <InfoTile label="Ngày bàn giao" value={formatDateTime(latest.deliveredAt)} />
                )}
                {latest?.assignedTechnicianName && (
                  <InfoTile label="Kỹ thuật viên phụ trách" value={latest.assignedTechnicianName} />
                )}
                <InfoTile label="Tổng số lần tiếp nhận" value={`${data.totalRepairCount} lần`} />
              </div>

              {data.description && (
                <div
                  style={{
                    marginTop: '14px',
                    padding: '12px 14px',
                    background: '#f8fafc',
                    borderRadius: '10px',
                    border: '1px solid #e2e8f0',
                  }}
                >
                  <div style={{ fontSize: '0.76rem', fontWeight: 700, color: '#64748b', marginBottom: '4px' }}>
                    MÔ TẢ LỖI / YÊU CẦU KỸ THUẬT
                  </div>
                  <div style={{ fontSize: '0.9rem', color: '#1e293b', whiteSpace: 'pre-wrap' }}>
                    {data.description}
                  </div>
                </div>
              )}
            </section>

            {/* Workflow Progress */}
            {latest && mainSteps.length > 0 && (
              <section
                style={{
                  background: '#fff',
                  borderRadius: '16px',
                  padding: '18px 20px',
                  border: '1px solid #e2e8f0',
                }}
              >
                <h2 style={{ margin: '0 0 14px 0', fontSize: '1rem', fontWeight: 800, display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Clock size={18} color="#2563eb" />
                  Tiến độ xử lý biến tần ({latest.orderCode})
                </h2>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '8px' }}>
                  {mainSteps.map((step, idx) => {
                    const isDone = currentStepIdx > idx;
                    const isCurr = currentStepIdx === idx;
                    return (
                      <div
                        key={step.id}
                        style={{
                          flex: '1 1 120px',
                          padding: '10px 12px',
                          borderRadius: '10px',
                          border: isCurr
                            ? `2px solid ${step.color || '#4778b8'}`
                            : isDone
                            ? '1px solid #6ee7b7'
                            : '1px solid #e2e8f0',
                          background: isCurr
                            ? '#e8eff8'
                            : isDone
                            ? '#d1fae5'
                            : '#f8fafc',
                        }}
                      >
                        <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.78rem', fontWeight: 700, color: isCurr ? '#263f63' : isDone ? '#065f46' : '#64748b' }}>
                          {isDone ? <CheckCircle2 size={14} /> : <span>#{idx + 1}</span>}
                          <span>{step.name}</span>
                        </div>
                      </div>
                    );
                  })}
                </div>
              </section>
            )}

            {/* Updates & Media */}
            {latest && (latest.updates?.length > 0 || latest.media?.length > 0) && (
              <section
                style={{
                  background: '#fff',
                  borderRadius: '16px',
                  padding: '18px 20px',
                  border: '1px solid #e2e8f0',
                }}
              >
                {latest.media && latest.media.length > 0 && (
                  <div style={{ marginBottom: latest.updates?.length ? '20px' : 0 }}>
                    <h2 style={{ margin: '0 0 12px 0', fontSize: '1rem', fontWeight: 800, display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <ImageIcon size={18} color="#0284c7" />
                      Hình ảnh / Video kiểm tra & nghiệm thu ({latest.media.length})
                    </h2>
                    <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(140px, 1fr))', gap: '10px' }}>
                      {latest.media.map((m) => {
                        const mediaSrc = m.fileUrl || m.mediaUrl || '';
                        const isVid = isVideoMediaItem({ imageUrl: mediaSrc, mediaType: m.mediaType || undefined });
                        return (
                          <div
                            key={m.id || mediaSrc}
                            onClick={() => setPreviewMedia({ url: mediaSrc, caption: m.caption, isVideo: isVid })}
                            style={{
                              borderRadius: '10px',
                              overflow: 'hidden',
                              border: '1px solid #e2e8f0',
                              cursor: 'pointer',
                              background: '#0f172a',
                            }}
                          >
                            {isVid ? (
                              <video
                                src={mediaSrc}
                                style={{ width: '100%', height: '120px', objectFit: 'cover', display: 'block' }}
                              />
                            ) : (
                              <img
                                src={mediaSrc}
                                alt={m.caption || 'Ảnh biến tần'}
                                style={{ width: '100%', height: '120px', objectFit: 'cover', display: 'block' }}
                              />
                            )}
                            {m.caption && (
                              <div style={{ padding: '6px 8px', background: '#fff', fontSize: '0.75rem', color: '#475569' }}>
                                {m.caption}
                              </div>
                            )}
                          </div>
                        );
                      })}
                    </div>
                  </div>
                )}

                {latest.updates && latest.updates.length > 0 && (
                  <div>
                    <h2 style={{ margin: '0 0 12px 0', fontSize: '1rem', fontWeight: 800, display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <FileText size={18} color="#4778b8" />
                      Nhật ký cập nhật kỹ thuật ({latest.updates.length})
                    </h2>
                    <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
                      {latest.updates.map((u) => (
                        <div
                          key={u.id}
                          style={{
                            padding: '12px 14px',
                            borderRadius: '10px',
                            background: '#f8fafc',
                            borderLeft: '3px solid #4778b8',
                          }}
                        >
                          <div style={{ display: 'flex', justifyContent: 'space-between', gap: '8px', flexWrap: 'wrap' }}>
                            <strong style={{ fontSize: '0.9rem', color: '#0f172a' }}>{u.title}</strong>
                            <span style={{ fontSize: '0.76rem', color: '#64748b' }}>
                              {formatDateTime(u.publishedAt)}
                            </span>
                          </div>
                          {(u.message || u.content) && (
                            <p style={{ margin: '6px 0 0 0', fontSize: '0.86rem', color: '#334155', whiteSpace: 'pre-wrap' }}>
                              {u.message || u.content}
                            </p>
                          )}
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </section>
            )}

            {/* Full Repair History for this SN */}
            {data.repairHistory && data.repairHistory.length > 1 && (
              <section
                style={{
                  background: '#fff',
                  borderRadius: '16px',
                  padding: '18px 20px',
                  border: '1px solid #e2e8f0',
                }}
              >
                <h2 style={{ margin: '0 0 12px 0', fontSize: '1rem', fontWeight: 800, display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <Calendar size={18} color="#059669" />
                  Lịch sử sửa chữa / bảo hành của biến tần này ({data.repairHistory.length} lần)
                </h2>
                <div style={{ display: 'flex', flexDirection: 'column', gap: '8px' }}>
                  {data.repairHistory.map((ord) => (
                    <div
                      key={ord.id}
                      style={{
                        padding: '10px 14px',
                        borderRadius: '10px',
                        border: '1px solid #e2e8f0',
                        display: 'flex',
                        justifyContent: 'space-between',
                        alignItems: 'center',
                        flexWrap: 'wrap',
                        gap: '8px',
                      }}
                    >
                      <div>
                        <div style={{ fontWeight: 700, fontSize: '0.9rem' }}>
                          {ord.orderCode} — {ord.deviceName || ord.orderTitle}
                        </div>
                        <div style={{ fontSize: '0.78rem', color: '#64748b' }}>
                          Tiếp nhận: {formatDate(ord.receivedAt || ord.receivedDate)}
                          {ord.description ? ` • ${ord.description}` : ''}
                        </div>
                      </div>
                      <span
                        style={{
                          padding: '4px 10px',
                          borderRadius: '999px',
                          fontSize: '0.76rem',
                          fontWeight: 700,
                          background: '#e8eff8',
                          color: '#263f63',
                        }}
                      >
                        {ord.workflowStepName || ord.friendlyStatus || ord.statusLabel}
                      </span>
                    </div>
                  ))}
                </div>
              </section>
            )}

            {/* Support Footer */}
            <section
              style={{
                background: '#fff',
                borderRadius: '16px',
                padding: '16px 20px',
                border: '1px solid #e2e8f0',
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                flexWrap: 'wrap',
                gap: '12px',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <User size={20} color="#263f63" />
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.9rem' }}>Cần hỗ trợ kỹ thuật cho biến tần này?</div>
                  <div style={{ fontSize: '0.8rem', color: '#64748b' }}>Hotline kỹ thuật: <strong>{hotline}</strong></div>
                </div>
              </div>
              <div style={{ display: 'flex', gap: '8px' }}>
                <a
                  href={`tel:${hotline.replace(/\s+/g, '')}`}
                  style={{
                    background: '#16a34a',
                    color: '#fff',
                    textDecoration: 'none',
                    padding: '8px 14px',
                    borderRadius: '8px',
                    fontSize: '0.84rem',
                    fontWeight: 700,
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                  }}
                >
                  <Phone size={15} />
                  Gọi ngay
                </a>
                {zaloUrl && (
                  <a
                    href={zaloUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    style={{
                      background: '#0284c7',
                      color: '#fff',
                      textDecoration: 'none',
                      padding: '8px 14px',
                      borderRadius: '8px',
                      fontSize: '0.84rem',
                      fontWeight: 700,
                    }}
                  >
                    Chat Zalo
                  </a>
                )}
              </div>
            </section>
          </div>
        )}
      </main>

      {/* Media Lightbox */}
      {previewMedia && (
        <div
          onClick={() => setPreviewMedia(null)}
          style={{
            position: 'fixed',
            inset: 0,
            background: 'rgba(15, 23, 42, 0.85)',
            zIndex: 2000,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            padding: '20px',
          }}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            style={{ maxWidth: '92vw', maxHeight: '90vh', position: 'relative' }}
          >
            <button
              type="button"
              onClick={() => setPreviewMedia(null)}
              style={{
                position: 'absolute',
                top: '-14px',
                right: '-14px',
                width: '34px',
                height: '34px',
                borderRadius: '50%',
                border: 'none',
                background: '#fff',
                color: '#0f172a',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
              }}
            >
              <X size={18} />
            </button>
            {previewMedia.isVideo ? (
              <video
                src={previewMedia.url}
                controls
                autoPlay
                style={{ maxWidth: '90vw', maxHeight: '82vh', borderRadius: '10px' }}
              />
            ) : (
              <img
                src={previewMedia.url}
                alt={previewMedia.caption || 'Ảnh'}
                style={{ maxWidth: '90vw', maxHeight: '82vh', borderRadius: '10px', display: 'block' }}
              />
            )}
            {previewMedia.caption && (
              <div style={{ color: '#fff', textAlign: 'center', marginTop: '8px', fontSize: '0.88rem' }}>
                {previewMedia.caption}
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
};

const InfoTile: React.FC<{ label: string; value: string; mono?: boolean }> = ({
  label,
  value,
  mono,
}) => (
  <div
    style={{
      padding: '10px 12px',
      borderRadius: '10px',
      background: '#f8fafc',
      border: '1px solid #e2e8f0',
    }}
  >
    <div style={{ fontSize: '0.73rem', color: '#64748b', fontWeight: 600, marginBottom: '3px' }}>
      {label}
    </div>
    <div
      style={{
        fontSize: '0.9rem',
        fontWeight: 700,
        color: '#0f172a',
        fontFamily: mono ? 'monospace' : undefined,
        wordBreak: 'break-word',
      }}
    >
      {value}
    </div>
  </div>
);
