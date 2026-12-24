import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowRight,
  ArrowUpRight,
  Building2,
  CheckCircle2,
  Clock,
  Eye,
  EyeOff,
  Globe,
  Mail,
  MapPin,
  Navigation,
  Plus,
  RefreshCw,
  RotateCcw,
  Save,
  Smartphone,
  Trash2,
  UploadCloud,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import { hasPermission } from '../utils/permissions';
import {
  getAboutUsConfig,
  updateAboutUsConfig,
  type PortalSupportConfig,
} from '../utils/portalConfigApi';
import './AboutUsTab.css';

interface AboutUsTabProps {
  showToast: (message: string) => void;
  currentUser: UserInfo | null;
}

const DEFAULT_ABOUT_VALUES = {
  aboutSectionTitle: 'Giới thiệu về chúng tôi',
  aboutCardTitle: 'Inverter Like New',
  aboutSheetTitle: 'Giới thiệu về Inverter Like New',
  aboutDescription:
    'Đơn vị chuyên sâu trong sửa chữa, bảo trì và bảo hành biến tần năng lượng mặt trời & công nghiệp tại Việt Nam với quy trình minh bạch, thiết bị đo kiểm chuẩn hãng và đội ngũ kỹ sư giàu kinh nghiệm.',
  aboutWorkshopName: 'Trung tâm kỹ thuật LikeNew',
  workshopAddress:
    '243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh, Việt Nam',
  workingHours: '08:00 - 17:30 (Thứ 2 - Thứ 7)',
};

export const AboutUsTab: React.FC<AboutUsTabProps> = ({ showToast, currentUser }) => {
  const canEdit = useMemo(
    () =>
      hasPermission(currentUser, 'CUSTOMER_ACCOUNT_MANAGE') ||
      hasPermission(currentUser, 'SERVICE_CATALOG_UPDATE') ||
      hasPermission(currentUser, 'BANNER_UPDATE'),
    [currentUser]
  );

  const [loading, setLoading] = useState<boolean>(true);
  const [refreshing, setRefreshing] = useState<boolean>(false);
  const [saving, setSaving] = useState<boolean>(false);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const [updatedAt, setUpdatedAt] = useState<string | null>(null);

  // Form fields
  const [aboutVisible, setAboutVisible] = useState<boolean>(true);
  const [aboutSectionTitle, setAboutSectionTitle] = useState<string>(
    DEFAULT_ABOUT_VALUES.aboutSectionTitle
  );
  const [aboutCardTitle, setAboutCardTitle] = useState<string>(
    DEFAULT_ABOUT_VALUES.aboutCardTitle
  );
  const [aboutSheetTitle, setAboutSheetTitle] = useState<string>(
    DEFAULT_ABOUT_VALUES.aboutSheetTitle
  );
  const [aboutDescription, setAboutDescription] = useState<string>(
    DEFAULT_ABOUT_VALUES.aboutDescription
  );
  const [aboutHighlights, setAboutHighlights] = useState<string[]>([]);
  const [aboutImageUrl, setAboutImageUrl] = useState<string>('');
  const [aboutWorkshopName, setAboutWorkshopName] = useState<string>(
    DEFAULT_ABOUT_VALUES.aboutWorkshopName
  );
  const [workshopAddress, setWorkshopAddress] = useState<string>(
    DEFAULT_ABOUT_VALUES.workshopAddress
  );
  const [workingHours, setWorkingHours] = useState<string>(
    DEFAULT_ABOUT_VALUES.workingHours
  );
  const [aboutWebsiteUrl, setAboutWebsiteUrl] = useState<string>('');
  const [aboutEmail, setAboutEmail] = useState<string>('');

  // File upload state
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [filePreviewUrl, setFilePreviewUrl] = useState<string | null>(null);
  const [clearImageFlag, setClearImageFlag] = useState<boolean>(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  // Preview mode
  const [previewMode, setPreviewMode] = useState<'card' | 'sheet'>('card');

  const clearSelectedFile = useCallback(() => {
    setFilePreviewUrl((prev) => {
      if (prev && prev.startsWith('blob:')) {
        URL.revokeObjectURL(prev);
      }
      return null;
    });
    setSelectedFile(null);
  }, []);

  const applyConfigToForm = useCallback(
    (cfg: PortalSupportConfig) => {
      clearSelectedFile();
      setClearImageFlag(false);
      setAboutVisible(cfg.aboutVisible !== false);
      setAboutSectionTitle(cfg.aboutSectionTitle || DEFAULT_ABOUT_VALUES.aboutSectionTitle);
      setAboutCardTitle(cfg.aboutCardTitle || DEFAULT_ABOUT_VALUES.aboutCardTitle);
      setAboutSheetTitle(cfg.aboutSheetTitle || DEFAULT_ABOUT_VALUES.aboutSheetTitle);
      setAboutDescription(cfg.aboutDescription || DEFAULT_ABOUT_VALUES.aboutDescription);
      setAboutHighlights(Array.isArray(cfg.aboutHighlights) ? [...cfg.aboutHighlights] : []);
      setAboutImageUrl(cfg.aboutImageUrl || '');
      setAboutWorkshopName(cfg.aboutWorkshopName || DEFAULT_ABOUT_VALUES.aboutWorkshopName);
      setWorkshopAddress(cfg.workshopAddress || DEFAULT_ABOUT_VALUES.workshopAddress);
      setWorkingHours(cfg.workingHours || DEFAULT_ABOUT_VALUES.workingHours);
      setAboutWebsiteUrl(cfg.aboutWebsiteUrl || '');
      setAboutEmail(cfg.aboutEmail || '');
      setUpdatedAt(cfg.updatedAt || null);
    },
    [clearSelectedFile]
  );

  const fetchConfig = useCallback(
    async (isRefresh = false) => {
      if (isRefresh) setRefreshing(true);
      else setLoading(true);
      setErrorMsg(null);
      try {
        const cfg = await getAboutUsConfig();
        if (cfg) {
          applyConfigToForm(cfg);
        }
      } catch (err) {
        const msg =
          err instanceof Error
            ? err.message
            : 'Không thể tải cấu hình Giới thiệu về chúng tôi';
        setErrorMsg(msg);
        showToast(msg);
      } finally {
        setLoading(false);
        setRefreshing(false);
      }
    },
    [applyConfigToForm, showToast]
  );

  useEffect(() => {
    void fetchConfig();
  }, [fetchConfig]);

  useEffect(() => {
    return () => {
      if (filePreviewUrl && filePreviewUrl.startsWith('blob:')) {
        URL.revokeObjectURL(filePreviewUrl);
      }
    };
  }, [filePreviewUrl]);

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (filePreviewUrl && filePreviewUrl.startsWith('blob:')) {
      URL.revokeObjectURL(filePreviewUrl);
    }
    setSelectedFile(file);
    setFilePreviewUrl(URL.createObjectURL(file));
    setClearImageFlag(false);
    e.target.value = '';
  };

  const handleUseDefaultImage = () => {
    clearSelectedFile();
    setAboutImageUrl('');
    setClearImageFlag(true);
  };

  const handleHighlightChange = (idx: number, value: string) => {
    setAboutHighlights((prev) => prev.map((item, i) => (i === idx ? value : item)));
  };

  const handleAddHighlight = () => {
    setAboutHighlights((prev) => [...prev, '']);
  };

  const handleRemoveHighlight = (idx: number) => {
    setAboutHighlights((prev) => prev.filter((_, i) => i !== idx));
  };

  const handleResetDefaults = () => {
    clearSelectedFile();
    setAboutVisible(true);
    setAboutSectionTitle(DEFAULT_ABOUT_VALUES.aboutSectionTitle);
    setAboutCardTitle(DEFAULT_ABOUT_VALUES.aboutCardTitle);
    setAboutSheetTitle(DEFAULT_ABOUT_VALUES.aboutSheetTitle);
    setAboutDescription(DEFAULT_ABOUT_VALUES.aboutDescription);
    setAboutHighlights([]);
    setAboutImageUrl('');
    setClearImageFlag(true);
    setAboutWorkshopName(DEFAULT_ABOUT_VALUES.aboutWorkshopName);
    setWorkshopAddress(DEFAULT_ABOUT_VALUES.workshopAddress);
    setWorkingHours(DEFAULT_ABOUT_VALUES.workingHours);
    setAboutWebsiteUrl('');
    setAboutEmail('');
    showToast('Đã điền lại nội dung mặc định. Bấm "Lưu thay đổi" để áp dụng.');
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canEdit) return;

    if (!aboutSectionTitle.trim() || !aboutCardTitle.trim()) {
      setErrorMsg('Tiêu đề mục và Tên thương hiệu trên thẻ không được để trống.');
      return;
    }

    setSaving(true);
    setErrorMsg(null);
    try {
      const cleanedHighlights = aboutHighlights.map((h) => h.trim()).filter(Boolean);
      const updated = await updateAboutUsConfig(
        {
          aboutSectionTitle: aboutSectionTitle.trim(),
          aboutCardTitle: aboutCardTitle.trim(),
          aboutSheetTitle:
            aboutSheetTitle.trim() || `Giới thiệu về ${aboutCardTitle.trim()}`,
          aboutDescription: aboutDescription.trim(),
          aboutHighlights: cleanedHighlights,
          aboutImageUrl: selectedFile ? undefined : aboutImageUrl.trim(),
          clearImage: clearImageFlag && !selectedFile && !aboutImageUrl.trim(),
          aboutWorkshopName: aboutWorkshopName.trim(),
          aboutWebsiteUrl: aboutWebsiteUrl.trim(),
          aboutEmail: aboutEmail.trim(),
          aboutVisible,
          workshopAddress: workshopAddress.trim(),
          workingHours: workingHours.trim(),
        },
        selectedFile
      );
      applyConfigToForm(updated);
      showToast('Đã lưu thông tin "Giới thiệu về chúng tôi" thành công!');
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : 'Lỗi khi lưu thông tin giới thiệu';
      setErrorMsg(msg);
      showToast(msg);
    } finally {
      setSaving(false);
    }
  };

  const activePreviewImage =
    filePreviewUrl || (aboutImageUrl.trim() ? aboutImageUrl.trim() : '/home_about_building.png');
  const cleanedPreviewHighlights = aboutHighlights.map((h) => h.trim()).filter(Boolean);

  const formattedUpdatedAt = useMemo(() => {
    if (!updatedAt) return null;
    const parsed = new Date(updatedAt);
    if (Number.isNaN(parsed.getTime())) return updatedAt;
    return parsed.toLocaleString('vi-VN', {
      day: '2-digit',
      month: '2-digit',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    });
  }, [updatedAt]);

  return (
    <div className="about-us-tab">
      <div className="aut-header-card">
        <div className="aut-header-info">
          <h2>
            <Building2 size={20} />
            <span>Quản lý Giới thiệu về chúng tôi</span>
            <span className={`aut-status-pill ${aboutVisible ? 'active' : 'hidden'}`}>
              {aboutVisible ? (
                <>
                  <Eye size={13} /> Đang hiển thị trên App
                </>
              ) : (
                <>
                  <EyeOff size={13} /> Đang ẩn trên App
                </>
              )}
            </span>
          </h2>
          <p>
            Cấu hình thẻ ảnh &amp; nội dung giới thiệu doanh nghiệp hiển thị trên Trang chủ ứng dụng khách hàng (công khai cho cả khách chưa đăng nhập).
            {formattedUpdatedAt && (
              <span className="aut-updated-tag">Cập nhật lần cuối: {formattedUpdatedAt}</span>
            )}
          </p>
        </div>

        <div className="aut-header-actions">
          <button
            type="button"
            className="aut-btn aut-btn-secondary"
            onClick={() => void fetchConfig(true)}
            disabled={refreshing || saving}
          >
            <RefreshCw size={15} className={refreshing ? 'aut-spin' : ''} />
            <span>{refreshing ? 'Đang tải...' : 'Làm mới'}</span>
          </button>
          {canEdit && (
            <>
              <button
                type="button"
                className="aut-btn aut-btn-secondary"
                onClick={handleResetDefaults}
                disabled={loading || saving}
              >
                <RotateCcw size={15} />
                <span>Mặc định</span>
              </button>
              <button
                type="submit"
                form="about-us-manager-form"
                className="aut-btn aut-btn-primary"
                disabled={loading || saving}
              >
                <Save size={15} />
                <span>{saving ? 'Đang lưu...' : 'Lưu thay đổi'}</span>
              </button>
            </>
          )}
        </div>
      </div>

      {errorMsg && (
        <div className="aut-alert-error">
          <AlertCircle size={16} />
          <span>{errorMsg}</span>
        </div>
      )}

      {!canEdit && (
        <div className="aut-alert-readonly">
          <AlertCircle size={16} />
          <span>
            Tài khoản hiện tại chỉ có quyền xem. Liên hệ quản trị viên để được cấp quyền chỉnh sửa nội dung giới thiệu.
          </span>
        </div>
      )}

      {loading ? (
        <div className="aut-loading-card">Đang tải thông tin Giới thiệu về chúng tôi...</div>
      ) : (
        <div className="aut-layout">
          <form
            id="about-us-manager-form"
            className="aut-form-column"
            onSubmit={handleSubmit}
          >
            {/* Card 1: Thẻ hiển thị trên Trang chủ */}
            <section className="aut-card">
              <div className="aut-card-header">
                <h3>1. Thẻ hiển thị trên Trang chủ App</h3>
                <label className="aut-visibility-toggle" htmlFor="aut-visible-checkbox">
                  <input
                    id="aut-visible-checkbox"
                    type="checkbox"
                    checked={aboutVisible}
                    disabled={!canEdit}
                    onChange={(e) => setAboutVisible(e.target.checked)}
                  />
                  <span>Hiển thị mục này trên ứng dụng</span>
                </label>
              </div>

              <div className="aut-form-grid-2">
                <div className="aut-field">
                  <label htmlFor="aut-section-title">
                    Tiêu đề mục <span className="aut-required">*</span>
                  </label>
                  <input
                    id="aut-section-title"
                    type="text"
                    required
                    maxLength={150}
                    disabled={!canEdit}
                    value={aboutSectionTitle}
                    onChange={(e) => setAboutSectionTitle(e.target.value)}
                    placeholder="VD: Giới thiệu về chúng tôi"
                  />
                </div>
                <div className="aut-field">
                  <label htmlFor="aut-card-title">
                    Tên thương hiệu trên thẻ ảnh <span className="aut-required">*</span>
                  </label>
                  <input
                    id="aut-card-title"
                    type="text"
                    required
                    maxLength={200}
                    disabled={!canEdit}
                    value={aboutCardTitle}
                    onChange={(e) => setAboutCardTitle(e.target.value)}
                    placeholder="VD: Inverter Like New"
                  />
                </div>
              </div>

              <div className="aut-field">
                <label htmlFor="aut-workshop-address">
                  Địa chỉ hiển thị trên thẻ &amp; xưởng kỹ thuật
                </label>
                <input
                  id="aut-workshop-address"
                  type="text"
                  maxLength={500}
                  disabled={!canEdit}
                  value={workshopAddress}
                  onChange={(e) => setWorkshopAddress(e.target.value)}
                  placeholder="VD: 243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh"
                />
                <span className="aut-hint">
                  Tự động đồng bộ với địa chỉ xưởng trong cấu hình Kênh hỗ trợ Portal.
                </span>
              </div>

              <div className="aut-field">
                <label>Ảnh bìa thẻ Giới thiệu (tỉ lệ khuyên dùng 16:7 hoặc ngang)</label>
                <div className="aut-image-controls">
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="image/png,image/jpeg,image/webp,image/svg+xml"
                    style={{ display: 'none' }}
                    disabled={!canEdit}
                    onChange={handleFileChange}
                  />
                  <button
                    type="button"
                    className="aut-btn aut-btn-secondary"
                    disabled={!canEdit}
                    onClick={() => fileInputRef.current?.click()}
                  >
                    <UploadCloud size={15} />
                    <span>{selectedFile ? selectedFile.name : 'Tải ảnh bìa mới'}</span>
                  </button>
                  {(selectedFile || aboutImageUrl.trim()) && canEdit && (
                    <button
                      type="button"
                      className="aut-btn aut-btn-danger"
                      onClick={handleUseDefaultImage}
                    >
                      <Trash2 size={14} />
                      <span>Dùng ảnh mặc định</span>
                    </button>
                  )}
                </div>
                <input
                  type="text"
                  disabled={!canEdit}
                  value={aboutImageUrl}
                  onChange={(e) => {
                    clearSelectedFile();
                    setClearImageFlag(false);
                    setAboutImageUrl(e.target.value);
                  }}
                  placeholder="Hoặc dán đường dẫn ảnh (để trống sẽ dùng ảnh tòa nhà mặc định)"
                />
              </div>
            </section>

            {/* Card 2: Bảng chi tiết khi bấm "Tìm hiểu thêm" */}
            <section className="aut-card">
              <div className="aut-card-header">
                <h3>2. Nội dung chi tiết (khi bấm &quot;Tìm hiểu thêm&quot;)</h3>
              </div>

              <div className="aut-field">
                <label htmlFor="aut-sheet-title">Tiêu đề bảng giới thiệu</label>
                <input
                  id="aut-sheet-title"
                  type="text"
                  maxLength={250}
                  disabled={!canEdit}
                  value={aboutSheetTitle}
                  onChange={(e) => setAboutSheetTitle(e.target.value)}
                  placeholder="VD: Giới thiệu về Inverter Like New"
                />
              </div>

              <div className="aut-field">
                <label htmlFor="aut-description">Đoạn mô tả doanh nghiệp</label>
                <textarea
                  id="aut-description"
                  rows={4}
                  disabled={!canEdit}
                  value={aboutDescription}
                  onChange={(e) => setAboutDescription(e.target.value)}
                  placeholder="Mô tả lĩnh vực hoạt động, năng lực kỹ thuật, cam kết dịch vụ..."
                />
              </div>

              <div className="aut-field">
                <label>Điểm nổi bật / Cam kết dịch vụ (tùy chọn)</label>
                <div className="aut-highlights-list">
                  {aboutHighlights.map((item, idx) => (
                    <div key={`about-hl-${idx}`} className="aut-highlight-row">
                      <input
                        type="text"
                        disabled={!canEdit}
                        value={item}
                        onChange={(e) => handleHighlightChange(idx, e.target.value)}
                        placeholder={`VD: Thiết bị đo kiểm chuẩn hãng #${idx + 1}`}
                      />
                      {canEdit && (
                        <button
                          type="button"
                          className="aut-btn aut-btn-danger aut-btn-icon"
                          onClick={() => handleRemoveHighlight(idx)}
                          title="Xóa dòng này"
                        >
                          <Trash2 size={14} />
                        </button>
                      )}
                    </div>
                  ))}
                  {canEdit && (
                    <div>
                      <button
                        type="button"
                        className="aut-btn aut-btn-secondary"
                        onClick={handleAddHighlight}
                      >
                        <Plus size={14} />
                        <span>Thêm điểm nổi bật</span>
                      </button>
                    </div>
                  )}
                </div>
              </div>

              <div className="aut-form-grid-2">
                <div className="aut-field">
                  <label htmlFor="aut-workshop-name">Tên trung tâm kỹ thuật</label>
                  <input
                    id="aut-workshop-name"
                    type="text"
                    maxLength={200}
                    disabled={!canEdit}
                    value={aboutWorkshopName}
                    onChange={(e) => setAboutWorkshopName(e.target.value)}
                    placeholder="VD: Trung tâm kỹ thuật LikeNew"
                  />
                </div>
                <div className="aut-field">
                  <label htmlFor="aut-working-hours">Khung giờ làm việc</label>
                  <input
                    id="aut-working-hours"
                    type="text"
                    maxLength={200}
                    disabled={!canEdit}
                    value={workingHours}
                    onChange={(e) => setWorkingHours(e.target.value)}
                    placeholder="VD: 08:00 - 17:30 (Thứ 2 - Thứ 7)"
                  />
                </div>
              </div>

              <div className="aut-form-grid-2">
                <div className="aut-field">
                  <label htmlFor="aut-website">Website công ty (tùy chọn)</label>
                  <input
                    id="aut-website"
                    type="text"
                    maxLength={500}
                    disabled={!canEdit}
                    value={aboutWebsiteUrl}
                    onChange={(e) => setAboutWebsiteUrl(e.target.value)}
                    placeholder="VD: https://suachuabientan.vn"
                  />
                </div>
                <div className="aut-field">
                  <label htmlFor="aut-email">Email liên hệ (tùy chọn)</label>
                  <input
                    id="aut-email"
                    type="email"
                    maxLength={200}
                    disabled={!canEdit}
                    value={aboutEmail}
                    onChange={(e) => setAboutEmail(e.target.value)}
                    placeholder="VD: hotro@inverterlikenew.vn"
                  />
                </div>
              </div>
            </section>
          </form>

          {/* Right Column: Live Mobile Preview */}
          <aside className="aut-preview-column">
            <div className="aut-preview-card">
              <div className="aut-preview-header">
                <div className="aut-preview-title">
                  <Smartphone size={16} />
                  <span>Xem trước trên App Mobile</span>
                </div>
                <div className="aut-preview-tabs">
                  <button
                    type="button"
                    className={`aut-preview-tab ${previewMode === 'card' ? 'active' : ''}`}
                    onClick={() => setPreviewMode('card')}
                  >
                    Thẻ Trang chủ
                  </button>
                  <button
                    type="button"
                    className={`aut-preview-tab ${previewMode === 'sheet' ? 'active' : ''}`}
                    onClick={() => setPreviewMode('sheet')}
                  >
                    Bảng chi tiết
                  </button>
                </div>
              </div>

              <div className={`aut-phone-frame ${aboutVisible ? '' : 'is-hidden'}`}>
                {!aboutVisible && (
                  <div className="aut-hidden-banner">
                    <EyeOff size={14} />
                    <span>Mục này đang được tắt hiển thị trên App</span>
                  </div>
                )}

                {previewMode === 'card' ? (
                  <div className="aut-phone-home-section">
                    <div className="aut-phone-section-header">
                      <span className="aut-phone-section-title">
                        {aboutSectionTitle.trim() || DEFAULT_ABOUT_VALUES.aboutSectionTitle}
                      </span>
                      <button
                        type="button"
                        className="aut-phone-learn-more"
                        onClick={() => setPreviewMode('sheet')}
                      >
                        <span>Tìm hiểu thêm</span>
                        <ArrowRight size={14} />
                      </button>
                    </div>

                    <div
                      className="aut-phone-about-card"
                      onClick={() => setPreviewMode('sheet')}
                      role="button"
                      tabIndex={0}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' || e.key === ' ') setPreviewMode('sheet');
                      }}
                    >
                      <img
                        src={activePreviewImage}
                        alt={aboutCardTitle || 'Giới thiệu về chúng tôi'}
                        onError={(e) => {
                          e.currentTarget.src = '/home_about_building.png';
                        }}
                      />
                      <div className="aut-phone-card-gradient" />
                      <div className="aut-phone-card-content">
                        <div className="aut-phone-card-texts">
                          <div className="aut-phone-card-brand">
                            {aboutCardTitle.trim() || DEFAULT_ABOUT_VALUES.aboutCardTitle}
                          </div>
                          <div className="aut-phone-card-address">
                            {workshopAddress.trim() || DEFAULT_ABOUT_VALUES.workshopAddress}
                          </div>
                        </div>
                        <div className="aut-phone-card-arrow">
                          <ArrowUpRight size={15} />
                        </div>
                      </div>
                    </div>
                  </div>
                ) : (
                  <div className="aut-phone-sheet">
                    <div className="aut-phone-sheet-handle" />
                    <h4 className="aut-phone-sheet-title">
                      {aboutSheetTitle.trim() || DEFAULT_ABOUT_VALUES.aboutSheetTitle}
                    </h4>
                    <p className="aut-phone-sheet-desc">
                      {aboutDescription.trim() || DEFAULT_ABOUT_VALUES.aboutDescription}
                    </p>

                    {cleanedPreviewHighlights.length > 0 && (
                      <ul className="aut-phone-sheet-highlights">
                        {cleanedPreviewHighlights.map((hl, idx) => (
                          <li key={`preview-hl-${idx}`}>
                            <CheckCircle2 size={14} />
                            <span>{hl}</span>
                          </li>
                        ))}
                      </ul>
                    )}

                    {(aboutWebsiteUrl.trim() || aboutEmail.trim()) && (
                      <div className="aut-phone-contact-chips">
                        {aboutWebsiteUrl.trim() && (
                          <div className="aut-phone-contact-chip">
                            <Globe size={13} />
                            <span>{aboutWebsiteUrl.trim()}</span>
                          </div>
                        )}
                        {aboutEmail.trim() && (
                          <div className="aut-phone-contact-chip">
                            <Mail size={13} />
                            <span>{aboutEmail.trim()}</span>
                          </div>
                        )}
                      </div>
                    )}

                    <div className="aut-phone-workshop-box">
                      <div className="aut-phone-workshop-head">
                        <MapPin size={15} />
                        <span>
                          {aboutWorkshopName.trim() || DEFAULT_ABOUT_VALUES.aboutWorkshopName}
                        </span>
                      </div>
                      <div className="aut-phone-workshop-addr">
                        {workshopAddress.trim() || DEFAULT_ABOUT_VALUES.workshopAddress}
                      </div>
                      <div className="aut-phone-workshop-hours">
                        <Clock size={12} />
                        <span>
                          Giờ làm việc: {workingHours.trim() || DEFAULT_ABOUT_VALUES.workingHours}
                        </span>
                      </div>
                      <div className="aut-phone-workshop-actions">
                        <span className="aut-phone-action-primary">
                          <Navigation size={12} /> Chỉ đường
                        </span>
                        <span className="aut-phone-action-secondary">Xem bản đồ</span>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            </div>
          </aside>
        </div>
      )}
    </div>
  );
};
