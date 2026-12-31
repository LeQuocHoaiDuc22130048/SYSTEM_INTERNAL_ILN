import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { AlertCircle, Edit2, FileText, Layers, Plus, Search, ShieldCheck, Sparkles, Trash2, X } from '@/components/icons';
import type { Customer } from '../../types/customer';
import type {
  CreateQuotationItemRequest,
  DiagnosedErrorDto,
  PendingQuotationOrderResponse,
  QuotationItemResponse,
  QuotationResponse,
  RepairServiceCatalogItem,
  RepairWarrantyPackageItem,
  WarrantyOptionDto,
} from '../../types/quotation';
import { getCustomers } from '../../utils/customerApi';
import {
  autoMatchFaultsFromInspectionText,
  detectPowerTierFromDeviceName,
  formatCurrencyInput,
  parseCurrencyInput,
} from '../../utils/faultMatcher';
import {
  createRepairQuotation,
  getPendingQuotationOrders,
  getRepairPricingCatalog,
  getRepairWarrantyPackages,
  updateRepairQuotation,
} from '../../utils/quotationApi';
import { formatVnd } from '../../utils/quotationHelpers';
import { usePermissionCheck } from '../../utils/permissionContext';

export interface PinnedQuotationOrder {
  id: string;
  orderCode: string;
  deviceName: string;
  serialNumber?: string | null;
  description?: string | null;
  latestInspectionMessage?: string | null;
}

interface PricedFaultForm {
  catalogId?: string | null;
  label: string;
  severity: string;
  quantity: number;
  unitPrice: number;
  adjustmentNote: string;
}

interface DraftItemForm {
  repairOrderId: string;
  orderCode: string;
  deviceName: string;
  serialNumber?: string | null;
  sourceInspectionText?: string;
  diagnosedErrors: PricedFaultForm[];
  customErrorInput: string;
  customErrorPrice: number;
  additionalLines: { description: string; quantity: number; unitPrice: number }[];
  discountAmount: number;
  warrantyOptions: {
    code: string;
    label: string;
    description: string;
    policyContent: string;
    months: number;
    fee: number;
    enabled: boolean;
  }[];
}

const FALLBACK_CATALOG: RepairServiceCatalogItem[] = [
  {
    id: 'fallback-igbt',
    code: 'ERR-IGBT-POWER',
    name: 'Hỏng công suất IGBT / Module công suất vào-ra',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'CRITICAL',
    defaultPrice: 2500000,
    unit: 'Bộ',
    keywords: 'chết công suất,hỏng công suất,igbt,module công suất',
    isActive: true,
    sortOrder: 10,
  },
  {
    id: 'fallback-driver',
    code: 'ERR-DRIVER-IGBT',
    name: 'Lỗi mạch kích IGBT / Driver công suất',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'HIGH',
    defaultPrice: 950000,
    unit: 'Mạch',
    keywords: 'mạch kích,driver,kích mềm',
    isActive: true,
    sortOrder: 20,
  },
  {
    id: 'fallback-relay',
    code: 'ERR-RELAY-ACDC',
    name: 'Hỏng relay đóng ngắt AC/DC',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'MEDIUM',
    defaultPrice: 750000,
    unit: 'Cụm',
    keywords: 'relay,rơ le,hổng relay,cháy relay',
    isActive: true,
    sortOrder: 30,
  },
  {
    id: 'fallback-psu',
    code: 'ERR-PSU-XFMR',
    name: 'Cháy biến áp nguồn / Lỗi nguồn xung điều khiển',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'HIGH',
    defaultPrice: 1200000,
    unit: 'Mạch',
    keywords: 'biến áp nguồn,nguồn xung,bo nguồn,mất nguồn',
    isActive: true,
    sortOrder: 40,
  },
  {
    id: 'fallback-cap',
    code: 'ERR-CAP-DC',
    name: 'Phồng / nổ tụ lọc nguồn DC Bus',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'MEDIUM',
    defaultPrice: 850000,
    unit: 'Bộ',
    keywords: 'phồng tụ,cháy tụ,nổ tụ',
    isActive: true,
    sortOrder: 50,
  },
  {
    id: 'fallback-dsp',
    code: 'ERR-DSP-BOARD',
    name: 'Hư hỏng board xử lý DSP / Bo điều khiển AC-DC',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'HIGH',
    defaultPrice: 1800000,
    unit: 'Bo',
    keywords: 'bo xử lí,bo xử lý,dsp,board ac,board dc,nổ linh kiện,thủng bo',
    isActive: true,
    sortOrder: 60,
  },
];

function buildDefaultWarrantyChoices(packages: RepairWarrantyPackageItem[]) {
  if (packages.length > 0) {
    const defaultIndex = Math.max(
      0,
      packages.findIndex((p) => p.isDefault)
    );
    return packages.map((pkg, idx) => ({
      code: pkg.code,
      label: pkg.label,
      description: pkg.description || '',
      policyContent: pkg.policyContent || '',
      months: pkg.months,
      fee: Number(pkg.defaultFee) || 0,
      enabled: idx === defaultIndex,
    }));
  }
  return [
    {
      code: 'STANDARD_6M',
      label: 'Bảo hành 6 tháng',
      description: 'Gói tiêu chuẩn',
      policyContent: '',
      months: 6,
      fee: 0,
      enabled: true,
    },
    {
      code: 'EXTENDED_12M',
      label: 'Bảo hành 1 năm',
      description: 'Bảo vệ toàn diện linh kiện',
      policyContent: '',
      months: 12,
      fee: 500000,
      enabled: false,
    },
  ];
}

function makeDefaultDraft(
  id: string,
  code: string,
  devName: string,
  sn: string | null | undefined,
  inspectionSource: string,
  catalog: RepairServiceCatalogItem[],
  warrantyPackages: RepairWarrantyPackageItem[]
): DraftItemForm {
  const detectedFaults = autoMatchFaultsFromInspectionText(inspectionSource, devName, catalog);
  const deviceTier = detectPowerTierFromDeviceName(devName);
  const laborCatalog =
    catalog.find((c) => c.isActive && c.category === 'LABOR' && c.powerTier === deviceTier) ||
    catalog.find((c) => c.isActive && c.category === 'LABOR' && c.powerTier === 'ALL') ||
    catalog.find((c) => c.isActive && c.category === 'LABOR');
  const defaultLaborPrice = laborCatalog ? Number(laborCatalog.defaultPrice) || 500000 : 500000;
  const defaultLaborDesc = laborCatalog
    ? laborCatalog.name
    : 'Công kỹ thuật vệ sinh & kiểm tra tải xưởng';

  return {
    repairOrderId: id,
    orderCode: code,
    deviceName: devName,
    serialNumber: sn,
    sourceInspectionText: inspectionSource || undefined,
    diagnosedErrors: detectedFaults,
    customErrorInput: '',
    customErrorPrice: 0,
    additionalLines: [{ description: defaultLaborDesc, quantity: 1, unitPrice: defaultLaborPrice }],
    discountAmount: 0,
    warrantyOptions: buildDefaultWarrantyChoices(warrantyPackages),
  };
}

function makeDraftFromExistingItem(
  item: QuotationItemResponse,
  warrantyPackages: RepairWarrantyPackageItem[]
): DraftItemForm {
  const hasPricedDiagnosedErrors = item.diagnosedErrors.some(
    (e) => e.unitPrice !== undefined && e.unitPrice !== null
  );

  const faults: PricedFaultForm[] = item.diagnosedErrors.map((e) => ({
    catalogId: e.catalogId || null,
    label: e.label,
    severity: e.severity || 'MEDIUM',
    quantity: e.quantity && e.quantity > 0 ? e.quantity : 1,
    unitPrice: e.unitPrice !== undefined && e.unitPrice !== null ? Number(e.unitPrice) : 0,
    adjustmentNote: e.adjustmentNote || '',
  }));

  const generatedFaultDescriptions = new Set(
    faults.map((f) =>
      f.adjustmentNote
        ? `Xử lý lỗi: ${f.label} (${f.adjustmentNote})`
        : `Xử lý lỗi: ${f.label}`
    )
  );

  const remainingLines = hasPricedDiagnosedErrors
    ? item.lineItems
        .filter((l) => !generatedFaultDescriptions.has(l.description.trim()))
        .map((l) => ({
          description: l.description,
          quantity: l.quantity,
          unitPrice: l.unitPrice,
        }))
    : item.lineItems.map((l) => ({
        description: l.description,
        quantity: l.quantity,
        unitPrice: l.unitPrice,
      }));

  const defaultWarranties = buildDefaultWarrantyChoices(warrantyPackages);
  const existingMap = new Map((item.warrantyOptions || []).map((w) => [w.code, w]));
  const mergedWarranties = defaultWarranties.map((dw) => {
    const found = existingMap.get(dw.code);
    return found
      ? {
          code: found.code,
          label: found.label,
          description: found.description || dw.description,
          policyContent: found.policyContent || dw.policyContent,
          months: found.months,
          fee: Number(found.fee) || 0,
          enabled: false,
        }
      : { ...dw, enabled: false };
  });
  for (const w of item.warrantyOptions || []) {
    if (!mergedWarranties.some((mw) => mw.code === w.code)) {
      mergedWarranties.push({
        code: w.code,
        label: w.label,
        description: w.description || '',
        policyContent: w.policyContent || '',
        months: w.months,
        fee: Number(w.fee) || 0,
        enabled: false,
      });
    }
  }

  const preferredCode =
    item.selectedWarrantyCode ||
    (item.warrantyOptions && item.warrantyOptions.length > 0 ? item.warrantyOptions[0].code : null);
  let matchedIdx = preferredCode
    ? mergedWarranties.findIndex((w) => w.code.toLowerCase() === preferredCode.toLowerCase())
    : -1;
  if (matchedIdx < 0 && mergedWarranties.length > 0) {
    matchedIdx = 0;
  }
  if (matchedIdx >= 0) {
    mergedWarranties[matchedIdx] = {
      ...mergedWarranties[matchedIdx],
      fee:
        item.warrantyFee !== undefined && item.warrantyFee !== null && item.selectedWarrantyCode
          ? Number(item.warrantyFee)
          : mergedWarranties[matchedIdx].fee,
      enabled: true,
    };
  }

  const combinedInspection = [item.orderDescription, item.latestInspectionNote]
    .filter(Boolean)
    .join(' — ');

  return {
    repairOrderId: item.repairOrderId,
    orderCode: item.orderCode,
    deviceName: item.deviceName,
    serialNumber: item.serialNumber,
    sourceInspectionText: combinedInspection || undefined,
    diagnosedErrors: faults,
    customErrorInput: '',
    customErrorPrice: 0,
    additionalLines: remainingLines,
    discountAmount: Number(item.discountAmount) || 0,
    warrantyOptions: mergedWarranties,
  };
}

function computeDeviceTotals(draft: DraftItemForm) {
  const faultsSubtotal = draft.diagnosedErrors.reduce(
    (sum, err) => sum + (Math.max(1, Number(err.quantity) || 1) * Math.max(0, Number(err.unitPrice) || 0)),
    0
  );
  const additionalSubtotal = draft.additionalLines.reduce(
    (sum, l) => sum + (Math.max(0, Number(l.quantity) || 0) * Math.max(0, Number(l.unitPrice) || 0)),
    0
  );
  const selectedWarranty = draft.warrantyOptions.find((w) => w.enabled);
  const warrantyFee = selectedWarranty ? Math.max(0, Number(selectedWarranty.fee) || 0) : 0;
  const gross = faultsSubtotal + additionalSubtotal;
  const discount = Math.min(gross, Math.max(0, Number(draft.discountAmount) || 0));
  const net = gross - discount + warrantyFee;
  return { faultsSubtotal, additionalSubtotal, gross, discount, warrantyFee, net };
}

interface CreateQuotationModalProps {
  isOpen: boolean;
  onClose: () => void;
  onCreated: (quotation: QuotationResponse, sendImmediately: boolean) => void;
  initialCustomerId?: string | null;
  initialCustomerName?: string | null;
  pinnedOrder?: PinnedQuotationOrder;
  editingQuotation?: QuotationResponse | null;
  isManagerOrAbove?: boolean;
}

export const CreateQuotationModal: React.FC<CreateQuotationModalProps> = ({
  isOpen,
  onClose,
  onCreated,
  initialCustomerId,
  initialCustomerName,
  pinnedOrder,
  editingQuotation = null,
  isManagerOrAbove = false,
}) => {
  const isEditMode = Boolean(editingQuotation);
  const isAlreadyDecided =
    editingQuotation?.status === 'APPROVED' ||
    editingQuotation?.status === 'PARTIAL_APPROVED' ||
    editingQuotation?.status === 'REJECTED' ||
    editingQuotation?.status === 'EXPIRED';

  const [catalogItems, setCatalogItems] = useState<RepairServiceCatalogItem[]>(FALLBACK_CATALOG);
  const [warrantyPackages, setWarrantyPackages] = useState<RepairWarrantyPackageItem[]>([]);

  const [customerId, setCustomerId] = useState<string>(initialCustomerId || '');
  const [customerName, setCustomerName] = useState<string>(initialCustomerName || '');
  const [customerSearch, setCustomerSearch] = useState('');
  const [customerOptions, setCustomerOptions] = useState<Customer[]>([]);
  const [searchingCustomers, setSearchingCustomers] = useState(false);

  const [pendingOrders, setPendingOrders] = useState<PendingQuotationOrderResponse[]>([]);
  const [loadingPendingOrders, setLoadingPendingOrders] = useState(false);
  const [selectedOrderIds, setSelectedOrderIds] = useState<string[]>([]);
  const [draftForms, setDraftForms] = useState<Record<string, DraftItemForm>>({});
  const [activeDeviceTabId, setActiveDeviceTabId] = useState<string>('');
  const [quoteTitle, setQuoteTitle] = useState('');
  const [quoteNote, setQuoteNote] = useState('');
  const [sendImmediately, setSendImmediately] = useState(true);
  const [resendToCustomer, setResendToCustomer] = useState(false);
  const [expandedWarrantyCode, setExpandedWarrantyCode] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [formError, setFormError] = useState('');

  const loadPendingOrdersForCustomer = useCallback(
    async (
      targetCustomerId: string,
      catList: RepairServiceCatalogItem[],
      warList: RepairWarrantyPackageItem[],
      pinned?: PinnedQuotationOrder,
      skipAutoSelect = false
    ) => {
      setLoadingPendingOrders(true);
      const res = await getPendingQuotationOrders(targetCustomerId);
      setLoadingPendingOrders(false);
      if (res.success && res.data) {
        setPendingOrders(res.data);
        if (pinned) {
          const matchedOrder = res.data.find((o) => o.id === pinned.id);
          if (matchedOrder) {
            const inspText = [
              matchedOrder.description,
              matchedOrder.latestInspectionMessage || matchedOrder.latestInspectionTitle,
            ]
              .filter(Boolean)
              .join(' — ');
            setDraftForms((prev) => ({
              ...prev,
              [pinned.id]: makeDefaultDraft(
                pinned.id,
                pinned.orderCode,
                pinned.deviceName,
                pinned.serialNumber || matchedOrder.serialNumber,
                inspText,
                catList,
                warList
              ),
            }));
          }
        } else if (!skipAutoSelect && res.data.length > 0) {
          const first = res.data[0];
          const inspText = [
            first.description,
            first.latestInspectionMessage || first.latestInspectionTitle,
          ]
            .filter(Boolean)
            .join(' — ');
          setSelectedOrderIds([first.id]);
          setDraftForms({
            [first.id]: makeDefaultDraft(
              first.id,
              first.orderCode,
              first.deviceName,
              first.serialNumber,
              inspText,
              catList,
              warList
            ),
          });
          setActiveDeviceTabId(first.id);
        }
      } else {
        setPendingOrders([]);
      }
    },
    []
  );

  // Initialize modal state (create or edit)
  useEffect(() => {
    if (!isOpen) return;
    let cancelled = false;
    setFormError('');

    const init = async () => {
      const [catRes, warRes] = await Promise.all([
        getRepairPricingCatalog(false),
        getRepairWarrantyPackages(false),
      ]);
      if (cancelled) return;

      const resolvedCatalog =
        catRes.success && catRes.data && catRes.data.length > 0 ? catRes.data : FALLBACK_CATALOG;
      const resolvedWarranties = warRes.success && warRes.data ? warRes.data : [];
      setCatalogItems(resolvedCatalog);
      setWarrantyPackages(resolvedWarranties);

      if (editingQuotation) {
        setCustomerId(editingQuotation.customerId);
        setCustomerName(editingQuotation.customerName);
        setQuoteTitle(editingQuotation.title || '');
        setQuoteNote(editingQuotation.note || '');
        setSendImmediately(editingQuotation.status === 'SENT');
        setResendToCustomer(false);

        const ids: string[] = [];
        const map: Record<string, DraftItemForm> = {};
        for (const item of editingQuotation.items) {
          ids.push(item.repairOrderId);
          map[item.repairOrderId] = makeDraftFromExistingItem(item, resolvedWarranties);
        }
        setSelectedOrderIds(ids);
        setDraftForms(map);
        setActiveDeviceTabId(ids[0] || '');
        void loadPendingOrdersForCustomer(
          editingQuotation.customerId,
          resolvedCatalog,
          resolvedWarranties,
          undefined,
          true
        );
        return;
      }

      setQuoteTitle('');
      setQuoteNote('');
      setSendImmediately(true);
      setResendToCustomer(false);
      setCustomerSearch('');
      setCustomerId(initialCustomerId || '');
      setCustomerName(initialCustomerName || '');

      if (pinnedOrder) {
        const initialInsp = [pinnedOrder.description, pinnedOrder.latestInspectionMessage]
          .filter(Boolean)
          .join(' — ');
        const initialForm = makeDefaultDraft(
          pinnedOrder.id,
          pinnedOrder.orderCode,
          pinnedOrder.deviceName,
          pinnedOrder.serialNumber,
          initialInsp,
          resolvedCatalog,
          resolvedWarranties
        );
        setSelectedOrderIds([pinnedOrder.id]);
        setDraftForms({ [pinnedOrder.id]: initialForm });
        setActiveDeviceTabId(pinnedOrder.id);
        if (initialCustomerId) {
          void loadPendingOrdersForCustomer(
            initialCustomerId,
            resolvedCatalog,
            resolvedWarranties,
            pinnedOrder
          );
        }
      } else {
        setSelectedOrderIds([]);
        setDraftForms({});
        setActiveDeviceTabId('');
        setPendingOrders([]);
        if (initialCustomerId) {
          void loadPendingOrdersForCustomer(initialCustomerId, resolvedCatalog, resolvedWarranties);
        }
      }
    };

    void init();
    return () => {
      cancelled = true;
    };
  }, [
    isOpen,
    editingQuotation,
    initialCustomerId,
    initialCustomerName,
    pinnedOrder,
    loadPendingOrdersForCustomer,
  ]);

  const canAction = usePermissionCheck();
  const canViewCustomers = canAction('CUSTOMER_VIEW');

  // Search customers when in standalone picker mode
  useEffect(() => {
    if (!isOpen || isEditMode || pinnedOrder || customerId || !canViewCustomers) return;
    let cancelled = false;
    const timer = window.setTimeout(async () => {
      setSearchingCustomers(true);
      const res = await getCustomers({ keyword: customerSearch, active: true, page: 0, size: 15 });
      if (!cancelled) {
        setSearchingCustomers(false);
        setCustomerOptions(res.success && res.data ? res.data.content : []);
      }
    }, 200);
    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [isOpen, isEditMode, pinnedOrder, customerId, customerSearch, canViewCustomers]);

  const handleSelectCustomer = (customer: Customer) => {
    setCustomerId(customer.id);
    setCustomerName(customer.customerName);
    setSelectedOrderIds([]);
    setDraftForms({});
    setActiveDeviceTabId('');
    void loadPendingOrdersForCustomer(customer.id, catalogItems, warrantyPackages);
  };

  const handleToggleOrder = (ord: PendingQuotationOrderResponse) => {
    if (pinnedOrder && ord.id === pinnedOrder.id) return;
    setSelectedOrderIds((prev) => {
      if (prev.includes(ord.id)) {
        const next = prev.filter((id) => id !== ord.id);
        if (activeDeviceTabId === ord.id) {
          setActiveDeviceTabId(pinnedOrder?.id || next[0] || '');
        }
        return next;
      }
      const inspText = [
        ord.description,
        ord.latestInspectionMessage || ord.latestInspectionTitle,
      ]
        .filter(Boolean)
        .join(' — ');
      setDraftForms((forms) => ({
        ...forms,
        [ord.id]:
          forms[ord.id] ||
          makeDefaultDraft(
            ord.id,
            ord.orderCode,
            ord.deviceName,
            ord.serialNumber,
            inspText,
            catalogItems,
            warrantyPackages
          ),
      }));
      if (!activeDeviceTabId) {
        setActiveDeviceTabId(ord.id);
      }
      return [...prev, ord.id];
    });
  };

  const updateActiveDraft = (updater: (draft: DraftItemForm) => DraftItemForm) => {
    setDraftForms((prev) => {
      const current = prev[activeDeviceTabId];
      if (!current) return prev;
      return { ...prev, [activeDeviceTabId]: updater(current) };
    });
  };

  const handleToggleCatalogItem = (cat: RepairServiceCatalogItem) => {
    if (cat.category === 'LABOR') {
      updateActiveDraft((draft) => ({
        ...draft,
        additionalLines: [
          ...draft.additionalLines,
          { description: cat.name, quantity: 1, unitPrice: Number(cat.defaultPrice) || 0 },
        ],
      }));
      return;
    }

    updateActiveDraft((draft) => {
      const exists = draft.diagnosedErrors.some((e) => e.label === cat.name);
      return {
        ...draft,
        diagnosedErrors: exists
          ? draft.diagnosedErrors.filter((e) => e.label !== cat.name)
          : [
              ...draft.diagnosedErrors,
              {
                catalogId: cat.id.startsWith('fallback-') ? null : cat.id,
                label: cat.name,
                severity: cat.category === 'TECHNICAL_FAULT' ? cat.severity || 'MEDIUM' : 'MEDIUM',
                quantity: 1,
                unitPrice: Number(cat.defaultPrice) || 0,
                adjustmentNote: cat.description?.trim() || '',
              },
            ],
      };
    });
  };

  const handleAddCustomError = () => {
    const active = draftForms[activeDeviceTabId];
    if (!active || !active.customErrorInput.trim()) return;
    const label = active.customErrorInput.trim();
    const price = Math.max(0, Number(active.customErrorPrice) || 0);
    updateActiveDraft((draft) => ({
      ...draft,
      customErrorInput: '',
      customErrorPrice: 0,
      diagnosedErrors: draft.diagnosedErrors.some((e) => e.label === label)
        ? draft.diagnosedErrors
        : [
            ...draft.diagnosedErrors,
            {
              catalogId: null,
              label,
              severity: 'MEDIUM',
              quantity: 1,
              unitPrice: price,
              adjustmentNote: '',
            },
          ],
    }));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setFormError('');

    if (!customerId) {
      setFormError('Vui lòng chọn khách hàng để lập báo giá.');
      return;
    }
    if (selectedOrderIds.length === 0) {
      setFormError('Vui lòng chọn ít nhất 1 đơn sửa chữa để đưa vào báo giá.');
      return;
    }

    const itemPayloads: CreateQuotationItemRequest[] = [];
    for (const id of selectedOrderIds) {
      const draft = draftForms[id];
      if (!draft) continue;

      const faultDtos: DiagnosedErrorDto[] = draft.diagnosedErrors
        .filter((f) => f.label.trim())
        .map((f) => {
          const qty = Math.max(1, Number(f.quantity) || 1);
          const uPrice = Math.max(0, Number(f.unitPrice) || 0);
          return {
            catalogId: f.catalogId || null,
            label: f.label.trim(),
            severity: f.severity || 'MEDIUM',
            quantity: qty,
            unitPrice: uPrice,
            amount: qty * uPrice,
            adjustmentNote: f.adjustmentNote.trim() || null,
          };
        });

      const faultGeneratedLines = faultDtos
        .filter((f) => (f.unitPrice ?? 0) > 0)
        .map((f) => ({
          description: f.adjustmentNote
            ? `Xử lý lỗi: ${f.label} (${f.adjustmentNote})`
            : `Xử lý lỗi: ${f.label}`,
          quantity: f.quantity || 1,
          unitPrice: Number(f.unitPrice) || 0,
        }));

      const extraLines = draft.additionalLines
        .filter((l) => l.description.trim() && Number(l.quantity) > 0)
        .map((l) => ({
          description: l.description.trim(),
          quantity: Math.max(1, Number(l.quantity) || 1),
          unitPrice: Math.max(0, Number(l.unitPrice) || 0),
        }));

      const allBillableLines = [...faultGeneratedLines, ...extraLines];
      if (allBillableLines.length === 0) {
        setFormError(
          `Thiết bị ${draft.deviceName} (${draft.orderCode}) cần nhập giá cho ít nhất 1 lỗi kỹ thuật hoặc 1 hạng mục chi phí.`
        );
        setActiveDeviceTabId(id);
        return;
      }

      const selectedWarranty =
        draft.warrantyOptions.find((w) => w.enabled) || draft.warrantyOptions[0];
      const enabledWarranties: WarrantyOptionDto[] = selectedWarranty
        ? [
            {
              code: selectedWarranty.code,
              label: selectedWarranty.label.trim() || `Bảo hành ${selectedWarranty.months} tháng`,
              description: selectedWarranty.description.trim() || undefined,
              policyContent: selectedWarranty.policyContent.trim() || undefined,
              months: Math.max(0, Number(selectedWarranty.months) || 0),
              fee: Math.max(0, Number(selectedWarranty.fee) || 0),
            },
          ]
        : [
            {
              code: 'STANDARD_6M',
              label: 'Bảo hành 6 tháng',
              description: 'Gói tiêu chuẩn',
              months: 6,
              fee: 0,
            },
          ];

      itemPayloads.push({
        repairOrderId: draft.repairOrderId,
        diagnosedErrors: faultDtos,
        lineItems: allBillableLines,
        warrantyOptions: enabledWarranties,
        discountAmount: Math.max(0, Number(draft.discountAmount) || 0),
      });
    }

    setSubmitting(true);
    const res =
      isEditMode && editingQuotation
        ? await updateRepairQuotation(editingQuotation.id, {
            title: quoteTitle.trim(),
            note: quoteNote.trim(),
            sendImmediately: editingQuotation.status === 'DRAFT' ? sendImmediately : undefined,
            resendToCustomer: isAlreadyDecided ? resendToCustomer : undefined,
            items: itemPayloads,
          })
        : await createRepairQuotation({
            customerId,
            title: quoteTitle.trim() || undefined,
            note: quoteNote.trim() || undefined,
            sendImmediately,
            items: itemPayloads,
          });
    setSubmitting(false);

    if (res.success && res.data) {
      const sentFlag = isEditMode
        ? res.data.status === 'SENT'
        : sendImmediately;
      onCreated(res.data, sentFlag);
    } else {
      setFormError(res.message || 'Không thể lưu báo giá');
    }
  };

  const activeDraft = draftForms[activeDeviceTabId];
  const activeTotals = useMemo(
    () => (activeDraft ? computeDeviceTotals(activeDraft) : null),
    [activeDraft]
  );

  const mergeableOrders = useMemo(() => {
    if (isEditMode) {
      const existingIds = new Set(editingQuotation?.items.map((i) => i.repairOrderId) || []);
      return pendingOrders.filter((o) => !existingIds.has(o.id));
    }
    return pinnedOrder ? pendingOrders.filter((o) => o.id !== pinnedOrder.id) : pendingOrders;
  }, [isEditMode, editingQuotation, pendingOrders, pinnedOrder]);

  const grandEstimated = selectedOrderIds.reduce((sum, id) => {
    const d = draftForms[id];
    if (!d) return sum;
    return sum + computeDeviceTotals(d).net;
  }, 0);

  const faultCatalogPresets = useMemo(() => {
    return catalogItems.filter((c) => c.isActive && c.category !== 'LABOR');
  }, [catalogItems]);

  if (!isOpen) return null;

  return (
    <div className="orders-modal-overlay" style={{ zIndex: 1200 }}>
      <div className="orders-modal-card quotation-modal-wide">
        <div className="modal-header">
          <h3>
            <FileText size={18} />
            {isEditMode
              ? `Chỉnh sửa Báo giá & Giá tiền (${editingQuotation?.quoteCode})`
              : `Tạo báo giá sửa chữa ${customerName ? `— ${customerName}` : ''}`}
          </h3>
          <button
            type="button"
            className="close-modal-btn"
            onClick={() => !submitting && onClose()}
          >
            <X size={18} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="modal-form">
          <div className="quotation-modal-scroll">
            {formError && (
              <div
                style={{
                  padding: '8px 12px',
                  background: '#fee2e2',
                  color: '#dc2626',
                  borderRadius: 8,
                  fontSize: '0.82rem',
                  marginBottom: 12,
                }}
              >
                {formError}
              </div>
            )}

            {/* Chọn khách hàng khi mở tạo mới từ trang Quản lý báo giá */}
            {!isEditMode && !pinnedOrder && (
              <div className="quotation-customer-picker">
                {customerId ? (
                  <div className="quotation-selected-customer">
                    <div>
                      <span className="quotation-picker-label">Khách hàng đã chọn:</span>{' '}
                      <strong>{customerName}</strong>
                    </div>
                    <button
                      type="button"
                      className="quotation-btn-sm"
                      onClick={() => {
                        setCustomerId('');
                        setCustomerName('');
                        setPendingOrders([]);
                        setSelectedOrderIds([]);
                        setDraftForms({});
                        setActiveDeviceTabId('');
                      }}
                    >
                      Đổi khách hàng
                    </button>
                  </div>
                ) : (
                  <div className="form-group" style={{ marginBottom: 12 }}>
                    <label>Chọn khách hàng cần lập báo giá *</label>
                    <div className="quotation-customer-search">
                      <Search size={15} />
                      <input
                        type="text"
                        placeholder="Tìm tên khách hàng, mã KH, số điện thoại..."
                        value={customerSearch}
                        onChange={(e) => setCustomerSearch(e.target.value)}
                      />
                    </div>
                    <div className="quotation-customer-list">
                      {searchingCustomers ? (
                        <div className="quotation-picker-empty">Đang tìm khách hàng...</div>
                      ) : customerOptions.length === 0 ? (
                        <div className="quotation-picker-empty">Không tìm thấy khách hàng phù hợp</div>
                      ) : (
                        customerOptions.map((c) => (
                          <button
                            key={c.id}
                            type="button"
                            className="quotation-customer-option"
                            onClick={() => handleSelectCustomer(c)}
                          >
                            <div>
                              <strong>{c.customerName}</strong>
                              <span className="quotation-customer-code">{c.customerCode}</span>
                            </div>
                            <span>{c.phone || c.email || '—'}</span>
                          </button>
                        ))
                      )}
                    </div>
                  </div>
                )}
              </div>
            )}

            {customerId && loadingPendingOrders && (
              <div className="quotation-picker-empty">Đang tải danh sách đơn chờ báo giá...</div>
            )}

            {!isEditMode && customerId && !loadingPendingOrders && !pinnedOrder && mergeableOrders.length === 0 && (
              <div className="quotation-picker-empty">
                Khách hàng này hiện không có đơn sửa chữa ở trạng thái chờ/đã kiểm tra chưa lập báo giá.
              </div>
            )}

            {mergeableOrders.length > 0 && (
              <div className="quotation-merge-box">
                <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontSize: '0.82rem', fontWeight: 700, color: '#1e3a8a' }}>
                  <Layers size={15} />
                  {isEditMode
                    ? `Gộp thêm đơn sửa chữa khác của ${customerName} (${mergeableOrders.length} máy chờ báo giá):`
                    : pinnedOrder
                    ? `Khách hàng này đang có ${mergeableOrders.length} máy khác chưa lập báo giá — Tick để gộp chung:`
                    : `Chọn các đơn sửa chữa (${mergeableOrders.length} máy chờ báo giá) để gộp vào phiếu:`}
                </div>
                <div className="quotation-merge-list">
                  {mergeableOrders.map((ord) => {
                    const checked = selectedOrderIds.includes(ord.id);
                    return (
                      <label
                        key={ord.id}
                        className={`quotation-merge-chip ${checked ? 'selected' : ''}`}
                      >
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={() => handleToggleOrder(ord)}
                        />
                        <span>
                          <strong>{ord.orderCode}</strong> · {ord.deviceName} ({ord.statusLabel})
                          {ord.hasInspectionReport ? ' • Đã báo lỗi' : ''}
                        </span>
                      </label>
                    );
                  })}
                </div>
              </div>
            )}

            {selectedOrderIds.length > 1 && (
              <div className="quotation-device-tabs">
                {selectedOrderIds.map((id, index) => {
                  const d = draftForms[id];
                  if (!d) return null;
                  const net = computeDeviceTotals(d).net;
                  return (
                    <button
                      key={id}
                      type="button"
                      className={`quotation-device-tab ${activeDeviceTabId === id ? 'active' : ''}`}
                      onClick={() => setActiveDeviceTabId(id)}
                    >
                      {index + 1}. {d.orderCode} ({d.deviceName}) · {formatVnd(net)}
                    </button>
                  );
                })}
              </div>
            )}

            {activeDraft && activeTotals && (
              <div>
                <div
                  style={{
                    display: 'flex',
                    justifyContent: 'space-between',
                    alignItems: 'center',
                    flexWrap: 'wrap',
                    gap: 8,
                    marginBottom: 8,
                  }}
                >
                  <div style={{ fontSize: '0.86rem', fontWeight: 700, color: '#0f172a' }}>
                    Thiết bị: {activeDraft.deviceName} · Mã đơn: {activeDraft.orderCode}
                    {activeDraft.serialNumber ? ` · S/N: ${activeDraft.serialNumber}` : ''}
                  </div>
                  <div style={{ fontSize: '0.82rem', fontWeight: 700, color: '#25437a' }}>
                    Tạm tính máy này: {formatVnd(activeTotals.net)}
                  </div>
                </div>

                {activeDraft.sourceInspectionText && (
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'flex-start',
                      gap: 8,
                      padding: '8px 12px',
                      borderRadius: 8,
                      background: '#eff6ff',
                      border: '1px solid #bfdbfe',
                      fontSize: '0.78rem',
                      color: '#1e3a8a',
                      marginBottom: 12,
                    }}
                  >
                    <Sparkles size={15} style={{ flexShrink: 0, marginTop: 2 }} />
                    <div>
                      <strong>Kết quả kiểm tra kỹ thuật từ đơn hàng:</strong>{' '}
                      {activeDraft.sourceInspectionText}
                    </div>
                  </div>
                )}

                {/* 1. CHỌN LỖI TỪ BẢNG GIÁ & ĐIỀU CHỈNH GIÁ TỪNG LỖI */}
                <div className="form-group">
                  <label>
                    1. Lỗi kỹ thuật chẩn đoán &amp; Điều chỉnh giá từng lỗi (Chọn nhanh từ bảng giá chuẩn)
                  </label>
                  <div className="quotation-error-presets">
                    {faultCatalogPresets.map((cat) => {
                      const selected = activeDraft.diagnosedErrors.some((e) => e.label === cat.name);
                      return (
                        <button
                          key={cat.id}
                          type="button"
                          className={`quotation-preset-btn ${selected ? 'selected' : ''}`}
                          onClick={() => handleToggleCatalogItem(cat)}
                          title={
                            cat.description
                              ? `${cat.name} — ${cat.description} (${formatVnd(cat.defaultPrice)})`
                              : `${cat.name} — Giá chuẩn: ${formatVnd(cat.defaultPrice)}`
                          }
                        >
                          {selected ? '✓ ' : '+ '}
                          {cat.name} ({formatVnd(cat.defaultPrice)})
                        </button>
                      );
                    })}
                  </div>

                  {/* Thêm lỗi tùy chỉnh ngoài bảng giá */}
                  <div className="quotation-custom-error-row">
                    <input
                      type="text"
                      placeholder="Nhập thêm lỗi kỹ thuật phát sinh khác..."
                      value={activeDraft.customErrorInput}
                      onChange={(e) =>
                        updateActiveDraft((d) => ({ ...d, customErrorInput: e.target.value }))
                      }
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') {
                          e.preventDefault();
                          handleAddCustomError();
                        }
                      }}
                    />
                    <div className="quotation-currency-wrap">
                      <input
                        type="text"
                        inputMode="numeric"
                        placeholder="Đơn giá (VD: 850.000)"
                        value={activeDraft.customErrorPrice ? formatCurrencyInput(activeDraft.customErrorPrice) : ''}
                        onChange={(e) =>
                          updateActiveDraft((d) => ({
                            ...d,
                            customErrorPrice: parseCurrencyInput(e.target.value),
                          }))
                        }
                      />
                      <span className="quotation-currency-unit">đ</span>
                    </div>
                    <button
                      type="button"
                      className="quotation-btn-sm primary"
                      onClick={handleAddCustomError}
                      style={{ display: 'inline-flex', alignItems: 'center', gap: 4, height: 34 }}
                    >
                      <Plus size={13} /> Thêm lỗi
                    </button>
                  </div>

                  {/* Bảng điều chỉnh giá trực tiếp trên từng lỗi kỹ thuật */}
                  {activeDraft.diagnosedErrors.length > 0 && (
                    <div className="quotation-fault-box">
                      <div className="quotation-fault-grid-head">
                        <span>Lỗi kỹ thuật</span>
                        <span>SL</span>
                        <span>Đơn giá sửa</span>
                        <span>Ghi chú điều chỉnh</span>
                        <span style={{ textAlign: 'right' }}>Thành tiền</span>
                        <span />
                      </div>

                      {activeDraft.diagnosedErrors.map((err, idx) => {
                        const rowTotal =
                          Math.max(1, Number(err.quantity) || 1) *
                          Math.max(0, Number(err.unitPrice) || 0);
                        return (
                          <div
                            key={`${idx}-${err.catalogId || 'custom'}`}
                            className="quotation-fault-grid-row"
                          >
                            <input
                              type="text"
                              value={err.label}
                              onChange={(e) =>
                                updateActiveDraft((d) => ({
                                  ...d,
                                  diagnosedErrors: d.diagnosedErrors.map((item, i) =>
                                    i === idx ? { ...item, label: e.target.value } : item
                                  ),
                                }))
                              }
                            />
                            <input
                              type="number"
                              min={1}
                              value={err.quantity}
                              onChange={(e) =>
                                updateActiveDraft((d) => ({
                                  ...d,
                                  diagnosedErrors: d.diagnosedErrors.map((item, i) =>
                                    i === idx
                                      ? { ...item, quantity: Math.max(1, Number(e.target.value) || 1) }
                                      : item
                                  ),
                                }))
                              }
                            />
                            <div className="quotation-currency-wrap">
                              <input
                                type="text"
                                inputMode="numeric"
                                value={formatCurrencyInput(err.unitPrice)}
                                onChange={(e) =>
                                  updateActiveDraft((d) => ({
                                    ...d,
                                    diagnosedErrors: d.diagnosedErrors.map((item, i) =>
                                      i === idx
                                        ? { ...item, unitPrice: parseCurrencyInput(e.target.value) }
                                        : item
                                    ),
                                  }))
                                }
                              />
                              <span className="quotation-currency-unit">đ</span>
                            </div>
                            <input
                              type="text"
                              placeholder="VD: Cháy nặng +300k"
                              value={err.adjustmentNote}
                              onChange={(e) =>
                                updateActiveDraft((d) => ({
                                  ...d,
                                  diagnosedErrors: d.diagnosedErrors.map((item, i) =>
                                    i === idx ? { ...item, adjustmentNote: e.target.value } : item
                                  ),
                                }))
                              }
                            />
                            <div
                              style={{
                                textAlign: 'right',
                                fontSize: '0.8rem',
                                fontWeight: 700,
                                color: '#0f172a',
                              }}
                            >
                              {formatVnd(rowTotal)}
                            </div>
                            <button
                              type="button"
                              className="btn-icon-action"
                              onClick={() =>
                                updateActiveDraft((d) => ({
                                  ...d,
                                  diagnosedErrors: d.diagnosedErrors.filter((_, i) => i !== idx),
                                }))
                              }
                              title="Xóa lỗi này"
                            >
                              <Trash2 size={14} />
                            </button>
                          </div>
                        );
                      })}
                      <div
                        style={{
                          textAlign: 'right',
                          fontSize: '0.78rem',
                          fontWeight: 700,
                          color: '#25437a',
                          paddingTop: 6,
                          borderTop: '1px dashed #e2e8f0',
                        }}
                      >
                        Tổng chi phí xử lý lỗi kỹ thuật: {formatVnd(activeTotals.faultsSubtotal)}
                      </div>
                    </div>
                  )}
                </div>

                {/* 2. HẠNG MỤC CÔNG KỸ THUẬT / LINH KIỆN BỔ SUNG */}
                <div className="quotation-section-card">
                  <div className="quotation-section-card-head">
                    <span className="quotation-section-card-title">
                      2. Công kỹ thuật / Linh kiện bổ sung khác (tùy chọn)
                    </span>
                    <button
                      type="button"
                      className="quotation-btn-sm"
                      onClick={() =>
                        updateActiveDraft((d) => ({
                          ...d,
                          additionalLines: [
                            ...d.additionalLines,
                            { description: '', quantity: 1, unitPrice: 0 },
                          ],
                        }))
                      }
                    >
                      + Thêm hạng mục phụ / công kiểm tra
                    </button>
                  </div>

                  {activeDraft.additionalLines.length > 0 && (
                    <div className="quotation-line-grid-head">
                      <span>Hạng mục / Công kỹ thuật</span>
                      <span>SL</span>
                      <span>Đơn giá</span>
                      <span style={{ textAlign: 'right' }}>Thành tiền</span>
                      <span />
                    </div>
                  )}

                  {activeDraft.additionalLines.map((line, idx) => {
                    const lineTotal =
                      Math.max(1, Number(line.quantity) || 1) *
                      Math.max(0, Number(line.unitPrice) || 0);
                    return (
                      <div key={idx} className="quotation-line-row">
                        <input
                          type="text"
                          placeholder="VD: Công kỹ thuật vệ sinh & kiểm tra tải xưởng"
                          value={line.description}
                          onChange={(e) =>
                            updateActiveDraft((d) => ({
                              ...d,
                              additionalLines: d.additionalLines.map((l, i) =>
                                i === idx ? { ...l, description: e.target.value } : l
                              ),
                            }))
                          }
                        />
                        <input
                          type="number"
                          min={1}
                          value={line.quantity}
                          onChange={(e) =>
                            updateActiveDraft((d) => ({
                              ...d,
                              additionalLines: d.additionalLines.map((l, i) =>
                                i === idx ? { ...l, quantity: Math.max(1, Number(e.target.value) || 1) } : l
                              ),
                            }))
                          }
                        />
                        <div className="quotation-currency-wrap">
                          <input
                            type="text"
                            inputMode="numeric"
                            placeholder="0"
                            value={formatCurrencyInput(line.unitPrice)}
                            onChange={(e) =>
                              updateActiveDraft((d) => ({
                                ...d,
                                additionalLines: d.additionalLines.map((l, i) =>
                                  i === idx ? { ...l, unitPrice: parseCurrencyInput(e.target.value) } : l
                                ),
                              }))
                            }
                          />
                          <span className="quotation-currency-unit">đ</span>
                        </div>
                        <div className="quotation-line-amount">{formatVnd(lineTotal)}</div>
                        <button
                          type="button"
                          className="btn-icon-action"
                          onClick={() =>
                            updateActiveDraft((d) => ({
                              ...d,
                              additionalLines: d.additionalLines.filter((_, i) => i !== idx),
                            }))
                          }
                          title="Xóa dòng"
                        >
                          <Trash2 size={14} />
                        </button>
                      </div>
                    );
                  })}

                  <div
                    className="quotation-discount-bar"
                    style={{ paddingTop: 10, borderTop: '1px dashed #e2e8f0' }}
                  >
                    <div className="quotation-discount-input-group">
                      <span>Giảm giá / Hỗ trợ trên máy này:</span>
                      <div className="quotation-currency-wrap">
                        <input
                          type="text"
                          inputMode="numeric"
                          value={activeDraft.discountAmount ? formatCurrencyInput(activeDraft.discountAmount) : ''}
                          placeholder="0"
                          onChange={(e) =>
                            updateActiveDraft((d) => ({
                              ...d,
                              discountAmount: parseCurrencyInput(e.target.value),
                            }))
                          }
                        />
                        <span className="quotation-currency-unit">đ</span>
                      </div>
                    </div>
                    <div style={{ fontSize: '0.8rem', fontWeight: 700, color: '#25437a' }}>
                      Tổng hạng mục phụ: {formatVnd(activeTotals.additionalSubtotal)}
                    </div>
                  </div>
                </div>

                {/* 3. GÓI BẢO HÀNH & PHỤ PHÍ */}
                <div className="quotation-warranty-card">
                  <div className="quotation-warranty-header">
                    <ShieldCheck size={16} color="#25437a" />
                    <span>3. Chọn 1 Gói Bảo hành &amp; Phụ phí áp dụng cho máy này</span>
                  </div>
                  <div className="quotation-warranty-list">
                    {activeDraft.warrantyOptions.map((wOpt, wIdx) => {
                      const isExpanded = expandedWarrantyCode === `${activeDraft.repairOrderId}:${wOpt.code}`;
                      return (
                        <div
                          key={wOpt.code}
                          className={`quotation-warranty-row ${wOpt.enabled ? 'enabled' : ''}`}
                        >
                          <label className="quotation-warranty-label">
                            <input
                              type="radio"
                              name={`warranty-option-${activeDraft.repairOrderId}`}
                              checked={wOpt.enabled}
                              onChange={() =>
                                updateActiveDraft((d) => ({
                                  ...d,
                                  warrantyOptions: d.warrantyOptions.map((w, i) => ({
                                    ...w,
                                    enabled: i === wIdx,
                                  })),
                                }))
                              }
                            />
                            <span>
                              <span className="quotation-warranty-title">{wOpt.label}</span>{' '}
                              <span>({wOpt.months} tháng)</span>
                              {wOpt.description && (
                                <span className="quotation-warranty-desc"> — {wOpt.description}</span>
                              )}
                            </span>
                          </label>
                          {wOpt.enabled && (
                            <div className="quotation-warranty-fee">
                              <span>Phụ phí:</span>
                              <div className="quotation-currency-wrap">
                                <input
                                  type="text"
                                  inputMode="numeric"
                                  value={formatCurrencyInput(wOpt.fee)}
                                  onChange={(e) =>
                                    updateActiveDraft((d) => ({
                                      ...d,
                                      warrantyOptions: d.warrantyOptions.map((w, i) =>
                                        i === wIdx
                                          ? { ...w, fee: parseCurrencyInput(e.target.value) }
                                          : w
                                      ),
                                    }))
                                  }
                                />
                                <span className="quotation-currency-unit">đ</span>
                              </div>
                              <button
                                type="button"
                                className="quotation-btn-sm"
                                onClick={() =>
                                  setExpandedWarrantyCode(
                                    isExpanded ? null : `${activeDraft.repairOrderId}:${wOpt.code}`
                                  )
                                }
                                title="Tùy chỉnh tên, thời hạn và điều khoản gói bảo hành cho riêng máy này"
                              >
                                <Edit2 size={12} />
                              </button>
                            </div>
                          )}

                          {wOpt.enabled && isExpanded && (
                            <div
                              style={{
                                gridColumn: '1 / -1',
                                marginTop: 6,
                                paddingTop: 10,
                                borderTop: '1px dashed #cbd5e1',
                                display: 'grid',
                                gridTemplateColumns: 'minmax(0, 1.5fr) 110px minmax(0, 2fr)',
                                gap: 8,
                              }}
                            >
                              <input
                                type="text"
                                placeholder="Tên gói bảo hành"
                                value={wOpt.label}
                                onChange={(e) =>
                                  updateActiveDraft((d) => ({
                                    ...d,
                                    warrantyOptions: d.warrantyOptions.map((w, i) =>
                                      i === wIdx ? { ...w, label: e.target.value } : w
                                    ),
                                  }))
                                }
                              />
                              <input
                                type="number"
                                min={0}
                                placeholder="Số tháng"
                                value={wOpt.months}
                                onChange={(e) =>
                                  updateActiveDraft((d) => ({
                                    ...d,
                                    warrantyOptions: d.warrantyOptions.map((w, i) =>
                                      i === wIdx
                                        ? { ...w, months: Math.max(0, Number(e.target.value) || 0) }
                                        : w
                                    ),
                                  }))
                                }
                              />
                              <input
                                type="text"
                                placeholder="Mô tả ngắn gói bảo hành"
                                value={wOpt.description}
                                onChange={(e) =>
                                  updateActiveDraft((d) => ({
                                    ...d,
                                    warrantyOptions: d.warrantyOptions.map((w, i) =>
                                      i === wIdx ? { ...w, description: e.target.value } : w
                                    ),
                                  }))
                                }
                              />
                              <textarea
                                rows={2}
                                style={{ gridColumn: '1 / -1' }}
                                placeholder="Chi tiết chính sách / điều khoản áp dụng riêng cho gói này..."
                                value={wOpt.policyContent}
                                onChange={(e) =>
                                  updateActiveDraft((d) => ({
                                    ...d,
                                    warrantyOptions: d.warrantyOptions.map((w, i) =>
                                      i === wIdx ? { ...w, policyContent: e.target.value } : w
                                    ),
                                  }))
                                }
                              />
                            </div>
                          )}
                        </div>
                      );
                    })}
                  </div>
                </div>
              </div>
            )}

            {selectedOrderIds.length > 0 && (
              <>
                <div className="form-group" style={{ marginTop: 12 }}>
                  <label>Tiêu đề phiếu báo giá (tùy chọn)</label>
                  <input
                    type="text"
                    placeholder="VD: Báo giá sửa chữa cụm biến tần đợt 11/2026"
                    value={quoteTitle}
                    onChange={(e) => setQuoteTitle(e.target.value)}
                  />
                </div>

                <div className="form-group" style={{ marginTop: 10 }}>
                  <label>Ghi chú gửi khách (tùy chọn)</label>
                  <textarea
                    rows={2}
                    placeholder="VD: Giá đã bao gồm công kiểm tra tải xưởng..."
                    value={quoteNote}
                    onChange={(e) => setQuoteNote(e.target.value)}
                  />
                </div>

                {!isManagerOrAbove && (
                  <div
                    style={{
                      marginTop: 10,
                      padding: '8px 12px',
                      borderRadius: 10,
                      background: '#f5f3ff',
                      border: '1px solid #ddd6fe',
                      fontSize: '0.79rem',
                      color: '#5b21b6',
                    }}
                  >
                    <strong>Quy trình duyệt báo giá:</strong> Báo giá do nhân viên lập sẽ được gửi tới{' '}
                    <strong>Admin / Quản lý</strong> kiểm tra và chấp nhận trước khi gửi chính thức tới khách hàng.
                  </div>
                )}

                {(!isEditMode || editingQuotation?.status === 'DRAFT') && (
                  <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.82rem', marginTop: 8 }}>
                    <input
                      type="checkbox"
                      checked={sendImmediately}
                      onChange={(e) => setSendImmediately(e.target.checked)}
                    />
                    {isManagerOrAbove
                      ? 'Gửi thông báo & mở duyệt cho khách hàng ngay sau khi lưu'
                      : 'Gửi tới Admin / Quản lý duyệt ngay sau khi lưu (bỏ chọn để lưu nháp)'}
                  </label>
                )}

                {isEditMode && isAlreadyDecided && (
                  <div
                    style={{
                      marginTop: 10,
                      padding: '10px 12px',
                      borderRadius: 10,
                      background: '#fffbeb',
                      border: '1px solid #fde68a',
                      fontSize: '0.8rem',
                      color: '#78350f',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 700, marginBottom: 4 }}>
                      <AlertCircle size={15} />
                      Phiếu báo giá này đã có phản hồi từ khách ({editingQuotation?.statusLabel})
                    </div>
                    <label style={{ display: 'flex', alignItems: 'center', gap: 8, cursor: 'pointer' }}>
                      <input
                        type="checkbox"
                        checked={resendToCustomer}
                        onChange={(e) => setResendToCustomer(e.target.checked)}
                      />
                      <span>
                        <strong>
                          {isManagerOrAbove
                            ? 'Gửi lại để khách xác nhận mức giá mới'
                            : 'Gửi quản lý duyệt lại để báo mức giá mới cho khách'}
                        </strong>{' '}
                        (Bỏ chọn nếu chỉ muốn <em>cập nhật giá chốt nội bộ</em> mà giữ nguyên quyết định duyệt hiện tại)
                      </span>
                    </label>
                  </div>
                )}
              </>
            )}
          </div>

          <div className="modal-actions">
            <div>
              <div
                style={{
                  fontSize: '0.96rem',
                  fontWeight: 800,
                  color: '#1e3a8a',
                  fontVariantNumeric: 'tabular-nums',
                }}
              >
                Tổng báo giá ({selectedOrderIds.length} máy): {formatVnd(grandEstimated)}
              </div>
              <div style={{ fontSize: '0.75rem', color: '#64748b', marginTop: 2 }}>
                Tự động tổng hợp từ giá từng lỗi kỹ thuật + hạng mục phụ + phí bảo hành − giảm giá
              </div>
            </div>
            <div style={{ display: 'flex', gap: 10, alignItems: 'center' }}>
              <button
                type="button"
                className="btn-cancel"
                disabled={submitting}
                onClick={onClose}
              >
                Đóng
              </button>
              <button
                type="submit"
                className="btn-submit"
                disabled={submitting || selectedOrderIds.length === 0}
              >
                {isEditMode
                  ? resendToCustomer
                    ? isManagerOrAbove
                      ? 'Lưu & Gửi khách duyệt lại'
                      : 'Lưu & Gửi quản lý duyệt lại'
                    : editingQuotation?.status === 'DRAFT' && sendImmediately
                    ? isManagerOrAbove
                      ? 'Lưu & Gửi khách ngay'
                      : 'Lưu & Gửi quản lý duyệt'
                    : 'Lưu điều chỉnh báo giá'
                  : sendImmediately
                  ? isManagerOrAbove
                    ? 'Tạo & Gửi báo giá'
                    : 'Tạo & Gửi quản lý duyệt'
                  : 'Lưu nháp'}
              </button>
            </div>
          </div>
        </form>
      </div>
    </div>
  );
};
