import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  ChevronUp,
  Copy,
  Edit2,
  FileCheck2,
  Plus,
  Save,
  Search,
  Settings,
  ShieldCheck,
  Trash2,
  Wrench,
  X,
} from '@/components/icons';
import type {
  RepairServiceCatalogItem,
  RepairWarrantyPackageItem,
} from '../../types/quotation';
import {
  formatCurrencyInput,
  joinKeywordTags,
  normalizeVietnameseText,
  parseCurrencyInput,
  splitKeywordTags,
} from '../../utils/faultMatcher';
import {
  createRepairPricingCatalogItem,
  createRepairWarrantyPackage,
  deleteRepairPricingCatalogItem,
  deleteRepairWarrantyPackage,
  getRepairPricingCatalog,
  getRepairWarrantyPackages,
  getRepairWarrantyPolicy,
  updateRepairPricingCatalogItem,
  updateRepairWarrantyPackage,
  updateRepairWarrantyPolicy,
} from '../../utils/quotationApi';
import { formatVnd } from '../../utils/quotationHelpers';
import './RepairPricingCatalogModal.css';

interface RepairPricingCatalogModalProps {
  isOpen: boolean;
  onClose: () => void;
  onChanged?: () => void;
  showToast?: (msg: string) => void;
}

const CATEGORY_LABELS: Record<string, string> = {
  TECHNICAL_FAULT: 'Lỗi kỹ thuật',
  PART: 'Linh kiện thay thế',
  LABOR: 'Công kỹ thuật / Test tải',
};

const POWER_LABELS: Record<string, string> = {
  ALL: 'Mọi công suất',
  LT_10KW: 'Dưới 10kW',
  '10_50KW': '10kW – 50kW',
  GT_50KW: 'Trên 50kW',
};

const NEXT_TIER_CYCLE: Record<string, string> = {
  ALL: 'LT_10KW',
  LT_10KW: '10_50KW',
  '10_50KW': 'GT_50KW',
  GT_50KW: 'LT_10KW',
};

interface KeywordTagInputProps {
  tags: string[];
  onChange: (nextTags: string[]) => void;
  placeholder: string;
  negative?: boolean;
}

const KeywordTagInput: React.FC<KeywordTagInputProps> = ({
  tags,
  onChange,
  placeholder,
  negative = false,
}) => {
  const [draft, setDraft] = useState('');
  const inputRef = useRef<HTMLInputElement>(null);

  const commitDraft = (raw: string) => {
    const pieces = raw
      .split(',')
      .map((s) => s.trim().replace(/\s+/g, ' '))
      .filter(Boolean);
    if (pieces.length === 0) {
      setDraft('');
      return;
    }
    const existingLower = new Set(tags.map((t) => t.toLowerCase()));
    const added: string[] = [];
    for (const p of pieces) {
      if (!existingLower.has(p.toLowerCase())) {
        existingLower.add(p.toLowerCase());
        added.push(p);
      }
    }
    if (added.length > 0) {
      onChange([...tags, ...added]);
    }
    setDraft('');
  };

  return (
    <div
      className={`pricing-tag-input-box ${negative ? 'negative' : ''}`}
      onClick={() => inputRef.current?.focus()}
    >
      {tags.map((tag, idx) => (
        <span key={`${tag}-${idx}`} className={`pricing-tag-chip ${negative ? 'negative' : ''}`}>
          <span>{tag}</span>
          <button
            type="button"
            onClick={(e) => {
              e.stopPropagation();
              onChange(tags.filter((_, i) => i !== idx));
            }}
            aria-label={`Xóa từ khóa ${tag}`}
          >
            ×
          </button>
        </span>
      ))}
      <input
        ref={inputRef}
        type="text"
        className="pricing-tag-bare-input"
        placeholder={tags.length === 0 ? placeholder : 'Gõ thêm rồi nhấn Enter...'}
        value={draft}
        onChange={(e) => {
          const val = e.target.value;
          if (val.includes(',')) {
            commitDraft(val);
          } else {
            setDraft(val);
          }
        }}
        onKeyDown={(e) => {
          if (e.key === 'Enter') {
            e.preventDefault();
            commitDraft(draft);
          } else if (e.key === 'Backspace' && !draft && tags.length > 0) {
            onChange(tags.slice(0, -1));
          }
        }}
        onBlur={() => {
          if (draft.trim()) commitDraft(draft);
        }}
      />
    </div>
  );
};

export const RepairPricingCatalogModal: React.FC<RepairPricingCatalogModalProps> = ({
  isOpen,
  onClose,
  onChanged,
  showToast,
}) => {
  const [activeTab, setActiveTab] = useState<'CATALOG' | 'WARRANTY'>('CATALOG');
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [togglingId, setTogglingId] = useState<string | null>(null);

  const [catalogList, setCatalogList] = useState<RepairServiceCatalogItem[]>([]);
  const [warrantyList, setWarrantyList] = useState<RepairWarrantyPackageItem[]>([]);

  // General Workshop Warranty Policy
  const [warrantyPolicy, setWarrantyPolicy] = useState<string>('');
  const [policyDraft, setPolicyDraft] = useState<string>('');
  const [editingPolicy, setEditingPolicy] = useState<boolean>(false);
  const [savingPolicy, setSavingPolicy] = useState<boolean>(false);

  // Search & filters for Catalog
  const [searchKeyword, setSearchKeyword] = useState('');
  const [categoryFilter, setCategoryFilter] = useState<string>('ALL');
  const [powerFilter, setPowerFilter] = useState<string>('ALL_TIERS');

  // Collapsible form visibility
  const [isCatalogFormOpen, setIsCatalogFormOpen] = useState(false);
  const [isWarrantyFormOpen, setIsWarrantyFormOpen] = useState(false);

  // Catalog form state
  const [editingCatalogId, setEditingCatalogId] = useState<string | null>(null);
  const [isDuplicating, setIsDuplicating] = useState(false);
  const [catName, setCatName] = useState('');
  const [catCategory, setCatCategory] = useState('TECHNICAL_FAULT');
  const [catPowerTier, setCatPowerTier] = useState('ALL');
  const [catSeverity, setCatSeverity] = useState('MEDIUM');
  const [catPrice, setCatPrice] = useState<number>(500000);
  const [catUnit, setCatUnit] = useState('Mạch');
  const [catKeywordTags, setCatKeywordTags] = useState<string[]>([]);
  const [catExcludedTags, setCatExcludedTags] = useState<string[]>([]);
  const [catActive, setCatActive] = useState(true);

  // Warranty package form state
  const [editingWarrantyId, setEditingWarrantyId] = useState<string | null>(null);
  const [warLabel, setWarLabel] = useState('');
  const [warDesc, setWarDesc] = useState('');
  const [warPolicyContent, setWarPolicyContent] = useState('');
  const [warMonths, setWarMonths] = useState<number>(6);
  const [warFee, setWarFee] = useState<number>(0);
  const [warDefault, setWarDefault] = useState(false);
  const [warActive, setWarActive] = useState(true);

  const loadAll = useCallback(async (silent = false) => {
    if (!silent) setLoading(true);
    const [catRes, warRes, polRes] = await Promise.all([
      getRepairPricingCatalog(true),
      getRepairWarrantyPackages(true),
      getRepairWarrantyPolicy(),
    ]);
    if (catRes.success && catRes.data) setCatalogList(catRes.data);
    if (warRes.success && warRes.data) setWarrantyList(warRes.data);
    if (polRes.success && polRes.data !== undefined) {
      setWarrantyPolicy(polRes.data);
      setPolicyDraft(polRes.data);
    }
    if (!silent) setLoading(false);
  }, []);

  useEffect(() => {
    if (!isOpen) return;
    resetCatalogForm(false);
    resetWarrantyForm(false);
    setEditingPolicy(false);
    setSearchKeyword('');
    setCategoryFilter('ALL');
    setPowerFilter('ALL_TIERS');
    void loadAll();
  }, [isOpen, loadAll]);

  const resetCatalogForm = (keepOpen = false) => {
    setEditingCatalogId(null);
    setIsDuplicating(false);
    setCatName('');
    setCatCategory('TECHNICAL_FAULT');
    setCatPowerTier('ALL');
    setCatSeverity('MEDIUM');
    setCatPrice(500000);
    setCatUnit('Mạch');
    setCatKeywordTags([]);
    setCatExcludedTags([]);
    setCatActive(true);
    setIsCatalogFormOpen(keepOpen);
  };

  const resetWarrantyForm = (keepOpen = false) => {
    setEditingWarrantyId(null);
    setWarLabel('');
    setWarDesc('');
    setWarPolicyContent('');
    setWarMonths(6);
    setWarFee(0);
    setWarDefault(false);
    setWarActive(true);
    setIsWarrantyFormOpen(keepOpen);
  };

  const filteredCatalog = useMemo(() => {
    const normQuery = normalizeVietnameseText(searchKeyword);
    return catalogList.filter((item) => {
      if (categoryFilter !== 'ALL' && item.category !== categoryFilter) return false;
      if (powerFilter !== 'ALL_TIERS' && (item.powerTier || 'ALL') !== powerFilter) return false;
      if (!normQuery) return true;
      const haystack = normalizeVietnameseText(
        [item.name, item.code, item.keywords || '', item.excludedKeywords || ''].join(' ')
      );
      return haystack.includes(normQuery);
    });
  }, [catalogList, categoryFilter, powerFilter, searchKeyword]);

  const openEditCatalog = (item: RepairServiceCatalogItem) => {
    setEditingCatalogId(item.id);
    setIsDuplicating(false);
    setCatName(item.name);
    setCatCategory(item.category || 'TECHNICAL_FAULT');
    setCatPowerTier(item.powerTier || 'ALL');
    setCatSeverity(item.severity || 'MEDIUM');
    setCatPrice(Number(item.defaultPrice) || 0);
    setCatUnit(item.unit || 'Mạch');
    setCatKeywordTags(splitKeywordTags(item.keywords));
    setCatExcludedTags(splitKeywordTags(item.excludedKeywords));
    setCatActive(item.isActive);
    setIsCatalogFormOpen(true);
  };

  const openDuplicateCatalog = (item: RepairServiceCatalogItem) => {
    setEditingCatalogId(null);
    setIsDuplicating(true);
    setCatName(item.name);
    setCatCategory(item.category || 'TECHNICAL_FAULT');
    setCatPowerTier(NEXT_TIER_CYCLE[item.powerTier || 'ALL'] || 'LT_10KW');
    setCatSeverity(item.severity || 'MEDIUM');
    setCatPrice(Number(item.defaultPrice) || 0);
    setCatUnit(item.unit || 'Mạch');
    setCatKeywordTags(splitKeywordTags(item.keywords));
    setCatExcludedTags(splitKeywordTags(item.excludedKeywords));
    setCatActive(true);
    setIsCatalogFormOpen(true);
  };

  const handleToggleCatalogActive = async (item: RepairServiceCatalogItem) => {
    if (togglingId) return;
    const nextActive = !item.isActive;
    setTogglingId(item.id);
    setCatalogList((prev) =>
      prev.map((c) => (c.id === item.id ? { ...c, isActive: nextActive } : c))
    );

    const res = await updateRepairPricingCatalogItem(item.id, {
      code: item.code,
      name: item.name,
      category: item.category,
      powerTier: item.powerTier,
      severity: item.severity,
      defaultPrice: item.defaultPrice,
      unit: item.unit,
      keywords: item.keywords || undefined,
      excludedKeywords: item.excludedKeywords || undefined,
      description: item.description || undefined,
      isActive: nextActive,
      sortOrder: item.sortOrder,
    });
    setTogglingId(null);

    if (res.success && res.data) {
      setCatalogList((prev) => prev.map((c) => (c.id === item.id ? res.data! : c)));
      showToast?.(nextActive ? `Đã bật áp dụng "${item.name}"` : `Đã tạm ẩn "${item.name}"`);
      onChanged?.();
    } else {
      setCatalogList((prev) =>
        prev.map((c) => (c.id === item.id ? { ...c, isActive: item.isActive } : c))
      );
      showToast?.(res.message || 'Không thể đổi trạng thái hạng mục');
    }
  };

  const handleToggleWarrantyActive = async (pkg: RepairWarrantyPackageItem) => {
    if (togglingId) return;
    const nextActive = !pkg.isActive;
    setTogglingId(pkg.id);
    setWarrantyList((prev) =>
      prev.map((w) => (w.id === pkg.id ? { ...w, isActive: nextActive } : w))
    );

    const res = await updateRepairWarrantyPackage(pkg.id, {
      code: pkg.code,
      label: pkg.label,
      description: pkg.description || undefined,
      policyContent: pkg.policyContent || undefined,
      months: pkg.months,
      defaultFee: pkg.defaultFee,
      isDefault: pkg.isDefault,
      isActive: nextActive,
      sortOrder: pkg.sortOrder,
    });
    setTogglingId(null);

    if (res.success && res.data) {
      setWarrantyList((prev) => prev.map((w) => (w.id === pkg.id ? res.data! : w)));
      showToast?.(nextActive ? `Đã bật "${pkg.label}"` : `Đã tạm ẩn "${pkg.label}"`);
      onChanged?.();
    } else {
      setWarrantyList((prev) =>
        prev.map((w) => (w.id === pkg.id ? { ...w, isActive: pkg.isActive } : w))
      );
      showToast?.(res.message || 'Không thể đổi trạng thái gói bảo hành');
    }
  };

  const handleSaveCatalog = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!catName.trim()) {
      showToast?.('Vui lòng nhập tên lỗi kỹ thuật hoặc hạng mục');
      return;
    }
    setSaving(true);
    const payload = {
      name: catName.trim(),
      category: catCategory,
      powerTier: catPowerTier,
      severity: catSeverity,
      defaultPrice: Math.max(0, Number(catPrice) || 0),
      unit: catUnit.trim() || 'Mạch',
      keywords: joinKeywordTags(catKeywordTags),
      excludedKeywords: joinKeywordTags(catExcludedTags),
      isActive: catActive,
    };
    const res = editingCatalogId
      ? await updateRepairPricingCatalogItem(editingCatalogId, payload)
      : await createRepairPricingCatalogItem(payload);
    setSaving(false);

    if (res.success) {
      showToast?.(
        editingCatalogId
          ? 'Đã cập nhật đơn giá sửa chữa'
          : isDuplicating
            ? 'Đã nhân bản hạng mục giá cho dải công suất mới'
            : 'Đã thêm vào bảng giá sửa chữa'
      );
      resetCatalogForm(false);
      await loadAll(true);
      onChanged?.();
    } else {
      showToast?.(res.message || 'Không thể lưu hạng mục giá');
    }
  };

  const handleDeleteCatalog = async (item: RepairServiceCatalogItem) => {
    if (!window.confirm(`Xóa "${item.name}" (${POWER_LABELS[item.powerTier] || item.powerTier}) khỏi bảng giá chuẩn?`)) {
      return;
    }
    const res = await deleteRepairPricingCatalogItem(item.id);
    if (res.success) {
      showToast?.('Đã xóa khỏi bảng giá');
      if (editingCatalogId === item.id) resetCatalogForm(false);
      await loadAll(true);
      onChanged?.();
    } else {
      showToast?.(res.message || 'Không thể xóa hạng mục');
    }
  };

  const handleSaveWarranty = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!warLabel.trim()) {
      showToast?.('Vui lòng nhập tên gói bảo hành');
      return;
    }
    setSaving(true);
    const payload = {
      label: warLabel.trim(),
      description: warDesc.trim() || undefined,
      policyContent: warPolicyContent.trim() || undefined,
      months: Math.max(0, Number(warMonths) || 0),
      defaultFee: Math.max(0, Number(warFee) || 0),
      isDefault: warDefault,
      isActive: warActive,
    };
    const res = editingWarrantyId
      ? await updateRepairWarrantyPackage(editingWarrantyId, payload)
      : await createRepairWarrantyPackage(payload);
    setSaving(false);

    if (res.success) {
      showToast?.(editingWarrantyId ? 'Đã cập nhật thông tin & chính sách gói bảo hành' : 'Đã thêm gói bảo hành mới');
      resetWarrantyForm(false);
      await loadAll(true);
      onChanged?.();
    } else {
      showToast?.(res.message || 'Không thể lưu gói bảo hành');
    }
  };

  const handleDeleteWarranty = async (pkg: RepairWarrantyPackageItem) => {
    if (!window.confirm(`Xóa gói bảo hành "${pkg.label}"?`)) return;
    const res = await deleteRepairWarrantyPackage(pkg.id);
    if (res.success) {
      showToast?.('Đã xóa gói bảo hành');
      if (editingWarrantyId === pkg.id) resetWarrantyForm(false);
      await loadAll(true);
      onChanged?.();
    } else {
      showToast?.(res.message || 'Không thể xóa gói bảo hành');
    }
  };

  const handleSaveGeneralPolicy = async () => {
    setSavingPolicy(true);
    const res = await updateRepairWarrantyPolicy(policyDraft.trim());
    setSavingPolicy(false);
    if (res.success && res.data !== undefined) {
      setWarrantyPolicy(res.data);
      setPolicyDraft(res.data);
      setEditingPolicy(false);
      showToast?.('Đã lưu chính sách & điều khoản bảo hành của xưởng');
      onChanged?.();
    } else {
      showToast?.(res.message || 'Không thể lưu chính sách bảo hành');
    }
  };

  if (!isOpen) return null;

  return (
    <div className="orders-modal-overlay" style={{ zIndex: 1250 }}>
      <div className="orders-modal-card pricing-catalog-modal-card">
        <div className="pricing-modal-header">
          <div className="pricing-modal-title-group">
            <div className="pricing-modal-title-icon">
              <Settings size={18} />
            </div>
            <div className="pricing-modal-title-text">
              <h3>Thiết lập Bảng giá Lỗi kỹ thuật &amp; Chính sách Bảo hành</h3>
              <p>Quản lý đơn giá chuẩn theo công suất, từ khóa tự nhận diện và điều khoản bảo hành áp dụng trên báo giá</p>
            </div>
          </div>
          <button type="button" className="close-modal-btn" onClick={onClose} aria-label="Đóng">
            <X size={18} />
          </button>
        </div>

        <div className="pricing-catalog-tabs-bar">
          <div className="pricing-catalog-tabs-left">
            <button
              type="button"
              className={`quotation-device-tab ${activeTab === 'CATALOG' ? 'active' : ''}`}
              onClick={() => setActiveTab('CATALOG')}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
            >
              <Wrench size={14} />
              Đơn giá lỗi kỹ thuật &amp; dịch vụ ({catalogList.length})
            </button>
            <button
              type="button"
              className={`quotation-device-tab ${activeTab === 'WARRANTY' ? 'active' : ''}`}
              onClick={() => setActiveTab('WARRANTY')}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
            >
              <ShieldCheck size={14} />
              Gói &amp; Chính sách bảo hành ({warrantyList.length})
            </button>
          </div>
        </div>

        <div className="pricing-catalog-body">
          {activeTab === 'CATALOG' ? (
            <>
              <div className="pricing-catalog-toolbar">
                <div className="pricing-catalog-filters">
                  <div className="pricing-search-box">
                    <Search size={15} />
                    <input
                      type="text"
                      placeholder="Tìm nhanh tên lỗi, mã, từ khóa (hỗ trợ không dấu)..."
                      value={searchKeyword}
                      onChange={(e) => setSearchKeyword(e.target.value)}
                    />
                    {searchKeyword && (
                      <button
                        type="button"
                        className="pricing-search-clear"
                        onClick={() => setSearchKeyword('')}
                        aria-label="Xóa tìm kiếm"
                      >
                        <X size={14} />
                      </button>
                    )}
                  </div>

                  <select
                    className="pricing-filter-select"
                    value={categoryFilter}
                    onChange={(e) => setCategoryFilter(e.target.value)}
                    aria-label="Lọc theo phân nhóm"
                  >
                    <option value="ALL">Tất cả phân nhóm</option>
                    <option value="TECHNICAL_FAULT">Lỗi kỹ thuật</option>
                    <option value="PART">Linh kiện thay thế</option>
                    <option value="LABOR">Công kỹ thuật / Test tải</option>
                  </select>

                  <select
                    className="pricing-filter-select"
                    value={powerFilter}
                    onChange={(e) => setPowerFilter(e.target.value)}
                    aria-label="Lọc theo mức công suất"
                  >
                    <option value="ALL_TIERS">Tất cả mức công suất</option>
                    <option value="ALL">Mọi công suất</option>
                    <option value="LT_10KW">Dưới 10kW</option>
                    <option value="10_50KW">10kW – 50kW</option>
                    <option value="GT_50KW">Trên 50kW</option>
                  </select>
                </div>

                <button
                  type="button"
                  className="quotation-create-btn"
                  onClick={() => {
                    if (isCatalogFormOpen && !editingCatalogId && !isDuplicating) {
                      setIsCatalogFormOpen(false);
                    } else {
                      resetCatalogForm(true);
                    }
                  }}
                >
                  {isCatalogFormOpen && !editingCatalogId && !isDuplicating ? (
                    <>
                      <ChevronUp size={15} />
                      Thu gọn form
                    </>
                  ) : (
                    <>
                      <Plus size={15} />
                      Thêm hạng mục mới
                    </>
                  )}
                </button>
              </div>

              {isCatalogFormOpen && (
                <form onSubmit={handleSaveCatalog} className="pricing-form-panel">
                  <div className="pricing-form-panel-head">
                    <div className="pricing-form-title">
                      {editingCatalogId
                        ? 'Chỉnh sửa đơn giá hạng mục'
                        : isDuplicating
                          ? 'Nhân bản hạng mục sang mức công suất khác (Tạo mới)'
                          : 'Thêm lỗi kỹ thuật / hạng mục mới vào bảng giá chuẩn'}
                    </div>
                    <button
                      type="button"
                      className="quotation-btn-sm"
                      onClick={() => resetCatalogForm(false)}
                    >
                      Đóng form
                    </button>
                  </div>

                  <div className="pricing-form-grid-3">
                    <div className="form-group">
                      <label>Tên lỗi kỹ thuật / hạng mục *</label>
                      <input
                        type="text"
                        required
                        placeholder="VD: Hỏng công suất IGBT / Cháy relay AC"
                        value={catName}
                        onChange={(e) => setCatName(e.target.value)}
                      />
                    </div>
                    <div className="form-group">
                      <label>Phân nhóm</label>
                      <select value={catCategory} onChange={(e) => setCatCategory(e.target.value)}>
                        <option value="TECHNICAL_FAULT">Lỗi kỹ thuật</option>
                        <option value="PART">Linh kiện thay thế</option>
                        <option value="LABOR">Công kỹ thuật / Test tải</option>
                      </select>
                    </div>
                    <div className="form-group">
                      <label>Mức công suất máy</label>
                      <select value={catPowerTier} onChange={(e) => setCatPowerTier(e.target.value)}>
                        <option value="ALL">Mọi công suất (Mặc định)</option>
                        <option value="LT_10KW">Dưới 10kW</option>
                        <option value="10_50KW">10kW – 50kW</option>
                        <option value="GT_50KW">Trên 50kW (Công nghiệp)</option>
                      </select>
                    </div>
                  </div>

                  <div className="pricing-form-grid-price">
                    <div className="form-group">
                      <label>Đơn giá chuẩn (VNĐ) *</label>
                      <div className="pricing-currency-input-wrap">
                        <input
                          type="text"
                          inputMode="numeric"
                          required
                          placeholder="VD: 2.500.000"
                          value={formatCurrencyInput(catPrice)}
                          onChange={(e) => setCatPrice(parseCurrencyInput(e.target.value))}
                        />
                        <span className="pricing-currency-suffix">đ</span>
                      </div>
                    </div>
                    <div className="form-group">
                      <label>Đơn vị tính</label>
                      <input
                        type="text"
                        placeholder="Bộ / Mạch / Lần"
                        value={catUnit}
                        onChange={(e) => setCatUnit(e.target.value)}
                      />
                    </div>
                    <div className="form-group">
                      <label>Mức độ nghiêm trọng</label>
                      <select value={catSeverity} onChange={(e) => setCatSeverity(e.target.value)}>
                        <option value="LOW">Nhẹ (LOW)</option>
                        <option value="MEDIUM">Trung bình (MEDIUM)</option>
                        <option value="HIGH">Nặng (HIGH)</option>
                        <option value="CRITICAL">Nghiêm trọng (CRITICAL)</option>
                      </select>
                    </div>
                  </div>

                  <div className="pricing-col-full form-group">
                    <label>
                      Từ khóa tự động khớp từ mô tả kỹ thuật (Gõ từ khóa rồi nhấn Enter hoặc dấu phẩy)
                    </label>
                    <KeywordTagInput
                      tags={catKeywordTags}
                      onChange={setCatKeywordTags}
                      placeholder="VD: chết công suất, hỏng igbt, phù tụ... (Nhấn Enter để tạo tag)"
                    />
                  </div>

                  <div className="pricing-col-full form-group">
                    <label>
                      Từ khóa loại trừ — Negative keywords (Tránh khớp nhầm khi kỹ thuật ghi bình thường)
                    </label>
                    <KeywordTagInput
                      tags={catExcludedTags}
                      onChange={setCatExcludedTags}
                      negative
                      placeholder="VD: công suất sống, kích mềm đều, igbt sống... (Nhấn Enter để tạo tag loại trừ)"
                    />
                  </div>

                  <div
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      marginTop: 12,
                      flexWrap: 'wrap',
                      gap: 8,
                    }}
                  >
                    <label style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontSize: '0.8rem' }}>
                      <input
                        type="checkbox"
                        checked={catActive}
                        onChange={(e) => setCatActive(e.target.checked)}
                      />
                      Kích hoạt áp dụng ngay khi lập báo giá
                    </label>
                    <div style={{ display: 'flex', gap: 8 }}>
                      <button
                        type="button"
                        className="quotation-btn-sm"
                        onClick={() => resetCatalogForm(false)}
                      >
                        Hủy
                      </button>
                      <button
                        type="submit"
                        className="quotation-btn-sm primary"
                        disabled={saving}
                        style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                      >
                        {editingCatalogId ? <Save size={13} /> : <Plus size={13} />}
                        {editingCatalogId
                          ? 'Lưu cập nhật giá'
                          : isDuplicating
                            ? 'Lưu bản nhân bản'
                            : 'Thêm vào bảng giá'}
                      </button>
                    </div>
                  </div>
                </form>
              )}

              <div className="pricing-table-scroll-wrap">
                {loading ? (
                  <div className="quotation-picker-empty">Đang tải bảng giá sửa chữa...</div>
                ) : filteredCatalog.length === 0 ? (
                  <div className="quotation-picker-empty">
                    Không tìm thấy hạng mục nào khớp bộ lọc hiện tại.
                  </div>
                ) : (
                  <table className="pricing-catalog-table">
                    <colgroup>
                      <col style={{ width: '44%' }} />
                      <col style={{ width: '16%' }} />
                      <col style={{ width: '14%' }} />
                      <col style={{ width: '8%' }} />
                      <col style={{ width: '8%' }} />
                      <col style={{ width: '10%' }} />
                    </colgroup>
                    <thead>
                      <tr>
                        <th>Lỗi kỹ thuật &amp; Từ khóa nhận diện</th>
                        <th>Nhóm &amp; Công suất</th>
                        <th className="num">Đơn giá chuẩn</th>
                        <th className="center">Đơn vị</th>
                        <th className="center">Trạng thái</th>
                        <th className="num">Thao tác</th>
                      </tr>
                    </thead>
                    <tbody>
                      {filteredCatalog.map((item) => {
                        const kwTags = splitKeywordTags(item.keywords);
                        const exTags = splitKeywordTags(item.excludedKeywords);
                        return (
                          <tr key={item.id} className={item.isActive ? '' : 'row-inactive'}>
                            <td>
                              <div style={{ fontWeight: 700, color: '#0f172a' }}>{item.name}</div>
                              {(kwTags.length > 0 || exTags.length > 0) && (
                                <div className="pricing-row-chips">
                                  {kwTags.map((kw, i) => (
                                    <span key={`kw-${i}`} className="pricing-kw-pill">
                                      {kw}
                                    </span>
                                  ))}
                                  {exTags.map((ex, i) => (
                                    <span
                                      key={`ex-${i}`}
                                      className="pricing-kw-pill excluded"
                                      title="Từ khóa loại trừ (không khớp lỗi nếu có cụm này)"
                                    >
                                      Loại trừ: {ex}
                                    </span>
                                  ))}
                                </div>
                              )}
                            </td>
                            <td className="pricing-nowrap-cell">
                              <div style={{ fontSize: '0.78rem', fontWeight: 600 }}>
                                {CATEGORY_LABELS[item.category] || item.category}
                              </div>
                              <span
                                className={`pricing-tier-badge ${!item.powerTier || item.powerTier === 'ALL' ? 'all' : ''
                                  }`}
                              >
                                {POWER_LABELS[item.powerTier] || item.powerTier}
                              </span>
                            </td>
                            <td className="num">
                              <strong style={{ color: '#25437a', fontSize: '0.88rem' }}>
                                {formatVnd(item.defaultPrice)}
                              </strong>
                            </td>
                            <td className="center pricing-nowrap-cell">{item.unit}</td>
                            <td className="center pricing-nowrap-cell">
                              <button
                                type="button"
                                role="switch"
                                aria-checked={item.isActive}
                                aria-label={`Bật/tắt ${item.name}`}
                                className="pricing-toggle-switch"
                                disabled={togglingId === item.id}
                                onClick={() => void handleToggleCatalogActive(item)}
                                title={item.isActive ? 'Đang bật — Nhấn để tạm ẩn' : 'Đang ẩn — Nhấn để bật'}
                              >
                                <span className={`pricing-toggle-track ${item.isActive ? 'on' : ''}`}>
                                  <span className="pricing-toggle-thumb" />
                                </span>
                              </button>
                            </td>
                            <td className="num">
                              <div className="pricing-action-group">
                                <button
                                  type="button"
                                  className="quotation-btn-sm"
                                  onClick={() => openDuplicateCatalog(item)}
                                  title="Nhân bản nhanh cho mức công suất khác (VD: Dưới 10kW, 10–50kW, Trên 50kW)"
                                >
                                  <Copy size={13} />
                                </button>
                                <button
                                  type="button"
                                  className="quotation-btn-sm"
                                  onClick={() => openEditCatalog(item)}
                                  title="Chỉnh sửa đơn giá & từ khóa"
                                >
                                  <Edit2 size={13} />
                                </button>
                                <button
                                  type="button"
                                  className="quotation-btn-sm danger"
                                  onClick={() => void handleDeleteCatalog(item)}
                                  title="Xóa hạng mục"
                                >
                                  <Trash2 size={13} />
                                </button>
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                )}
              </div>
            </>
          ) : (
            <div className="pricing-warranty-stack">
              {/* PHẦN 1: DANH SÁCH GÓI BẢO HÀNH & PHỤ PHÍ */}
              <div className="pricing-section-head">
                <div>
                  <h4>Danh sách Gói bảo hành &amp; Phụ phí áp dụng trên báo giá</h4>
                  <p>
                    Bấm biểu tượng chỉnh sửa trên từng gói để thay đổi tên gói, thời hạn, phụ phí và quyền lợi chi tiết.
                  </p>
                </div>
                <button
                  type="button"
                  className="quotation-create-btn"
                  onClick={() => {
                    if (isWarrantyFormOpen && !editingWarrantyId) {
                      setIsWarrantyFormOpen(false);
                    } else {
                      resetWarrantyForm(true);
                    }
                  }}
                >
                  {isWarrantyFormOpen && !editingWarrantyId ? (
                    <>
                      <ChevronUp size={15} />
                      Thu gọn form
                    </>
                  ) : (
                    <>
                      <Plus size={15} />
                      Thêm gói bảo hành
                    </>
                  )}
                </button>
              </div>

              {isWarrantyFormOpen && (
                <form onSubmit={handleSaveWarranty} className="pricing-form-panel">
                  <div className="pricing-form-panel-head">
                    <div className="pricing-form-title">
                      {editingWarrantyId ? 'Chỉnh sửa thông tin & chính sách gói bảo hành' : 'Thêm gói thời hạn bảo hành mới'}
                    </div>
                    <button
                      type="button"
                      className="quotation-btn-sm"
                      onClick={() => resetWarrantyForm(false)}
                    >
                      Đóng form
                    </button>
                  </div>

                  <div className="pricing-form-grid-warranty">
                    <div className="form-group">
                      <label>Tên gói bảo hành *</label>
                      <input
                        type="text"
                        required
                        placeholder="VD: Bảo hành 1 năm"
                        value={warLabel}
                        onChange={(e) => setWarLabel(e.target.value)}
                      />
                    </div>
                    <div className="form-group">
                      <label>Thời hạn (tháng) *</label>
                      <input
                        type="number"
                        min={0}
                        required
                        value={warMonths}
                        onChange={(e) => setWarMonths(Number(e.target.value))}
                      />
                    </div>
                    <div className="form-group">
                      <label>Phụ phí mặc định (VNĐ) *</label>
                      <div className="pricing-currency-input-wrap">
                        <input
                          type="text"
                          inputMode="numeric"
                          required
                          placeholder="0"
                          value={formatCurrencyInput(warFee)}
                          onChange={(e) => setWarFee(parseCurrencyInput(e.target.value))}
                        />
                        <span className="pricing-currency-suffix">đ</span>
                      </div>
                    </div>
                  </div>

                  <div className="pricing-col-full form-group">
                    <label>Mô tả ngắn (hiển thị trên thẻ lựa chọn của khách hàng)</label>
                    <input
                      type="text"
                      placeholder="VD: Bảo vệ toàn diện linh kiện thay thế & mạch công suất"
                      value={warDesc}
                      onChange={(e) => setWarDesc(e.target.value)}
                    />
                  </div>

                  <div className="pricing-col-full form-group">
                    <label>Chi tiết quyền lợi &amp; điều khoản riêng của gói bảo hành này</label>
                    <textarea
                      rows={3}
                      placeholder="VD:&#10;• Bảo hành miễn phí đối với linh kiện và hạng mục đã thay thế.&#10;• Ưu tiên xử lý trong vòng 24 giờ làm việc."
                      value={warPolicyContent}
                      onChange={(e) => setWarPolicyContent(e.target.value)}
                    />
                  </div>

                  <div
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      marginTop: 12,
                      flexWrap: 'wrap',
                      gap: 10,
                    }}
                  >
                    <div style={{ display: 'flex', gap: 16, fontSize: '0.8rem', flexWrap: 'wrap' }}>
                      <label style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                        <input
                          type="checkbox"
                          checked={warDefault}
                          onChange={(e) => setWarDefault(e.target.checked)}
                        />
                        Đặt làm gói tiêu chuẩn mặc định
                      </label>
                      <label style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                        <input
                          type="checkbox"
                          checked={warActive}
                          onChange={(e) => setWarActive(e.target.checked)}
                        />
                        Đang kích hoạt
                      </label>
                    </div>
                    <div style={{ display: 'flex', gap: 8 }}>
                      <button
                        type="button"
                        className="quotation-btn-sm"
                        onClick={() => resetWarrantyForm(false)}
                      >
                        Hủy
                      </button>
                      <button
                        type="submit"
                        className="quotation-btn-sm primary"
                        disabled={saving}
                        style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                      >
                        {editingWarrantyId ? <Save size={13} /> : <Plus size={13} />}
                        {editingWarrantyId ? 'Lưu cập nhật gói' : 'Thêm gói bảo hành'}
                      </button>
                    </div>
                  </div>
                </form>
              )}

              <div className="pricing-table-natural-wrap">
                {loading ? (
                  <div className="quotation-picker-empty">Đang tải danh sách gói bảo hành...</div>
                ) : warrantyList.length === 0 ? (
                  <div className="quotation-picker-empty">Chưa có gói bảo hành nào được thiết lập.</div>
                ) : (
                  <table className="pricing-catalog-table">
                    <colgroup>
                      <col style={{ width: '50%' }} />
                      <col style={{ width: '12%' }} />
                      <col style={{ width: '16%' }} />
                      <col style={{ width: '10%' }} />
                      <col style={{ width: '12%' }} />
                    </colgroup>
                    <thead>
                      <tr>
                        <th>Tên gói bảo hành, Mô tả &amp; Quyền lợi</th>
                        <th className="center">Thời hạn</th>
                        <th className="num">Phụ phí mặc định</th>
                        <th className="center">Trạng thái</th>
                        <th className="num">Thao tác</th>
                      </tr>
                    </thead>
                    <tbody>
                      {warrantyList.map((pkg) => (
                        <tr key={pkg.id} className={pkg.isActive ? '' : 'row-inactive'}>
                          <td>
                            <div style={{ fontWeight: 700, color: '#0f172a' }}>
                              {pkg.label}
                              {pkg.isDefault && (
                                <span className="pricing-default-badge">Mặc định</span>
                              )}
                            </div>
                            {pkg.description && (
                              <div style={{ fontSize: '0.76rem', color: '#64748b', marginTop: 2 }}>
                                {pkg.description}
                              </div>
                            )}
                            {pkg.policyContent && (
                              <div className="pricing-package-policy-preview">
                                {pkg.policyContent}
                              </div>
                            )}
                          </td>
                          <td className="center pricing-nowrap-cell">
                            <strong>{pkg.months} tháng</strong>
                          </td>
                          <td className="num">
                            <strong style={{ color: '#25437a' }}>
                              {pkg.defaultFee > 0 ? `+${formatVnd(pkg.defaultFee)}` : '0 đ (Đã bao gồm)'}
                            </strong>
                          </td>
                          <td className="center pricing-nowrap-cell">
                            <button
                              type="button"
                              role="switch"
                              aria-checked={pkg.isActive}
                              aria-label={`Bật/tắt ${pkg.label}`}
                              className="pricing-toggle-switch"
                              disabled={togglingId === pkg.id}
                              onClick={() => void handleToggleWarrantyActive(pkg)}
                              title={pkg.isActive ? 'Đang bật — Nhấn để tạm ẩn' : 'Đang ẩn — Nhấn để bật'}
                            >
                              <span className={`pricing-toggle-track ${pkg.isActive ? 'on' : ''}`}>
                                <span className="pricing-toggle-thumb" />
                              </span>
                            </button>
                          </td>
                          <td className="num">
                            <div className="pricing-action-group">
                              <button
                                type="button"
                                className="quotation-btn-sm"
                                onClick={() => {
                                  setEditingWarrantyId(pkg.id);
                                  setWarLabel(pkg.label);
                                  setWarDesc(pkg.description || '');
                                  setWarPolicyContent(pkg.policyContent || '');
                                  setWarMonths(pkg.months);
                                  setWarFee(pkg.defaultFee);
                                  setWarDefault(pkg.isDefault);
                                  setWarActive(pkg.isActive);
                                  setIsWarrantyFormOpen(true);
                                }}
                                title="Chỉnh sửa thông tin & chính sách gói bảo hành"
                              >
                                <Edit2 size={13} />
                              </button>
                              <button
                                type="button"
                                className="quotation-btn-sm danger"
                                onClick={() => void handleDeleteWarranty(pkg)}
                                title="Xóa gói bảo hành"
                              >
                                <Trash2 size={13} />
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}
              </div>

              {/* PHẦN 2: CHÍNH SÁCH & ĐIỀU KHOẢN BẢO HÀNH CHUNG CỦA XƯỞNG */}
              <div className="pricing-policy-card">
                <div className="pricing-policy-card-header">
                  <div className="pricing-policy-card-title">
                    <div className="pricing-policy-icon">
                      <FileCheck2 size={16} />
                    </div>
                    <div>
                      <h4>Chính sách &amp; Điều khoản Bảo hành chung của Xưởng</h4>
                      <p>
                        Áp dụng chung cho toàn bộ phiếu báo giá và hiển thị minh bạch để khách hàng nắm rõ trước khi duyệt sửa.
                      </p>
                    </div>
                  </div>
                  {!editingPolicy ? (
                    <button
                      type="button"
                      className="quotation-btn-sm primary"
                      onClick={() => {
                        setPolicyDraft(warrantyPolicy);
                        setEditingPolicy(true);
                      }}
                      style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                    >
                      <Edit2 size={13} />
                      Chỉnh sửa chính sách
                    </button>
                  ) : (
                    <div style={{ display: 'inline-flex', gap: 8 }}>
                      <button
                        type="button"
                        className="quotation-btn-sm"
                        disabled={savingPolicy}
                        onClick={() => {
                          setPolicyDraft(warrantyPolicy);
                          setEditingPolicy(false);
                        }}
                      >
                        Hủy
                      </button>
                      <button
                        type="button"
                        className="quotation-btn-sm primary"
                        disabled={savingPolicy}
                        onClick={() => void handleSaveGeneralPolicy()}
                        style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                      >
                        <Save size={13} />
                        {savingPolicy ? 'Đang lưu...' : 'Lưu chính sách'}
                      </button>
                    </div>
                  )}
                </div>

                {editingPolicy ? (
                  <textarea
                    rows={6}
                    className="pricing-policy-textarea"
                    placeholder="Nhập các điều khoản bảo hành (phạm vi bảo hành, điều kiện tiếp nhận, trường hợp miễn trừ, thời gian xử lý)..."
                    value={policyDraft}
                    onChange={(e) => setPolicyDraft(e.target.value)}
                  />
                ) : warrantyPolicy ? (
                  <div className="pricing-policy-view-box">{warrantyPolicy}</div>
                ) : (
                  <div className="pricing-policy-view-box" style={{ color: '#94a3b8', fontStyle: 'italic' }}>
                    Chưa thiết lập nội dung chính sách bảo hành chung. Bấm "Chỉnh sửa chính sách" để thêm điều khoản.
                  </div>
                )}
              </div>
            </div>
          )}
        </div>

        <div className="pricing-modal-footer">
          <span className="pricing-footer-tip">
            {activeTab === 'CATALOG'
              ? 'Mẹo: Dùng nút Nhân bản để tạo nhanh mức giá riêng cho máy Dưới 10kW, 10–50kW và Trên 50kW.'
              : 'Mẹo: Bạn có thể tùy chỉnh quyền lợi riêng cho từng gói bảo hành và chỉnh sửa chính sách chung của xưởng ngay tại đây.'}
          </span>
          <button type="button" className="pricing-footer-close-btn" onClick={onClose}>
            Đóng
          </button>
        </div>
      </div>
    </div>
  );
};
