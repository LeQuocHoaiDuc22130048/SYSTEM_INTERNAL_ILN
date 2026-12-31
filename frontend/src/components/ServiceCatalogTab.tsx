import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import {
  CheckCircle2,
  ChevronLeft,
  Clock,
  Edit,
  Eye,
  EyeOff,
  Layers,
  PhoneCall,
  Plus,
  RefreshCw,
  Save,
  Search,
  Settings,
  Share2,
  Shield,
  ShieldCheck,
  Trash2,
  UploadCloud,
  Wrench,
  X,
} from '@/components/icons';
import { getAuthHeaders } from '../utils/auth';
import { usePermissionCheck } from '../utils/permissionContext';
import type { UserInfo } from '../mockData';
import './ServiceCatalogTab.css';

export interface ServiceCatalogItem {
  id: string;
  code: string;
  title: string;
  subtitle?: string;
  description?: string;
  highlights: string[];
  processingTime?: string;
  iconKey: string;
  imageUrl?: string;
  primaryCtaLabel?: string;
  secondaryCtaLabel?: string;
  displayOrder: number;
  isActive: boolean;
  createdAt?: string;
  updatedAt?: string;
}

interface ServiceCatalogTabProps {
  showToast: (message: string) => void;
  currentUser: UserInfo | null;
  onOpenServiceRequests?: () => void;
  pendingServiceRequestsCount?: number;
}

const ICON_OPTIONS = [
  { key: 'wrench', label: 'Cờ lê (Sửa chữa)', Icon: Wrench },
  { key: 'settings', label: 'Bánh răng (Bảo trì)', Icon: Settings },
  { key: 'shield', label: 'Khiên (Bảo hành)', Icon: ShieldCheck },
  { key: 'protection', label: 'Khiên (Bảo vệ thiết bị)', Icon: Shield },
  { key: 'headset', label: 'Tư vấn / Hỗ trợ', Icon: PhoneCall },
] as const;

const renderServiceIcon = (iconKey?: string, size = 24) => {
  switch ((iconKey || 'wrench').toLowerCase()) {
    case 'settings':
      return <Settings size={size} />;
    case 'shield':
      return <ShieldCheck size={size} />;
    case 'protection':
    case 'security':
      return <Shield size={size} />;
    case 'headset':
      return <PhoneCall size={size} />;
    default:
      return <Wrench size={size} />;
  }
};

export const ServiceCatalogTab: React.FC<ServiceCatalogTabProps> = ({
  showToast,
  onOpenServiceRequests,
  pendingServiceRequestsCount = 0,
}) => {
  const canAction = usePermissionCheck();
  const canCreate = canAction('SERVICE_CATALOG_CREATE');
  const canUpdate = canAction('SERVICE_CATALOG_UPDATE');
  const canDelete = canAction('SERVICE_CATALOG_DELETE');

  const [services, setServices] = useState<ServiceCatalogItem[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [refreshing, setRefreshing] = useState<boolean>(false);
  const [searchTerm, setSearchTerm] = useState<string>('');
  const [filterStatus, setFilterStatus] = useState<'ALL' | 'ACTIVE' | 'INACTIVE'>('ALL');

  const [showModal, setShowModal] = useState<boolean>(false);
  const [editingItem, setEditingItem] = useState<ServiceCatalogItem | null>(null);
  const [submitting, setSubmitting] = useState<boolean>(false);

  // Form states
  const [formCode, setFormCode] = useState<string>('');
  const [formTitle, setFormTitle] = useState<string>('');
  const [formSubtitle, setFormSubtitle] = useState<string>('');
  const [formDescription, setFormDescription] = useState<string>('');
  const [formHighlights, setFormHighlights] = useState<string[]>([
    'Kiểm tra lỗi chính xác',
    'Thay thế linh kiện chính hãng',
    'Bảo hành dịch vụ sau sửa chữa',
  ]);
  const [formProcessingTime, setFormProcessingTime] = useState<string>('Trong 24 - 48 giờ');
  const [formIconKey, setFormIconKey] = useState<string>('wrench');
  const [formImageUrl, setFormImageUrl] = useState<string>('');
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [filePreviewUrl, setFilePreviewUrl] = useState<string | null>(null);
  const [formPrimaryCta, setFormPrimaryCta] = useState<string>('Đặt lịch ngay');
  const [formSecondaryCta, setFormSecondaryCta] = useState<string>('Liên hệ tư vấn');
  const [formDisplayOrder, setFormDisplayOrder] = useState<number>(1);
  const [formIsActive, setFormIsActive] = useState<boolean>(true);

  const fileInputRef = useRef<HTMLInputElement>(null);

  const fetchServices = useCallback(
    async (isRefresh = false) => {
      if (isRefresh) setRefreshing(true);
      else setLoading(true);
      try {
        const res = await fetch('/api/v1/services/all', {
          headers: getAuthHeaders(),
        });
        if (res.ok) {
          const json = await res.json();
          if (Array.isArray(json?.data)) {
            setServices(json.data);
          }
        } else {
          const pubRes = await fetch('/api/v1/portal/services');
          if (pubRes.ok) {
            const pubJson = await pubRes.json();
            if (Array.isArray(pubJson?.data)) {
              setServices(pubJson.data);
            }
          } else {
            showToast('Không thể tải danh sách dịch vụ.');
          }
        }
      } catch (err) {
        console.error('Lỗi tải danh sách dịch vụ:', err);
        showToast('Lỗi kết nối máy chủ khi tải dịch vụ.');
      } finally {
        setLoading(false);
        setRefreshing(false);
      }
    },
    [showToast]
  );

  useEffect(() => {
    void fetchServices();
  }, [fetchServices]);

  useEffect(() => {
    return () => {
      if (filePreviewUrl && filePreviewUrl.startsWith('blob:')) {
        URL.revokeObjectURL(filePreviewUrl);
      }
    };
  }, [filePreviewUrl]);

  const filteredServices = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    return services.filter((item) => {
      const statusMatch =
        filterStatus === 'ALL'
          ? true
          : filterStatus === 'ACTIVE'
            ? item.isActive
            : !item.isActive;
      const searchMatch =
        q === '' ||
        item.title.toLowerCase().includes(q) ||
        item.code.toLowerCase().includes(q) ||
        (item.subtitle || '').toLowerCase().includes(q);
      return statusMatch && searchMatch;
    });
  }, [services, searchTerm, filterStatus]);

  const resetFilePreview = () => {
    if (filePreviewUrl && filePreviewUrl.startsWith('blob:')) {
      URL.revokeObjectURL(filePreviewUrl);
    }
    setSelectedFile(null);
    setFilePreviewUrl(null);
  };

  const openCreateModal = () => {
    resetFilePreview();
    setEditingItem(null);
    setFormCode('');
    setFormTitle('');
    setFormSubtitle('');
    setFormDescription('');
    setFormHighlights([
      'Kiểm tra lỗi chính xác',
      'Thay thế linh kiện chính hãng',
      'Bảo hành dịch vụ sau sửa chữa',
    ]);
    setFormProcessingTime('Trong 24 - 48 giờ');
    setFormIconKey('wrench');
    setFormImageUrl('');
    setFormPrimaryCta('Đặt lịch ngay');
    setFormSecondaryCta('Liên hệ tư vấn');
    setFormDisplayOrder(services.length + 1);
    setFormIsActive(true);
    setShowModal(true);
  };

  const openEditModal = (item: ServiceCatalogItem) => {
    resetFilePreview();
    setEditingItem(item);
    setFormCode(item.code || '');
    setFormTitle(item.title || '');
    setFormSubtitle(item.subtitle || '');
    setFormDescription(item.description || '');
    setFormHighlights(item.highlights && item.highlights.length > 0 ? [...item.highlights] : ['']);
    setFormProcessingTime(item.processingTime || 'Trong 24 - 48 giờ');
    setFormIconKey(item.iconKey || 'wrench');
    setFormImageUrl(item.imageUrl || '');
    setFormPrimaryCta(item.primaryCtaLabel || 'Đặt lịch ngay');
    setFormSecondaryCta(item.secondaryCtaLabel || 'Liên hệ tư vấn');
    setFormDisplayOrder(item.displayOrder ?? 1);
    setFormIsActive(item.isActive);
    setShowModal(true);
  };

  const handleCloseModal = () => {
    if (submitting) return;
    resetFilePreview();
    setShowModal(false);
  };

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    if (filePreviewUrl && filePreviewUrl.startsWith('blob:')) {
      URL.revokeObjectURL(filePreviewUrl);
    }
    setSelectedFile(file);
    setFilePreviewUrl(URL.createObjectURL(file));
    e.target.value = '';
  };

  const handleHighlightChange = (idx: number, value: string) => {
    setFormHighlights((prev) => prev.map((v, i) => (i === idx ? value : v)));
  };

  const handleAddHighlight = () => {
    setFormHighlights((prev) => [...prev, '']);
  };

  const handleRemoveHighlight = (idx: number) => {
    setFormHighlights((prev) => (prev.length <= 1 ? [''] : prev.filter((_, i) => i !== idx)));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!formTitle.trim()) {
      showToast('Vui lòng nhập tên dịch vụ.');
      return;
    }

    const cleanedHighlights = formHighlights.map((h) => h.trim()).filter(Boolean);
    const payload = {
      code: formCode.trim() || undefined,
      title: formTitle.trim(),
      subtitle: formSubtitle.trim() || undefined,
      description: formDescription.trim() || undefined,
      highlights: cleanedHighlights,
      processingTime: formProcessingTime.trim() || 'Trong 24 - 48 giờ',
      iconKey: formIconKey || 'wrench',
      imageUrl: selectedFile ? undefined : formImageUrl.trim(),
      primaryCtaLabel: formPrimaryCta.trim() || 'Đặt lịch ngay',
      secondaryCtaLabel: formSecondaryCta.trim() || 'Liên hệ tư vấn',
      displayOrder: Number.isFinite(formDisplayOrder) ? formDisplayOrder : 1,
      isActive: formIsActive,
    };

    setSubmitting(true);
    try {
      const url = editingItem ? `/api/v1/services/${editingItem.id}` : '/api/v1/services';
      const method = editingItem ? 'PUT' : 'POST';

      let res: Response;
      if (selectedFile) {
        const fd = new FormData();
        fd.append('data', new Blob([JSON.stringify(payload)], { type: 'application/json' }));
        fd.append('image', selectedFile);
        res = await fetch(url, {
          method,
          headers: getAuthHeaders(),
          body: fd,
        });
      } else {
        res = await fetch(url, {
          method,
          headers: {
            ...getAuthHeaders(),
            'Content-Type': 'application/json',
          },
          body: JSON.stringify(payload),
        });
      }

      if (res.ok) {
        showToast(
          editingItem
            ? `Đã cập nhật dịch vụ "${payload.title}".`
            : `Đã tạo mới dịch vụ "${payload.title}".`
        );
        resetFilePreview();
        setShowModal(false);
        await fetchServices(true);
      } else {
        const errJson = await res.json().catch(() => null);
        showToast(errJson?.message || 'Không thể lưu dịch vụ.');
      }
    } catch (err) {
      console.error('Lỗi lưu dịch vụ:', err);
      showToast('Lỗi kết nối máy chủ khi lưu dịch vụ.');
    } finally {
      setSubmitting(false);
    }
  };

  const handleToggleActive = async (item: ServiceCatalogItem) => {
    try {
      const res = await fetch(`/api/v1/services/${item.id}/toggle`, {
        method: 'PATCH',
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        showToast(
          item.isActive
            ? `Đã ẩn dịch vụ "${item.title}" trên ứng dụng.`
            : `Đã kích hoạt dịch vụ "${item.title}" trên ứng dụng.`
        );
        await fetchServices(true);
      } else {
        showToast('Không thể thay đổi trạng thái dịch vụ.');
      }
    } catch {
      showToast('Lỗi kết nối khi cập nhật trạng thái dịch vụ.');
    }
  };

  const handleDelete = async (item: ServiceCatalogItem) => {
    if (!window.confirm(`Bạn có chắc muốn xóa dịch vụ "${item.title}"?`)) return;
    try {
      const res = await fetch(`/api/v1/services/${item.id}`, {
        method: 'DELETE',
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        showToast(`Đã xóa dịch vụ "${item.title}".`);
        await fetchServices(true);
      } else {
        showToast('Không thể xóa dịch vụ.');
      }
    } catch {
      showToast('Lỗi kết nối khi xóa dịch vụ.');
    }
  };

  const activePreviewImage = filePreviewUrl || formImageUrl.trim() || null;
  const previewHighlights = formHighlights.map((h) => h.trim()).filter(Boolean);

  return (
    <div className="service-catalog-tab">
      <div className="sct-header-card">
        <div className="sct-header-info">
          <h2>
            <Layers size={20} />
            <span>Quản lý Chi tiết Dịch vụ</span>
          </h2>
          <p>
            Cấu hình nội dung trang Chi tiết dịch vụ hiển thị trên ứng dụng di động (khách xem công khai không cần đăng nhập).
          </p>
        </div>
        <div className="sct-header-actions">
          {onOpenServiceRequests && (
            <button
              type="button"
              className="sct-btn sct-btn-secondary"
              onClick={onOpenServiceRequests}
            >
              <Clock size={16} />
              <span>
                Yêu cầu dịch vụ
                {pendingServiceRequestsCount > 0 ? ` (${pendingServiceRequestsCount})` : ''}
              </span>
            </button>
          )}
          <button
            type="button"
            className="sct-btn sct-btn-secondary"
            onClick={() => void fetchServices(true)}
            disabled={refreshing}
          >
            <RefreshCw size={16} />
            <span>{refreshing ? 'Đang tải...' : 'Làm mới'}</span>
          </button>
          {canCreate && (
            <button type="button" className="sct-btn sct-btn-primary" onClick={openCreateModal}>
              <Plus size={16} />
              <span>Thêm dịch vụ</span>
            </button>
          )}
        </div>
      </div>

      <div className="sct-toolbar">
        <div className="sct-search-box">
          <Search size={16} />
          <input
            type="text"
            placeholder="Tìm theo tên dịch vụ, mã hoặc mô tả ngắn..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
          />
        </div>
        <div className="sct-filter-pills">
          <button
            type="button"
            className={`sct-pill ${filterStatus === 'ALL' ? 'active' : ''}`}
            onClick={() => setFilterStatus('ALL')}
          >
            Tất cả ({services.length})
          </button>
          <button
            type="button"
            className={`sct-pill ${filterStatus === 'ACTIVE' ? 'active' : ''}`}
            onClick={() => setFilterStatus('ACTIVE')}
          >
            Đang hiển thị ({services.filter((s) => s.isActive).length})
          </button>
          <button
            type="button"
            className={`sct-pill ${filterStatus === 'INACTIVE' ? 'active' : ''}`}
            onClick={() => setFilterStatus('INACTIVE')}
          >
            Đang ẩn ({services.filter((s) => !s.isActive).length})
          </button>
        </div>
      </div>

      {loading ? (
        <div className="sct-empty">Đang tải danh sách dịch vụ...</div>
      ) : filteredServices.length === 0 ? (
        <div className="sct-empty">
          Không tìm thấy dịch vụ nào. Bấm <strong>Thêm dịch vụ</strong> để tạo mới.
        </div>
      ) : (
        <div className="sct-grid">
          {filteredServices.map((item) => (
            <article key={item.id} className={`sct-card ${item.isActive ? '' : 'inactive'}`}>
              <div className="sct-card-hero">
                {item.imageUrl ? (
                  <img src={item.imageUrl} alt={item.title} />
                ) : (
                  <div className="sct-card-hero-placeholder">
                    {renderServiceIcon(item.iconKey, 30)}
                  </div>
                )}
                <div className="sct-card-badges">
                  <span className="sct-order-badge">#{item.displayOrder}</span>
                  <span className={`sct-status-badge ${item.isActive ? 'active' : 'inactive'}`}>
                    {item.isActive ? 'Đang hiển thị' : 'Đang ẩn'}
                  </span>
                </div>
              </div>

              <div className="sct-card-body">
                <div className="sct-card-title-row">
                  <h3 className="sct-card-title">{item.title}</h3>
                  <span className="sct-card-code">{item.code}</span>
                </div>
                {item.subtitle && <p className="sct-card-subtitle">{item.subtitle}</p>}

                {item.highlights && item.highlights.length > 0 && (
                  <ul className="sct-highlights-preview">
                    {item.highlights.slice(0, 3).map((hl, idx) => (
                      <li key={`${item.id}-hl-${idx}`}>
                        <CheckCircle2 size={14} />
                        <span>{hl}</span>
                      </li>
                    ))}
                    {item.highlights.length > 3 && (
                      <li style={{ color: '#64748b', fontSize: '0.78rem' }}>
                        +{item.highlights.length - 3} điểm nổi bật khác
                      </li>
                    )}
                  </ul>
                )}

                <div className="sct-processing-pill">
                  <Clock size={14} />
                  <span>Thời gian xử lý: {item.processingTime || 'Trong 24 - 48 giờ'}</span>
                </div>
              </div>

              <div className="sct-card-footer">
                <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary, #64748b)' }}>
                  {item.primaryCtaLabel || 'Đặt lịch ngay'} · {item.secondaryCtaLabel || 'Liên hệ tư vấn'}
                </span>
                <div className="sct-card-actions">
                  {canUpdate && (
                    <button
                      type="button"
                      className="sct-btn sct-btn-secondary sct-btn-icon"
                      title={item.isActive ? 'Ẩn dịch vụ' : 'Hiển thị dịch vụ'}
                      onClick={() => void handleToggleActive(item)}
                    >
                      {item.isActive ? <EyeOff size={15} /> : <Eye size={15} />}
                    </button>
                  )}
                  {canUpdate && (
                    <button
                      type="button"
                      className="sct-btn sct-btn-secondary sct-btn-icon"
                      title="Chỉnh sửa dịch vụ"
                      onClick={() => openEditModal(item)}
                    >
                      <Edit size={15} />
                    </button>
                  )}
                  {canDelete && (
                    <button
                      type="button"
                      className="sct-btn sct-btn-danger sct-btn-icon"
                      title="Xóa dịch vụ"
                      onClick={() => void handleDelete(item)}
                    >
                      <Trash2 size={15} />
                    </button>
                  )}
                </div>
              </div>
            </article>
          ))}
        </div>
      )}

      {showModal &&
        createPortal(
          <div className="sct-modal-backdrop" onClick={handleCloseModal}>
            <div className="sct-modal" onClick={(e) => e.stopPropagation()}>
              <div className="sct-modal-header">
                <h3>{editingItem ? `Chỉnh sửa: ${editingItem.title}` : 'Thêm dịch vụ mới'}</h3>
                <button
                  type="button"
                  className="sct-btn sct-btn-secondary sct-btn-icon"
                  onClick={handleCloseModal}
                >
                  <X size={18} />
                </button>
              </div>

              <form onSubmit={handleSubmit} style={{ display: 'contents' }}>
                <div className="sct-modal-body">
                  <div className="sct-form">
                    <div className="sct-form-row">
                      <div className="sct-field">
                        <label htmlFor="sct-title">Tên dịch vụ *</label>
                        <input
                          id="sct-title"
                          type="text"
                          required
                          value={formTitle}
                          onChange={(e) => setFormTitle(e.target.value)}
                          placeholder="VD: Sửa chữa biến tần"
                        />
                      </div>
                      <div className="sct-field">
                        <label htmlFor="sct-code">Mã định danh (slug)</label>
                        <input
                          id="sct-code"
                          type="text"
                          value={formCode}
                          onChange={(e) => setFormCode(e.target.value)}
                          placeholder="Để trống để tự động tạo (VD: repair)"
                        />
                      </div>
                    </div>

                    <div className="sct-field">
                      <label htmlFor="sct-subtitle">Mô tả ngắn</label>
                      <input
                        id="sct-subtitle"
                        type="text"
                        value={formSubtitle}
                        onChange={(e) => setFormSubtitle(e.target.value)}
                        placeholder="VD: Giải pháp nhanh chóng, chuyên nghiệp"
                      />
                    </div>

                    <div className="sct-field">
                      <label htmlFor="sct-desc">Mô tả chi tiết (tùy chọn)</label>
                      <textarea
                        id="sct-desc"
                        value={formDescription}
                        onChange={(e) => setFormDescription(e.target.value)}
                        placeholder="Thông tin chi tiết thêm về quy trình hoặc phạm vi dịch vụ..."
                      />
                    </div>

                    <div className="sct-field">
                      <label>Danh sách điểm nổi bật (checklist)</label>
                      <div className="sct-highlights-editor">
                        {formHighlights.map((hl, idx) => (
                          <div key={`hl-edit-${idx}`} className="sct-highlight-row">
                            <input
                              type="text"
                              value={hl}
                              onChange={(e) => handleHighlightChange(idx, e.target.value)}
                              placeholder={`Điểm nổi bật #${idx + 1}`}
                            />
                            <button
                              type="button"
                              className="sct-btn sct-btn-danger sct-btn-icon"
                              onClick={() => handleRemoveHighlight(idx)}
                              title="Xóa dòng này"
                            >
                              <Trash2 size={14} />
                            </button>
                          </div>
                        ))}
                        <div>
                          <button
                            type="button"
                            className="sct-btn sct-btn-secondary"
                            onClick={handleAddHighlight}
                          >
                            <Plus size={14} />
                            <span>Thêm điểm nổi bật</span>
                          </button>
                        </div>
                      </div>
                    </div>

                    <div className="sct-form-row">
                      <div className="sct-field">
                        <label htmlFor="sct-processing">Thời gian xử lý</label>
                        <input
                          id="sct-processing"
                          type="text"
                          value={formProcessingTime}
                          onChange={(e) => setFormProcessingTime(e.target.value)}
                          placeholder="VD: Trong 24 - 48 giờ"
                        />
                      </div>
                      <div className="sct-field">
                        <label htmlFor="sct-icon">Biểu tượng trên Trang chủ</label>
                        <select
                          id="sct-icon"
                          value={formIconKey}
                          onChange={(e) => setFormIconKey(e.target.value)}
                        >
                          {ICON_OPTIONS.map((opt) => (
                            <option key={opt.key} value={opt.key}>
                              {opt.label}
                            </option>
                          ))}
                        </select>
                      </div>
                    </div>

                    <div className="sct-field">
                      <label>Ảnh minh họa chi tiết dịch vụ</label>
                      <div className="sct-image-upload-row">
                        <input
                          ref={fileInputRef}
                          type="file"
                          accept="image/*"
                          style={{ display: 'none' }}
                          onChange={handleFileChange}
                        />
                        <button
                          type="button"
                          className="sct-btn sct-btn-secondary"
                          onClick={() => fileInputRef.current?.click()}
                        >
                          <UploadCloud size={15} />
                          <span>{selectedFile ? selectedFile.name : 'Tải ảnh lên'}</span>
                        </button>
                        {(selectedFile || formImageUrl) && (
                          <button
                            type="button"
                            className="sct-btn sct-btn-danger"
                            onClick={() => {
                              resetFilePreview();
                              setFormImageUrl('');
                            }}
                          >
                            Xóa ảnh
                          </button>
                        )}
                      </div>
                      <input
                        type="url"
                        value={formImageUrl}
                        onChange={(e) => {
                          resetFilePreview();
                          setFormImageUrl(e.target.value);
                        }}
                        placeholder="Hoặc dán URL ảnh (tùy chọn — để trống sẽ dùng hình minh họa mặc định)"
                      />
                    </div>

                    <div className="sct-form-row">
                      <div className="sct-field">
                        <label htmlFor="sct-primary-cta">Nút hành động chính</label>
                        <input
                          id="sct-primary-cta"
                          type="text"
                          value={formPrimaryCta}
                          onChange={(e) => setFormPrimaryCta(e.target.value)}
                          placeholder="Đặt lịch ngay"
                        />
                      </div>
                      <div className="sct-field">
                        <label htmlFor="sct-secondary-cta">Nút hành động phụ</label>
                        <input
                          id="sct-secondary-cta"
                          type="text"
                          value={formSecondaryCta}
                          onChange={(e) => setFormSecondaryCta(e.target.value)}
                          placeholder="Liên hệ tư vấn"
                        />
                      </div>
                    </div>

                    <div className="sct-form-row">
                      <div className="sct-field">
                        <label htmlFor="sct-order">Thứ tự hiển thị</label>
                        <input
                          id="sct-order"
                          type="number"
                          min={0}
                          value={formDisplayOrder}
                          onChange={(e) => setFormDisplayOrder(Number(e.target.value) || 0)}
                        />
                      </div>
                      <div className="sct-field" style={{ justifyContent: 'flex-end' }}>
                        <label className="sct-checkbox-row" htmlFor="sct-active">
                          <input
                            id="sct-active"
                            type="checkbox"
                            checked={formIsActive}
                            onChange={(e) => setFormIsActive(e.target.checked)}
                          />
                          <span>Hiển thị trên ứng dụng di động</span>
                        </label>
                      </div>
                    </div>
                  </div>

                  {/* Live Mobile Preview */}
                  <div className="sct-preview-panel">
                    <span className="sct-preview-caption">Xem trước trên App Mobile</span>
                    <div className="sct-phone-frame">
                      <div className="sct-phone-appbar">
                        <ChevronLeft size={18} />
                        <span>Chi tiết dịch vụ</span>
                        <Share2 size={16} />
                      </div>

                      <div className="sct-phone-hero">
                        {activePreviewImage ? (
                          <img src={activePreviewImage} alt="Preview" />
                        ) : (
                          <div className="sct-card-hero-placeholder">
                            {renderServiceIcon(formIconKey, 32)}
                          </div>
                        )}
                      </div>

                      <h4 className="sct-phone-title">{formTitle.trim() || 'Tên dịch vụ'}</h4>
                      <p className="sct-phone-subtitle">
                        {formSubtitle.trim() || 'Giải pháp nhanh chóng, chuyên nghiệp'}
                      </p>

                      {previewHighlights.length > 0 && (
                        <ul className="sct-phone-checklist">
                          {previewHighlights.map((hl, idx) => (
                            <li key={`preview-hl-${idx}`}>
                              <span className="sct-phone-check-dot">✓</span>
                              <span>{hl}</span>
                            </li>
                          ))}
                        </ul>
                      )}

                      <div className="sct-phone-time-box">
                        <Clock size={20} />
                        <div>
                          <div className="sct-phone-time-label">Thời gian xử lý</div>
                          <div className="sct-phone-time-value">
                            {formProcessingTime.trim() || 'Trong 24 - 48 giờ'}
                          </div>
                        </div>
                      </div>

                      <div className="sct-phone-cta-primary">
                        {formPrimaryCta.trim() || 'Đặt lịch ngay'}
                      </div>
                      <div className="sct-phone-cta-secondary">
                        {formSecondaryCta.trim() || 'Liên hệ tư vấn'}
                      </div>
                    </div>
                  </div>
                </div>

                <div className="sct-modal-footer">
                  <button
                    type="button"
                    className="sct-btn sct-btn-secondary"
                    onClick={handleCloseModal}
                    disabled={submitting}
                  >
                    Hủy
                  </button>
                  <button type="submit" className="sct-btn sct-btn-primary" disabled={submitting}>
                    <Save size={15} />
                    <span>{submitting ? 'Đang lưu...' : 'Lưu dịch vụ'}</span>
                  </button>
                </div>
              </form>
            </div>
          </div>,
          document.body
        )}
    </div>
  );
};
