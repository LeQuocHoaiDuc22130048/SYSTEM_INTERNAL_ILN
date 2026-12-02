import React, { useState, useEffect, useRef } from 'react';
import { PhoneCall, MessageSquare, Clock, MapPin, X, Save, AlertCircle, Navigation, Globe } from '@/components/icons';
import {
  getPortalSupportConfig,
  updatePortalSupportConfig,
  extractCoordsFromGoogleMapsUrl,
  type PortalSupportConfig,
} from '../utils/portalConfigApi';
import { useDialogA11y } from '../hooks/useMotion';
import { WorkshopMapPicker } from './WorkshopMapPicker';
import './PortalSupportConfigModal.css';

interface PortalSupportConfigModalProps {
  isOpen: boolean;
  onClose: () => void;
  showToast: (msg: string) => void;
}

export const PortalSupportConfigModal: React.FC<PortalSupportConfigModalProps> = ({
  isOpen,
  onClose,
  showToast,
}) => {
  const dialogRef = useRef<HTMLDivElement>(null);
  useDialogA11y(isOpen, onClose, dialogRef);
  const [loading, setLoading] = useState<boolean>(true);
  const [saving, setSaving] = useState<boolean>(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  const [hotlineNumber, setHotlineNumber] = useState<string>('0964 266 771');
  const [hotlineLabel, setHotlineLabel] = useState<string>('Liên hệ kỹ thuật');
  const [zaloUrl, setZaloUrl] = useState<string>('https://zalo.me');
  const [zaloLabel, setZaloLabel] = useState<string>('Chat Zalo Tiếp Nhận');
  const [workingHours, setWorkingHours] = useState<string>('08:00 - 17:30 (Thứ 2 - Thứ 7)');
  const [workshopAddress, setWorkshopAddress] = useState<string>(
    '243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh, Việt Nam'
  );
  const [mapUrl, setMapUrl] = useState<string>(
    'https://www.google.com/maps/search/?api=1&query=243+Quốc+Lộ+1A,+Tam+Bình,+TP+Hồ+Chí+Minh'
  );
  const [latitude, setLatitude] = useState<string>('10.854611');
  const [longitude, setLongitude] = useState<string>('106.703212');
  const [bankName, setBankName] = useState<string>('');
  const [bankBin, setBankBin] = useState<string>('');
  const [bankAccountNumber, setBankAccountNumber] = useState<string>('');
  const [bankAccountHolder, setBankAccountHolder] = useState<string>('');

  useEffect(() => {
    if (!isOpen) return;
    setLoading(true);
    setErrorMsg(null);
    getPortalSupportConfig()
      .then((cfg: PortalSupportConfig) => {
        if (cfg) {
          setHotlineNumber(cfg.hotlineNumber || '0964 266 771');
          setHotlineLabel(cfg.hotlineLabel || 'Liên hệ kỹ thuật');
          setZaloUrl(cfg.zaloUrl || '');
          setZaloLabel(cfg.zaloLabel || '');
          setWorkingHours(cfg.workingHours || '');
          setWorkshopAddress(cfg.workshopAddress || '');
          setMapUrl(cfg.mapUrl || '');
          setLatitude(cfg.latitude !== undefined && cfg.latitude !== null ? String(cfg.latitude) : '10.854611');
          setLongitude(cfg.longitude !== undefined && cfg.longitude !== null ? String(cfg.longitude) : '106.703212');
          setBankName(cfg.bankName ?? '');
          setBankBin(cfg.bankBin ?? '');
          setBankAccountNumber(cfg.bankAccountNumber ?? '');
          setBankAccountHolder(cfg.bankAccountHolder ?? '');
        }
      })
      .catch((err) => {
        setErrorMsg(err.message || 'Lỗi khi tải cấu hình');
      })
      .finally(() => {
        setLoading(false);
      });
  }, [isOpen]);

  if (!isOpen) return null;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!hotlineNumber.trim()) {
      setErrorMsg('Vui lòng nhập Số điện thoại liên hệ.');
      return;
    }

    const parsedLat = latitude.trim() ? parseFloat(latitude) : undefined;
    const parsedLng = longitude.trim() ? parseFloat(longitude) : undefined;
    if (
      parsedLat !== undefined &&
      (!Number.isFinite(parsedLat) || parsedLat < -90 || parsedLat > 90)
    ) {
      setErrorMsg('Vĩ độ (Latitude) phải nằm trong khoảng -90 đến 90.');
      return;
    }
    if (
      parsedLng !== undefined &&
      (!Number.isFinite(parsedLng) || parsedLng < -180 || parsedLng > 180)
    ) {
      setErrorMsg('Kinh độ (Longitude) phải nằm trong khoảng -180 đến 180.');
      return;
    }

    setSaving(true);
    setErrorMsg(null);
    try {
      await updatePortalSupportConfig({
        hotlineNumber: hotlineNumber.trim(),
        hotlineLabel: hotlineLabel.trim(),
        zaloUrl: zaloUrl.trim(),
        zaloLabel: zaloLabel.trim(),
        workingHours: workingHours.trim(),
        workshopAddress: workshopAddress.trim(),
        mapUrl: mapUrl.trim(),
        latitude: parsedLat,
        longitude: parsedLng,
        bankName: bankName.trim(),
        bankBin: bankBin.trim(),
        bankAccountNumber: bankAccountNumber.trim(),
        bankAccountHolder: bankAccountHolder.trim(),
      });
      showToast('Cập nhật kênh hỗ trợ Cổng Khách Hàng thành công!');
      onClose();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Lỗi khi lưu cấu hình';
      setErrorMsg(msg);
    } finally {
      setSaving(false);
    }
  };

  const parsedLatValue = parseFloat(latitude);
  const parsedLngValue = parseFloat(longitude);
  const extractedFromLink = extractCoordsFromGoogleMapsUrl(mapUrl);

  return (
    <div className="portal-config-modal-backdrop" onClick={onClose}>
      <div
        ref={dialogRef}
        className="portal-config-modal-card"
        role="dialog"
        aria-modal="true"
        aria-label="Quản lý Kênh Hỗ Trợ Khách Hàng"
        tabIndex={-1}
        onClick={(e) => e.stopPropagation()}
      >
        <div className="portal-config-modal-header">
          <div className="header-title-wrap">
            <div className="header-icon-circle">
              <PhoneCall size={20} className="header-icon" />
            </div>
            <div>
              <h3>Quản lý Kênh Hỗ Trợ Khách Hàng</h3>
              <p className="header-sub">
                Tùy chỉnh số Hotline và đường dẫn Zalo OA hiển thị trên App Mobile & Web Portal
              </p>
            </div>
          </div>
          <button type="button" className="btn-close-modal" onClick={onClose} disabled={saving}>
            <X size={18} />
          </button>
        </div>

        {errorMsg && (
          <div className="portal-config-alert-error">
            <AlertCircle size={16} />
            <span>{errorMsg}</span>
          </div>
        )}

        {loading ? (
          <div className="portal-config-loading">Đang tải cấu hình hiện tại...</div>
        ) : (
          <form onSubmit={handleSubmit}>
            <div className="portal-config-modal-body">
              <div className="config-section-title">
                <PhoneCall size={16} />
                <span>Kênh Hotline Tiếp Nhận</span>
              </div>
              <div className="form-row-2">
                <div className="form-group">
                  <label>
                    Số điện thoại Hotline <span className="required">*</span>
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="VD: 0909123456"
                    value={hotlineNumber}
                    onChange={(e) => setHotlineNumber(e.target.value)}
                  />
                  <span className="field-hint">Khi khách hàng bấm gọi, app sẽ quay số này</span>
                </div>
                <div className="form-group">
                  <label>Tên hiển thị nút Hotline</label>
                  <input
                    type="text"
                    placeholder="VD: Hotline Kỹ Thuật"
                    value={hotlineLabel}
                    onChange={(e) => setHotlineLabel(e.target.value)}
                  />
                </div>
              </div>

              <div className="config-section-title" style={{ marginTop: 14 }}>
                <MessageSquare size={16} />
                <span>Kênh Zalo Tư Vấn & Báo Giá</span>
              </div>
              <div className="form-row-2">
                <div className="form-group">
                  <label>
                    Link Zalo / Zalo OA <span className="required">*</span>
                  </label>
                  <input
                    type="text"
                    required
                    placeholder="VD: https://zalo.me/0909123456 hoặc link OA"
                    value={zaloUrl}
                    onChange={(e) => setZaloUrl(e.target.value)}
                  />
                  <span className="field-hint">Link mở trực tiếp ứng dụng Zalo trên máy khách</span>
                </div>
                <div className="form-group">
                  <label>Tên hiển thị nút Zalo</label>
                  <input
                    type="text"
                    placeholder="VD: Chat Zalo Tiếp Nhận"
                    value={zaloLabel}
                    onChange={(e) => setZaloLabel(e.target.value)}
                  />
                </div>
              </div>

              <div className="config-section-title" style={{ marginTop: 14 }}>
                <Clock size={16} />
                <span>Thời Gian & Địa Chỉ Tiếp Nhận</span>
              </div>
              <div className="form-group">
                <label>Khung giờ làm việc</label>
                <input
                  type="text"
                  placeholder="VD: 08:00 - 17:30 (Thứ 2 - Thứ 7)"
                  value={workingHours}
                  onChange={(e) => setWorkingHours(e.target.value)}
                />
              </div>
              <div className="form-group" style={{ marginTop: 10 }}>
                <label>
                  <MapPin size={14} style={{ display: 'inline', marginRight: 4, verticalAlign: 'text-bottom' }} />
                  Địa chỉ trung tâm kỹ thuật
                </label>
                <input
                  type="text"
                  placeholder="VD: 243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh"
                  value={workshopAddress}
                  onChange={(e) => setWorkshopAddress(e.target.value)}
                />
              </div>

              <div className="config-section-title" style={{ marginTop: 14 }}>
                <Navigation size={16} />
                <span>Bản Đồ Vị Trí Xưởng &amp; Tọa Độ Dẫn Đường</span>
              </div>

              <WorkshopMapPicker
                latitude={Number.isFinite(parsedLatValue) ? parsedLatValue : 10.854611}
                longitude={Number.isFinite(parsedLngValue) ? parsedLngValue : 106.703212}
                address={workshopAddress}
                onChangeCoordinates={(nextLat, nextLng) => {
                  setLatitude(String(nextLat));
                  setLongitude(String(nextLng));
                }}
                onSyncMapUrl={(nextLat, nextLng) => {
                  setMapUrl(`https://www.google.com/maps/search/?api=1&query=${nextLat},${nextLng}`);
                  showToast('Đã đồng bộ link Google Maps theo tọa độ ghim đang chọn');
                }}
              />

              <div className="form-row-2" style={{ marginTop: 10 }}>
                <div className="form-group">
                  <label>Vĩ độ (Latitude)</label>
                  <input
                    type="number"
                    step="any"
                    placeholder="10.854611"
                    value={latitude}
                    onChange={(e) => setLatitude(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label>Kinh độ (Longitude)</label>
                  <input
                    type="number"
                    step="any"
                    placeholder="106.703212"
                    value={longitude}
                    onChange={(e) => setLongitude(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-group" style={{ marginTop: 10 }}>
                <div className="label-with-action">
                  <label>
                    <Globe size={14} style={{ display: 'inline', marginRight: 4, verticalAlign: 'text-bottom' }} />
                    Đường dẫn Google Maps (khi bấm Chỉ đường / Mở ngoài)
                  </label>
                  {extractedFromLink && (
                    <button
                      type="button"
                      className="btn-extract-coords"
                      onClick={() => {
                        setLatitude(String(extractedFromLink.lat));
                        setLongitude(String(extractedFromLink.lng));
                      }}
                    >
                      Lấy tọa độ từ link
                    </button>
                  )}
                </div>
                <input
                  type="url"
                  placeholder="https://maps.google.com/?q=..."
                  value={mapUrl}
                  onChange={(e) => setMapUrl(e.target.value)}
                />
                <span className="field-hint">
                  App Mobile hiển thị bản đồ tương tác theo tọa độ ghim ở trên và dùng link này khi khách mở ứng dụng Google Maps bên ngoài.
                </span>
              </div>

              <div className="config-section-title" style={{ marginTop: 14 }}>
                <span>Tài Khoản Ngân Hàng &amp; VietQR (Báo giá — Không bắt buộc)</span>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '2fr 1fr', gap: 10 }}>
                <div className="form-group">
                  <label>Tên ngân hàng</label>
                  <input
                    type="text"
                    placeholder="VD: MB Bank (Quân Đội)"
                    value={bankName}
                    onChange={(e) => setBankName(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label>Mã BIN VietQR</label>
                  <input
                    type="text"
                    placeholder="VD: 970422"
                    value={bankBin}
                    onChange={(e) => setBankBin(e.target.value)}
                  />
                </div>
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10, marginTop: 8 }}>
                <div className="form-group">
                  <label>Số tài khoản</label>
                  <input
                    type="text"
                    placeholder="VD: 9964266771"
                    value={bankAccountNumber}
                    onChange={(e) => setBankAccountNumber(e.target.value)}
                  />
                </div>
                <div className="form-group">
                  <label>Chủ tài khoản</label>
                  <input
                    type="text"
                    placeholder="VD: CONG TY TNHH KY THUAT CONG NGHE"
                    value={bankAccountHolder}
                    onChange={(e) => setBankAccountHolder(e.target.value)}
                  />
                </div>
              </div>
              <span className="field-hint" style={{ display: 'block', marginTop: 6 }}>
                Có thể để trống nếu chưa hiển thị thông tin tài khoản &amp; mã VietQR trên báo giá khách hàng.
              </span>
            </div>

            <div className="portal-config-modal-footer">
              <button
                type="button"
                className="btn-cancel"
                onClick={onClose}
                disabled={saving}
              >
                Hủy
              </button>
              <button
                type="submit"
                className="btn-save"
                disabled={saving}
              >
                <Save size={16} />
                {saving ? 'Đang lưu...' : 'Lưu cấu hình'}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  );
};
