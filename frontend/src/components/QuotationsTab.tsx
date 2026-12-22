import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  ClipboardCheck,
  Edit2,
  ExternalLink,
  FileText,
  Landmark,
  Plus,
  RefreshCw,
  Search,
  Send,
  Settings,
  ShieldCheck,
  User,
  XCircle,
} from '@/components/icons';
import type { UserInfo } from '../mockData';
import type {
  PendingQuotationOrderResponse,
  QuotationResponse,
} from '../types/quotation';
import { usePermissionCheck } from '../utils/permissionContext';
import {
  cancelRepairQuotation,
  getPendingQuotationOrders,
  getRepairQuotationById,
  reviewQuotationApproval,
  searchRepairQuotations,
  sendRepairQuotation,
  verifyQuotationPaymentProof,
} from '../utils/quotationApi';
import {
  canManageQuotations,
  formatQuoteDateTime,
  formatVnd,
  getQuotationPaymentMeta,
  getQuotationStatusClass,
} from '../utils/quotationHelpers';
import {
  CreateQuotationModal,
  type PinnedQuotationOrder,
} from './orders/CreateQuotationModal';
import { RepairPricingCatalogModal } from './orders/RepairPricingCatalogModal';
import './OrdersTab.css';
import './orders/OrderQuotationSection.css';
import './QuotationsTab.css';

type FilterPreset =
  | 'ALL'
  | 'PENDING_ORDERS'
  | 'PENDING_APPROVAL'
  | 'SENT'
  | 'UNPAID'
  | 'PENDING_VERIFY'
  | 'PAID'
  | 'DRAFT'
  | 'CLOSED';

interface QuotationsTabProps {
  showToast?: (message: string) => void;
  currentUser?: UserInfo | null;
  refreshTrigger?: number;
}

export const QuotationsTab: React.FC<QuotationsTabProps> = ({
  showToast,
  currentUser: _currentUser,
  refreshTrigger = 0,
}) => {
  const canAction = usePermissionCheck();
  const canManage = useMemo(() => canManageQuotations(canAction), [canAction]);
  const canConfigureCatalog = useMemo(() => canAction('REPAIR_PRICING_MANAGE'), [canAction]);
  const canApproveQuotations = useMemo(() => canAction('REPAIR_QUOTATION_APPROVE'), [canAction]);

  const [quotations, setQuotations] = useState<QuotationResponse[]>([]);
  const [unquotedOrders, setUnquotedOrders] = useState<PendingQuotationOrderResponse[]>([]);
  const [totalElements, setTotalElements] = useState<number>(0);
  const [loading, setLoading] = useState<boolean>(true);
  const [selectedId, setSelectedId] = useState<string>('');
  const [selectedPendingOrderId, setSelectedPendingOrderId] = useState<string>('');
  const [searchTerm, setSearchTerm] = useState<string>('');
  const [filterPreset, setFilterPreset] = useState<FilterPreset>('ALL');

  const [isCreateOpen, setIsCreateOpen] = useState<boolean>(false);
  const [isCatalogOpen, setIsCatalogOpen] = useState<boolean>(false);
  const [createForCustomer, setCreateForCustomer] = useState<{ id: string; name: string } | null>(null);
  const [pinnedOrder, setPinnedOrder] = useState<PinnedQuotationOrder | undefined>(undefined);
  const [editingQuotation, setEditingQuotation] = useState<QuotationResponse | null>(null);

  const [acting, setActing] = useState<boolean>(false);
  const [rejectingProofId, setRejectingProofId] = useState<string | null>(null);
  const [rejectReasonInput, setRejectReasonInput] = useState<string>('');
  const [rejectingApprovalId, setRejectingApprovalId] = useState<string | null>(null);
  const [approvalRejectReason, setApprovalRejectReason] = useState<string>('');

  const fetchQuotationsAndOrders = useCallback(async (isSilent = false) => {
    if (!isSilent) setLoading(true);
    const [quoteRes, ordRes] = await Promise.all([
      searchRepairQuotations({ page: 0, size: 200 }),
      getPendingQuotationOrders(),
    ]);

    const nextOrders = ordRes.success && ordRes.data ? ordRes.data : [];
    setUnquotedOrders(nextOrders);

    if (quoteRes.success && quoteRes.data) {
      const list = quoteRes.data.content || [];
      setQuotations(list);
      setTotalElements(quoteRes.data.totalElements ?? list.length);
      setSelectedId((prev) => {
        if (prev && list.some((q) => q.id === prev)) return prev;
        return list[0]?.id ?? '';
      });
      // If there are no quotations yet in the system, automatically show reported/checked orders awaiting quote!
      if (list.length === 0 && nextOrders.length > 0) {
        setFilterPreset((cur) => (cur === 'ALL' ? 'PENDING_ORDERS' : cur));
        setSelectedPendingOrderId((prev) => prev || nextOrders[0]?.id || '');
      }
    } else if (!isSilent) {
      showToast?.(quoteRes.message || 'Không thể tải danh sách báo giá');
    }
    setLoading(false);
  }, [showToast]);

  useEffect(() => {
    void fetchQuotationsAndOrders();
  }, [fetchQuotationsAndOrders, refreshTrigger]);

  const refreshOne = async (quotationId: string) => {
    const detail = await getRepairQuotationById(quotationId);
    if (detail.success && detail.data) {
      setQuotations((prev) =>
        prev.map((q) => (q.id === quotationId ? detail.data! : q))
      );
      const ordRes = await getPendingQuotationOrders();
      if (ordRes.success && ordRes.data) setUnquotedOrders(ordRes.data);
    } else {
      await fetchQuotationsAndOrders(true);
    }
  };

  const summary = useMemo(() => {
    let pendingApproval = 0;
    let sent = 0;
    let unpaid = 0;
    let pendingVerify = 0;
    let paid = 0;

    for (const q of quotations) {
      if (q.status === 'PENDING_APPROVAL') pendingApproval += 1;
      if (q.status === 'SENT') sent += 1;
      const payMeta = getQuotationPaymentMeta(q);
      if (payMeta.state === 'PENDING_VERIFY') {
        pendingVerify += 1;
        unpaid += 1;
      } else if (payMeta.state === 'UNPAID') {
        unpaid += 1;
      } else if (payMeta.state === 'VERIFIED') {
        paid += 1;
      }
    }
    return {
      total: quotations.length,
      pendingOrders: unquotedOrders.length,
      checkedOrReported: unquotedOrders.filter(
        (o) => o.status === 'CHECKED' || o.hasInspectionReport
      ).length,
      pendingApproval,
      sent,
      unpaid,
      pendingVerify,
      paid,
    };
  }, [quotations, unquotedOrders]);

  const filteredQuotations = useMemo(() => {
    if (filterPreset === 'PENDING_ORDERS') return [];
    const kw = searchTerm.trim().toLowerCase();
    return quotations.filter((q) => {
      const payMeta = getQuotationPaymentMeta(q);
      if (filterPreset === 'PENDING_APPROVAL' && q.status !== 'PENDING_APPROVAL') return false;
      if (filterPreset === 'SENT' && q.status !== 'SENT') return false;
      if (
        filterPreset === 'UNPAID' &&
        payMeta.state !== 'UNPAID' &&
        payMeta.state !== 'PENDING_VERIFY'
      ) {
        return false;
      }
      if (filterPreset === 'PENDING_VERIFY' && payMeta.state !== 'PENDING_VERIFY') return false;
      if (filterPreset === 'PAID' && payMeta.state !== 'VERIFIED') return false;
      if (filterPreset === 'DRAFT' && q.status !== 'DRAFT') return false;
      if (
        filterPreset === 'CLOSED' &&
        q.status !== 'REJECTED' &&
        q.status !== 'CANCELLED' &&
        q.status !== 'EXPIRED'
      ) {
        return false;
      }

      if (!kw) return true;
      const haystack = [
        q.quoteCode,
        q.customerName,
        q.customerPhone || '',
        q.title || '',
        ...q.items.flatMap((i) => [i.orderCode, i.deviceName, i.serialNumber || '']),
      ]
        .join(' ')
        .toLowerCase();
      return haystack.includes(kw);
    });
  }, [quotations, filterPreset, searchTerm]);

  const filteredPendingOrders = useMemo(() => {
    const kw = searchTerm.trim().toLowerCase();
    if (!kw) return unquotedOrders;
    return unquotedOrders.filter((o) => {
      const haystack = [
        o.orderCode,
        o.deviceName,
        o.serialNumber || '',
        o.customerName || '',
        o.customerPhone || '',
        o.description || '',
        o.latestInspectionMessage || '',
      ]
        .join(' ')
        .toLowerCase();
      return haystack.includes(kw);
    });
  }, [unquotedOrders, searchTerm]);

  const selectedQuotation = useMemo(
    () =>
      filteredQuotations.find((q) => q.id === selectedId) ||
      quotations.find((q) => q.id === selectedId) ||
      null,
    [filteredQuotations, quotations, selectedId]
  );

  const selectedPendingOrder = useMemo(
    () =>
      filteredPendingOrders.find((o) => o.id === selectedPendingOrderId) ||
      filteredPendingOrders[0] ||
      null,
    [filteredPendingOrders, selectedPendingOrderId]
  );

  const openQuoteFromPendingOrder = (ord: PendingQuotationOrderResponse) => {
    if (!ord.customerId) {
      showToast?.(
        `Đơn ${ord.orderCode} chưa liên kết hồ sơ khách hàng. Vui lòng gán khách hàng ở tab Đơn hàng trước khi gửi báo giá.`
      );
      return;
    }
    setEditingQuotation(null);
    setCreateForCustomer({
      id: ord.customerId,
      name: ord.customerName || 'Khách hàng',
    });
    setPinnedOrder({
      id: ord.id,
      orderCode: ord.orderCode,
      deviceName: ord.deviceName,
      serialNumber: ord.serialNumber,
      description: ord.description,
      latestInspectionMessage: ord.latestInspectionMessage || ord.latestInspectionTitle,
    });
    setIsCreateOpen(true);
  };

  const handleSendDraft = async (quotation: QuotationResponse) => {
    setActing(true);
    const res = await sendRepairQuotation(quotation.id);
    setActing(false);
    if (res.success) {
      showToast?.(
        res.message ||
          (res.data?.status === 'PENDING_APPROVAL'
            ? `Đã gửi báo giá ${quotation.quoteCode} tới quản lý duyệt`
            : `Đã gửi báo giá ${quotation.quoteCode} tới khách hàng`)
      );
      await refreshOne(quotation.id);
    } else {
      showToast?.(res.message || 'Không thể gửi báo giá');
    }
  };

  const handleReviewApproval = async (
    quotation: QuotationResponse,
    approved: boolean,
    reason?: string
  ) => {
    if (!approved && (!reason || !reason.trim())) {
      showToast?.('Vui lòng nhập lý do từ chối duyệt báo giá');
      return;
    }
    setActing(true);
    const res = await reviewQuotationApproval(quotation.id, approved, reason?.trim());
    setActing(false);
    if (res.success) {
      showToast?.(
        res.message ||
          (approved
            ? `Đã duyệt và gửi báo giá ${quotation.quoteCode} tới khách hàng`
            : `Đã trả báo giá ${quotation.quoteCode} về nháp để nhân viên chỉnh sửa`)
      );
      setRejectingApprovalId(null);
      setApprovalRejectReason('');
      await refreshOne(quotation.id);
    } else {
      showToast?.(res.message || 'Không thể duyệt báo giá');
    }
  };

  const handleCancelQuote = async (quotation: QuotationResponse) => {
    if (!window.confirm(`Bạn có chắc muốn hủy báo giá ${quotation.quoteCode}?`)) return;
    setActing(true);
    const res = await cancelRepairQuotation(quotation.id);
    setActing(false);
    if (res.success) {
      showToast?.(`Đã hủy báo giá ${quotation.quoteCode}`);
      await refreshOne(quotation.id);
    } else {
      showToast?.(res.message || 'Không thể hủy báo giá');
    }
  };

  const handleVerifyProof = async (
    quotationId: string,
    proofId: string,
    approved: boolean,
    reason?: string
  ) => {
    if (!approved && (!reason || !reason.trim())) {
      showToast?.('Vui lòng nhập lý do từ chối chứng từ');
      return;
    }
    setActing(true);
    const res = await verifyQuotationPaymentProof(proofId, approved, reason?.trim());
    setActing(false);
    if (res.success) {
      showToast?.(approved ? 'Đã xác nhận đã nhận thanh toán' : 'Đã từ chối chứng từ thanh toán');
      setRejectingProofId(null);
      setRejectReasonInput('');
      await refreshOne(quotationId);
    } else {
      showToast?.(res.message || 'Không thể xử lý chứng từ');
    }
  };

  const isPendingOrdersMode = filterPreset === 'PENDING_ORDERS';

  return (
    <div className="orders-container">
      <div className="orders-layout">
        {/* Cột trái: Thống kê, tìm kiếm & danh sách báo giá / đơn chờ báo giá */}
        <div className="orders-list-panel">
          <div className="quotations-summary-bar">
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'ALL' ? 'active' : ''}`}
              onClick={() => setFilterPreset('ALL')}
            >
              <span className="quotation-stat-val">{summary.total}</span>
              <span className="quotation-stat-lbl">Phiếu báo giá</span>
            </button>
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'PENDING_ORDERS' ? 'active' : ''}`}
              onClick={() => {
                setFilterPreset('PENDING_ORDERS');
                if (!selectedPendingOrderId && unquotedOrders[0]) {
                  setSelectedPendingOrderId(unquotedOrders[0].id);
                }
              }}
              title="Các đơn sửa chữa đã kiểm tra / đã báo lỗi chờ áp giá"
            >
              <span className="quotation-stat-val" style={{ color: '#7c3aed' }}>
                {summary.pendingOrders}
              </span>
              <span className="quotation-stat-lbl">Đơn chờ báo giá</span>
            </button>
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'PENDING_APPROVAL' ? 'active' : ''}`}
              onClick={() => setFilterPreset('PENDING_APPROVAL')}
              title="Báo giá do nhân viên lập đang chờ Admin / Quản lý duyệt trước khi gửi khách"
            >
              <span className="quotation-stat-val" style={{ color: '#6d28d9' }}>
                {summary.pendingApproval}
              </span>
              <span className="quotation-stat-lbl">Chờ QL duyệt</span>
            </button>
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'SENT' ? 'active' : ''}`}
              onClick={() => setFilterPreset('SENT')}
            >
              <span className="quotation-stat-val" style={{ color: '#b45309' }}>{summary.sent}</span>
              <span className="quotation-stat-lbl">Chờ khách duyệt</span>
            </button>
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'PENDING_VERIFY' ? 'active' : ''}`}
              onClick={() => setFilterPreset('PENDING_VERIFY')}
            >
              <span className="quotation-stat-val" style={{ color: '#1d4ed8' }}>{summary.pendingVerify}</span>
              <span className="quotation-stat-lbl">Chờ đối soát</span>
            </button>
            <button
              type="button"
              className={`quotation-stat-btn ${filterPreset === 'PAID' ? 'active' : ''}`}
              onClick={() => setFilterPreset('PAID')}
            >
              <span className="quotation-stat-val" style={{ color: '#15803d' }}>{summary.paid}</span>
              <span className="quotation-stat-lbl">Đã nhận tiền</span>
            </button>
          </div>

          <div className="orders-filter-card">
            <div className="search-box-row">
              <div className="search-input-wrapper">
                <Search size={16} className="search-icon" />
                <input
                  type="text"
                  className="orders-search-input"
                  placeholder="Tìm mã báo giá, tên KH, SĐT, mã đơn RO, tên máy..."
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                />
              </div>
              {canManage && (
                <button
                  type="button"
                  className="quotation-create-btn"
                  onClick={() => {
                    setEditingQuotation(null);
                    setPinnedOrder(undefined);
                    setCreateForCustomer(null);
                    setIsCreateOpen(true);
                  }}
                >
                  <Plus size={15} />
                  Tạo báo giá
                </button>
              )}
            </div>

            <div className="quotation-toolbar-row" style={{ flexWrap: 'wrap', gap: 6 }}>
              <select
                value={filterPreset}
                onChange={(e) => setFilterPreset(e.target.value as FilterPreset)}
                aria-label="Lọc trạng thái báo giá"
              >
                <option value="ALL">Tất cả phiếu báo giá ({totalElements})</option>
                <option value="PENDING_ORDERS">
                  Đơn đã kiểm tra / báo lỗi chờ lập giá ({summary.pendingOrders})
                </option>
                <option value="PENDING_APPROVAL">
                  Chờ quản lý duyệt ({summary.pendingApproval})
                </option>
                <option value="SENT">Chờ khách duyệt ({summary.sent})</option>
                <option value="UNPAID">Đã duyệt - Chưa xác nhận thanh toán ({summary.unpaid})</option>
                <option value="PENDING_VERIFY">Có chứng từ chờ đối soát ({summary.pendingVerify})</option>
                <option value="PAID">Đã xác nhận thanh toán ({summary.paid})</option>
                <option value="DRAFT">Bản nháp (DRAFT)</option>
                <option value="CLOSED">Từ chối / Đã hủy / Hết hạn</option>
              </select>

              <div style={{ display: 'inline-flex', gap: 6 }}>
                {canConfigureCatalog && (
                  <button
                    type="button"
                    className="quotation-btn-sm"
                    onClick={() => setIsCatalogOpen(true)}
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                    title="Thiết lập bảng giá chuẩn cho lỗi kỹ thuật & gói bảo hành"
                  >
                    <Settings size={13} />
                    Bảng giá sửa chữa
                  </button>
                )}
                <button
                  type="button"
                  className="quotation-btn-sm"
                  onClick={() => void fetchQuotationsAndOrders()}
                  disabled={loading}
                  style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}
                >
                  <RefreshCw size={13} className={loading ? 'spin' : ''} />
                  Tải lại
                </button>
              </div>
            </div>
          </div>

          <div className="quotations-list-scroll">
            {loading ? (
              <div className="quotation-picker-empty">Đang tải dữ liệu báo giá &amp; đơn hàng...</div>
            ) : isPendingOrdersMode ? (
              filteredPendingOrders.length === 0 ? (
                <div className="quotation-picker-empty">
                  Không có đơn sửa chữa nào đang chờ lập báo giá.
                </div>
              ) : (
                filteredPendingOrders.map((ord) => {
                  const isSelected = selectedPendingOrder?.id === ord.id;
                  const sameCustomerCount = ord.customerId
                    ? unquotedOrders.filter((x) => x.customerId === ord.customerId).length
                    : 1;
                  const inspectionPreview =
                    ord.latestInspectionMessage || ord.latestInspectionTitle || ord.description;
                  return (
                    <button
                      key={ord.id}
                      type="button"
                      className={`quotation-list-card ${isSelected ? 'selected' : ''}`}
                      onClick={() => setSelectedPendingOrderId(ord.id)}
                    >
                      <div className="quotation-list-top">
                        <div className="quotation-badges-row">
                          <span className="quotation-code-pill">{ord.orderCode}</span>
                          {sameCustomerCount > 1 && (
                            <span style={{ fontSize: '0.72rem', fontWeight: 700, color: '#7c3aed' }}>
                              Cùng KH ({sameCustomerCount} máy)
                            </span>
                          )}
                        </div>
                        <span
                          className={`quotation-status-pill ${
                            ord.status === 'CHECKED' ? 'approved' : 'sent'
                          }`}
                        >
                          {ord.statusLabel}
                        </span>
                      </div>

                      <div className="quotation-list-customer">
                        {ord.deviceName} — <span style={{ fontWeight: 500 }}>{ord.customerName || 'Chưa gán KH'}</span>
                      </div>
                      <div className="quotation-list-sub">
                        <span>{ord.customerPhone || 'Chưa có SĐT'}</span>
                        {ord.serialNumber && (
                          <>
                            <span>•</span>
                            <span>S/N: {ord.serialNumber}</span>
                          </>
                        )}
                      </div>

                      {inspectionPreview && (
                        <div
                          style={{
                            marginTop: 6,
                            padding: '5px 8px',
                            borderRadius: 6,
                            background: '#f8fafc',
                            border: '1px solid #e2e8f0',
                            fontSize: '0.75rem',
                            color: '#334155',
                            textAlign: 'left',
                          }}
                        >
                          <strong>Lỗi đã ghi nhận:</strong> {inspectionPreview}
                        </div>
                      )}
                    </button>
                  );
                })
              )
            ) : filteredQuotations.length === 0 ? (
              <div className="quotation-picker-empty">
                <div>Không có phiếu báo giá nào khớp bộ lọc hiện tại.</div>
                {unquotedOrders.length > 0 && (
                  <button
                    type="button"
                    className="quotation-btn-sm primary"
                    style={{ marginTop: 10 }}
                    onClick={() => setFilterPreset('PENDING_ORDERS')}
                  >
                    Xem {unquotedOrders.length} đơn đã tiếp nhận / báo lỗi chờ lập giá
                  </button>
                )}
              </div>
            ) : (
              filteredQuotations.map((q) => {
                const payMeta = getQuotationPaymentMeta(q);
                const isSelected = selectedQuotation?.id === q.id;
                return (
                  <button
                    key={q.id}
                    type="button"
                    className={`quotation-list-card ${isSelected ? 'selected' : ''}`}
                    onClick={() => {
                      setSelectedId(q.id);
                      setRejectingProofId(null);
                      setRejectReasonInput('');
                      setRejectingApprovalId(null);
                      setApprovalRejectReason('');
                    }}
                  >
                    <div className="quotation-list-top">
                      <div className="quotation-badges-row">
                        <span className="quotation-code-pill">{q.quoteCode}</span>
                        {q.itemCount > 1 && (
                          <span style={{ fontSize: '0.73rem', fontWeight: 700, color: '#25437a' }}>
                            Gộp {q.itemCount} máy
                          </span>
                        )}
                      </div>
                      <div className="quotation-badges-row">
                        <span className={`quotation-status-pill ${getQuotationStatusClass(q.status)}`}>
                          {q.statusLabel}
                        </span>
                        {payMeta.state !== 'NOT_APPLICABLE' && (
                          <span className={`quotation-status-pill ${payMeta.pillClass}`}>
                            {payMeta.label}
                          </span>
                        )}
                      </div>
                    </div>

                    <div className="quotation-list-customer">{q.customerName}</div>
                    <div className="quotation-list-sub">
                      <span>{q.customerPhone || 'Không có SĐT'}</span>
                      <span>•</span>
                      <span>Tạo lúc {formatQuoteDateTime(q.createdAt)}</span>
                    </div>

                    <div className="quotation-list-orders">
                      {q.items.map((item) => (
                        <span key={item.id} className="quotation-order-tag">
                          {item.orderCode} · {item.deviceName}
                        </span>
                      ))}
                    </div>

                    <div className="quotation-list-footer">
                      <span>
                        Dự kiến: <strong>{formatVnd(q.totalEstimatedAmount)}</strong>
                      </span>
                      {(q.status === 'APPROVED' || q.status === 'PARTIAL_APPROVED') && (
                        <span style={{ color: '#15803d', fontWeight: 600 }}>
                          Khách chốt: {formatVnd(q.totalApprovedAmount)}
                        </span>
                      )}
                    </div>
                  </button>
                );
              })
            )}
          </div>
        </div>

        {/* Cột phải: Chi tiết đơn chờ báo giá HOẶC Chi tiết phiếu báo giá */}
        <div className="quotation-detail-panel">
          {isPendingOrdersMode ? (
            !selectedPendingOrder ? (
              <div className="quotation-picker-empty" style={{ margin: 'auto' }}>
                <ClipboardCheck size={32} style={{ color: '#94a3b8', marginBottom: 8 }} />
                <div>Chọn một đơn sửa chữa bên trái để xem thông tin lỗi đã báo và tổng hợp báo giá.</div>
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div className="quotation-detail-header">
                  <div>
                    <div className="quotation-badges-row">
                      <span className="quotation-code-pill">{selectedPendingOrder.orderCode}</span>
                      <span
                        className={`quotation-status-pill ${
                          selectedPendingOrder.status === 'CHECKED' ? 'approved' : 'sent'
                        }`}
                      >
                        {selectedPendingOrder.statusLabel}
                      </span>
                      {selectedPendingOrder.hasInspectionReport && (
                        <span className="quotation-status-pill approved">Đã có kết quả kiểm tra</span>
                      )}
                    </div>
                    <h3 style={{ margin: '8px 0 4px', fontSize: '1.08rem', color: '#0f172a' }}>
                      {selectedPendingOrder.deviceName}
                      {selectedPendingOrder.serialNumber
                        ? ` (S/N: ${selectedPendingOrder.serialNumber})`
                        : ''}
                    </h3>
                    <div className="quotation-list-sub">
                      <User size={13} />
                      <strong>{selectedPendingOrder.customerName || 'Chưa liên kết hồ sơ KH'}</strong>
                      {selectedPendingOrder.customerPhone && (
                        <span>• {selectedPendingOrder.customerPhone}</span>
                      )}
                      {selectedPendingOrder.receivedAt && (
                        <span>• Tiếp nhận: {formatQuoteDateTime(selectedPendingOrder.receivedAt)}</span>
                      )}
                    </div>
                  </div>

                  {canManage && (
                    <button
                      type="button"
                      className="quotation-create-btn"
                      onClick={() => openQuoteFromPendingOrder(selectedPendingOrder)}
                    >
                      <Plus size={15} />
                      Áp giá &amp; Lập báo giá cho đơn này
                    </button>
                  )}
                </div>

                {!selectedPendingOrder.customerId && (
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 8,
                      padding: '10px 12px',
                      borderRadius: 10,
                      background: '#fffbeb',
                      border: '1px solid #fde68a',
                      fontSize: '0.82rem',
                      color: '#92400e',
                    }}
                  >
                    <AlertTriangle size={16} />
                    <span>
                      Đơn sửa chữa này chưa được liên kết vào hồ sơ khách hàng chuẩn. Vui lòng liên kết khách hàng tại mục <strong>Đơn hàng</strong> để gửi báo giá trực tuyến.
                    </span>
                  </div>
                )}

                <div className="quotation-device-detail-card">
                  <h4 style={{ margin: '0 0 8px', fontSize: '0.9rem', color: '#0f172a' }}>
                    Thông tin kiểm tra kỹ thuật &amp; tình trạng lỗi đã báo
                  </h4>
                  <div style={{ fontSize: '0.84rem', color: '#334155', lineHeight: 1.55 }}>
                    <div style={{ marginBottom: 8 }}>
                      <strong>Mô tả tình trạng trên đơn:</strong>{' '}
                      {selectedPendingOrder.description || (
                        <span style={{ color: '#94a3b8' }}>Chưa ghi mô tả trên đơn</span>
                      )}
                    </div>
                    {selectedPendingOrder.latestInspectionMessage && (
                      <div
                        style={{
                          padding: '10px 12px',
                          borderRadius: 8,
                          background: '#eff6ff',
                          border: '1px solid #bfdbfe',
                          color: '#1e3a8a',
                        }}
                      >
                        <div style={{ fontWeight: 700, marginBottom: 4 }}>
                          Bản tin kỹ thuật đã báo cho khách
                          {selectedPendingOrder.latestInspectionAt
                            ? ` (${formatQuoteDateTime(selectedPendingOrder.latestInspectionAt)})`
                            : ''}:
                        </div>
                        <div>{selectedPendingOrder.latestInspectionMessage}</div>
                      </div>
                    )}
                  </div>
                </div>
              </div>
            )
          ) : !selectedQuotation ? (
            <div className="quotation-picker-empty" style={{ margin: 'auto' }}>
              <FileText size={32} style={{ color: '#94a3b8', marginBottom: 8 }} />
              <div>Chọn một phiếu báo giá bên trái để xem chi tiết, chỉnh sửa giá và đối soát thanh toán.</div>
            </div>
          ) : (
            (() => {
              const payMeta = getQuotationPaymentMeta(selectedQuotation);
              return (
                <>
                  <div className="quotation-detail-header">
                    <div>
                      <div className="quotation-badges-row">
                        <span className="quotation-code-pill">{selectedQuotation.quoteCode}</span>
                        <span className={`quotation-status-pill ${getQuotationStatusClass(selectedQuotation.status)}`}>
                          {selectedQuotation.statusLabel}
                        </span>
                        <span className={`quotation-status-pill ${payMeta.pillClass}`}>
                          {payMeta.label}
                        </span>
                      </div>
                      <h3 style={{ margin: '8px 0 4px', fontSize: '1.05rem', color: '#0f172a' }}>
                        {selectedQuotation.title || `Báo giá sửa chữa (${selectedQuotation.itemCount} thiết bị)`}
                      </h3>
                      <div className="quotation-list-sub">
                        <User size={13} />
                        <strong>{selectedQuotation.customerName}</strong>
                        <span>• {selectedQuotation.customerPhone || 'Chưa có SĐT'}</span>
                      </div>
                      <div className="quotation-list-sub" style={{ marginTop: 4 }}>
                        <span>Tạo: {formatQuoteDateTime(selectedQuotation.createdAt)}</span>
                        {selectedQuotation.sentAt && (
                          <span>• Gửi: {formatQuoteDateTime(selectedQuotation.sentAt)}</span>
                        )}
                        {selectedQuotation.respondedAt && (
                          <span>• Phản hồi: {formatQuoteDateTime(selectedQuotation.respondedAt)}</span>
                        )}
                      </div>
                    </div>

                    {canManage && (
                      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                        {selectedQuotation.status !== 'CANCELLED' && (
                          <button
                            type="button"
                            className="quotation-btn-sm"
                            disabled={acting}
                            onClick={() => {
                              setEditingQuotation(selectedQuotation);
                              setPinnedOrder(undefined);
                              setIsCreateOpen(true);
                            }}
                          >
                            <Edit2 size={13} style={{ display: 'inline', marginRight: 4 }} />
                            Chỉnh sửa báo giá / Giá tiền
                          </button>
                        )}
                        {selectedQuotation.status === 'DRAFT' && (
                          <button
                            type="button"
                            className="quotation-btn-sm primary"
                            disabled={acting}
                            onClick={() => void handleSendDraft(selectedQuotation)}
                          >
                            <Send size={13} style={{ display: 'inline', marginRight: 4 }} />
                            {canApproveQuotations ? 'Gửi khách hàng' : 'Gửi quản lý duyệt'}
                          </button>
                        )}
                        {(selectedQuotation.status === 'DRAFT' ||
                          selectedQuotation.status === 'PENDING_APPROVAL' ||
                          selectedQuotation.status === 'SENT') && (
                          <button
                            type="button"
                            className="quotation-btn-sm danger"
                            disabled={acting}
                            onClick={() => void handleCancelQuote(selectedQuotation)}
                          >
                            Hủy báo giá
                          </button>
                        )}
                        <button
                          type="button"
                          className="quotation-btn-sm"
                          onClick={() => {
                            setEditingQuotation(null);
                            setPinnedOrder(undefined);
                            setCreateForCustomer({
                              id: selectedQuotation.customerId,
                              name: selectedQuotation.customerName,
                            });
                            setIsCreateOpen(true);
                          }}
                        >
                          + Tạo phiếu mới cho KH này
                        </button>
                      </div>
                    )}
                  </div>

                  {selectedQuotation.status === 'PENDING_APPROVAL' && (
                    <div
                      style={{
                        background: '#f5f3ff',
                        border: '1px solid #c4b5fd',
                        borderRadius: 12,
                        padding: '12px 14px',
                        display: 'flex',
                        flexDirection: 'column',
                        gap: 10,
                      }}
                    >
                      <div style={{ fontSize: '0.84rem', color: '#4c1d95', lineHeight: 1.45 }}>
                        <strong>Phiếu báo giá đang chờ Admin / Quản lý phê duyệt</strong> trước khi gửi tới khách hàng.
                        {selectedQuotation.submittedByName && (
                          <> Người lập: <strong>{selectedQuotation.submittedByName}</strong></>
                        )}
                        {selectedQuotation.submittedForApprovalAt && (
                          <> • Gửi duyệt lúc {formatQuoteDateTime(selectedQuotation.submittedForApprovalAt)}</>
                        )}
                      </div>

                      {canApproveQuotations ? (
                        rejectingApprovalId === selectedQuotation.id ? (
                          <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
                            <input
                              type="text"
                              placeholder="Nhập lý do từ chối / yêu cầu nhân viên chỉnh sửa..."
                              value={approvalRejectReason}
                              onChange={(e) => setApprovalRejectReason(e.target.value)}
                              style={{
                                flex: 1,
                                minWidth: 240,
                                padding: '7px 10px',
                                borderRadius: 8,
                                border: '1px solid #cbd5e1',
                                fontSize: '0.82rem',
                                background: '#ffffff',
                              }}
                            />
                            <button
                              type="button"
                              className="quotation-btn-sm danger"
                              disabled={acting}
                              onClick={() =>
                                void handleReviewApproval(
                                  selectedQuotation,
                                  false,
                                  approvalRejectReason
                                )
                              }
                            >
                              Xác nhận yêu cầu sửa
                            </button>
                            <button
                              type="button"
                              className="quotation-btn-sm"
                              onClick={() => {
                                setRejectingApprovalId(null);
                                setApprovalRejectReason('');
                              }}
                            >
                              Hủy
                            </button>
                          </div>
                        ) : (
                          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
                            <button
                              type="button"
                              className="quotation-btn-sm primary"
                              disabled={acting}
                              onClick={() => void handleReviewApproval(selectedQuotation, true)}
                            >
                              <CheckCircle2 size={14} style={{ display: 'inline', marginRight: 5 }} />
                              Chấp nhận &amp; Gửi khách hàng
                            </button>
                            <button
                              type="button"
                              className="quotation-btn-sm danger"
                              disabled={acting}
                              onClick={() => {
                                setRejectingApprovalId(selectedQuotation.id);
                                setApprovalRejectReason('');
                              }}
                            >
                              <XCircle size={14} style={{ display: 'inline', marginRight: 5 }} />
                              Từ chối / Yêu cầu chỉnh sửa
                            </button>
                          </div>
                        )
                      ) : (
                        <div style={{ fontSize: '0.78rem', color: '#6d28d9' }}>
                          Bạn có thể tiếp tục chỉnh sửa báo giá trong lúc chờ quản lý xem xét. Sau khi quản lý chấp nhận, báo giá sẽ tự động gửi tới khách hàng.
                        </div>
                      )}
                    </div>
                  )}

                  {selectedQuotation.status === 'DRAFT' && selectedQuotation.adminRejectionReason && (
                    <div
                      style={{
                        background: '#fef2f2',
                        border: '1px solid #fecaca',
                        borderRadius: 10,
                        padding: '10px 12px',
                        fontSize: '0.82rem',
                        color: '#991b1b',
                      }}
                    >
                      <strong>
                        Quản lý yêu cầu chỉnh sửa
                        {selectedQuotation.approvedByName ? ` (${selectedQuotation.approvedByName})` : ''}:
                      </strong>{' '}
                      {selectedQuotation.adminRejectionReason}
                    </div>
                  )}

                  {selectedQuotation.note && (
                    <div
                      style={{
                        background: '#f8fafc',
                        border: '1px solid #e2e8f0',
                        borderRadius: 10,
                        padding: '10px 12px',
                        fontSize: '0.82rem',
                        color: '#334155',
                      }}
                    >
                      <strong>Ghi chú gửi khách:</strong> {selectedQuotation.note}
                    </div>
                  )}

                  <div className="quotation-finance-grid">
                    <div className="quotation-finance-card">
                      <div className="quotation-finance-label">Tổng chi phí dự kiến</div>
                      <div className="quotation-finance-value">
                        {formatVnd(selectedQuotation.totalEstimatedAmount)}
                      </div>
                    </div>
                    <div className="quotation-finance-card">
                      <div className="quotation-finance-label">
                        Tổng khách chốt ({selectedQuotation.approvedItemCount}/{selectedQuotation.itemCount} máy)
                      </div>
                      <div className="quotation-finance-value" style={{ color: '#15803d' }}>
                        {formatVnd(selectedQuotation.totalApprovedAmount)}
                      </div>
                    </div>
                    <div className="quotation-finance-card">
                      <div className="quotation-finance-label">Chứng từ thanh toán</div>
                      <div className="quotation-finance-value" style={{ fontSize: '0.9rem' }}>
                        {payMeta.label} ({selectedQuotation.paymentProofs.length})
                      </div>
                    </div>
                  </div>

                  {/* Chi tiết từng thiết bị / đơn sửa chữa */}
                  <div>
                    <h4 style={{ margin: '0 0 10px', fontSize: '0.9rem', color: '#0f172a' }}>
                      Chi tiết thiết bị &amp; Đơn hàng gốc ({selectedQuotation.items.length})
                    </h4>
                    <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
                      {selectedQuotation.items.map((item) => (
                        <div key={item.id} className="quotation-device-detail-card">
                          <div className="quotation-device-detail-head">
                            <div>
                              <div style={{ fontWeight: 700, color: '#0f172a', fontSize: '0.9rem' }}>
                                {item.orderCode} · {item.deviceName}
                              </div>
                              <div style={{ fontSize: '0.77rem', color: '#64748b', marginTop: 2 }}>
                                {item.deviceType ? `Loại: ${item.deviceType} • ` : ''}
                                S/N: {item.serialNumber || 'Chưa cập nhật'}
                                {item.orderStatusLabel ? ` • Trạng thái đơn: ${item.orderStatusLabel}` : ''}
                              </div>
                            </div>
                            <span
                              className={`quotation-status-pill ${
                                item.decision === 'APPROVED'
                                  ? 'approved'
                                  : item.decision === 'REJECTED'
                                  ? 'rejected'
                                  : 'sent'
                              }`}
                            >
                              {item.decisionLabel}
                            </span>
                          </div>

                          {(item.orderDescription || item.latestInspectionNote) && (
                            <div
                              style={{
                                margin: '8px 0',
                                padding: '6px 10px',
                                borderRadius: 8,
                                background: '#f8fafc',
                                border: '1px solid #e2e8f0',
                                fontSize: '0.76rem',
                                color: '#475569',
                              }}
                            >
                              <strong>Thông tin kiểm tra từ đơn hàng:</strong>{' '}
                              {item.latestInspectionNote || item.orderDescription}
                            </div>
                          )}

                          {item.diagnosedErrors && item.diagnosedErrors.length > 0 && (
                            <div className="quotation-error-chips">
                              {item.diagnosedErrors.map((err, idx) => (
                                <span key={`${err.label}-${idx}`} className="quotation-error-chip">
                                  {err.label}
                                  {err.unitPrice !== undefined && err.unitPrice !== null && err.unitPrice > 0
                                    ? ` (${formatVnd(err.amount ?? err.unitPrice)})`
                                    : ''}
                                </span>
                              ))}
                            </div>
                          )}

                          <table className="quotation-line-table">
                            <thead>
                              <tr>
                                <th>Hạng mục sửa chữa</th>
                                <th className="num">SL</th>
                                <th className="num">Đơn giá</th>
                                <th className="num">Thành tiền</th>
                              </tr>
                            </thead>
                            <tbody>
                              {item.lineItems.map((line) => (
                                <tr key={line.id}>
                                  <td>{line.description}</td>
                                  <td className="num">{line.quantity}</td>
                                  <td className="num">{formatVnd(line.unitPrice)}</td>
                                  <td className="num">
                                    <strong>{formatVnd(line.amount)}</strong>
                                  </td>
                                </tr>
                              ))}
                            </tbody>
                          </table>

                          <div
                            style={{
                              marginTop: 8,
                              display: 'flex',
                              justifyContent: 'space-between',
                              alignItems: 'center',
                              flexWrap: 'wrap',
                              gap: 8,
                              fontSize: '0.8rem',
                              color: '#334155',
                            }}
                          >
                            <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
                              <ShieldCheck size={14} />
                              {item.selectedWarrantyLabel
                                ? `Đã chọn: ${item.selectedWarrantyLabel} (+${formatVnd(item.warrantyFee)})`
                                : `Tùy chọn BH: ${item.warrantyOptions.map((w) => w.label).join(' / ') || 'Tiêu chuẩn'}`}
                            </span>
                            <span>
                              {(item.discountAmount ?? 0) > 0 && (
                                <span style={{ color: '#059669', marginRight: 10 }}>
                                  Giảm giá: -{formatVnd(item.discountAmount!)}
                                </span>
                              )}
                              Thành tiền máy:{' '}
                              <strong style={{ color: '#25437a' }}>{formatVnd(item.finalAmount)}</strong>
                            </span>
                          </div>

                          {item.rejectReason && (
                            <div style={{ marginTop: 6, fontSize: '0.78rem', color: '#b91c1c' }}>
                              Lý do khách từ chối: {item.rejectReason}
                            </div>
                          )}
                        </div>
                      ))}
                    </div>
                  </div>

                  {/* Thông tin tài khoản nhận thanh toán VietQR (chỉ hiện khi có cấu hình ngân hàng) */}
                  {selectedQuotation.bankInfo &&
                    Boolean(
                      selectedQuotation.bankInfo.bankAccountNumber?.trim() ||
                        selectedQuotation.bankInfo.bankName?.trim() ||
                        selectedQuotation.bankInfo.bankAccountHolder?.trim()
                    ) && (
                      <div className="quotation-bank-box">
                        <div style={{ display: 'flex', alignItems: 'center', gap: 6, fontWeight: 700 }}>
                          <Landmark size={15} />
                          Thông tin chuyển khoản VietQR trên phiếu báo giá
                        </div>
                        <div className="quotation-bank-grid">
                          {selectedQuotation.bankInfo.bankName?.trim() && (
                            <div>
                              Ngân hàng: <strong>{selectedQuotation.bankInfo.bankName}</strong>
                              {selectedQuotation.bankInfo.bankBin?.trim()
                                ? ` (${selectedQuotation.bankInfo.bankBin})`
                                : ''}
                            </div>
                          )}
                          {selectedQuotation.bankInfo.bankAccountNumber?.trim() && (
                            <div>
                              Số TK: <code>{selectedQuotation.bankInfo.bankAccountNumber}</code>
                            </div>
                          )}
                          {selectedQuotation.bankInfo.bankAccountHolder?.trim() && (
                            <div>
                              Chủ TK: <strong>{selectedQuotation.bankInfo.bankAccountHolder}</strong>
                            </div>
                          )}
                          {selectedQuotation.bankInfo.transferContent?.trim() && (
                            <div>
                              Nội dung CK: <code>{selectedQuotation.bankInfo.transferContent}</code>
                            </div>
                          )}
                        </div>
                      </div>
                    )}

                  {/* Chứng từ thanh toán & Đối soát */}
                  <div className="quotation-proof-box" style={{ marginTop: 0 }}>
                    <div style={{ fontSize: '0.85rem', fontWeight: 700, color: '#0f172a', marginBottom: 6 }}>
                      Chứng từ thanh toán khách gửi ({selectedQuotation.paymentProofs.length})
                    </div>
                    {selectedQuotation.paymentProofs.length === 0 ? (
                      <div style={{ fontSize: '0.8rem', color: '#64748b' }}>
                        Khách hàng chưa tải lên chứng từ chuyển khoản nào cho báo giá này (Không bắt buộc nếu thanh toán trực tiếp / trả sau).
                      </div>
                    ) : (
                      selectedQuotation.paymentProofs.map((proof) => (
                        <div
                          key={proof.id}
                          style={{
                            borderTop: '1px solid #f1f5f9',
                            paddingTop: 10,
                            marginTop: 8,
                            fontSize: '0.8rem',
                          }}
                        >
                          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 8 }}>
                            <div>
                              <strong>{formatVnd(proof.amount)}</strong> • Nội dung:{' '}
                              <code>{proof.transferContent}</code> • Gửi lúc{' '}
                              {formatQuoteDateTime(proof.createdAt)}
                            </div>
                            <span
                              className={`quotation-status-pill ${
                                proof.status === 'VERIFIED'
                                  ? 'approved'
                                  : proof.status === 'REJECTED'
                                  ? 'rejected'
                                  : 'sent'
                              }`}
                            >
                              {proof.statusLabel}
                            </span>
                          </div>

                          {proof.note && (
                            <div style={{ color: '#475569', marginTop: 4 }}>Ghi chú KH: {proof.note}</div>
                          )}

                          <div style={{ marginTop: 6, display: 'flex', alignItems: 'center', gap: 12 }}>
                            <a
                              href={proof.proofFileUrl}
                              target="_blank"
                              rel="noreferrer"
                              style={{ color: '#2563eb', fontWeight: 600, display: 'inline-flex', alignItems: 'center', gap: 4 }}
                            >
                              <ExternalLink size={13} />
                              Mở xem chứng từ ({proof.proofFileName || 'Tệp đính kèm'})
                            </a>
                          </div>

                          {proof.rejectionReason && (
                            <div style={{ color: '#b91c1c', marginTop: 4 }}>
                              Lý do từ chối: {proof.rejectionReason}
                            </div>
                          )}

                          {canManage && proof.status === 'PENDING_VERIFY' && (
                            <div style={{ marginTop: 8 }}>
                              {rejectingProofId === proof.id ? (
                                <div style={{ display: 'flex', gap: 6, alignItems: 'center', flexWrap: 'wrap' }}>
                                  <input
                                    type="text"
                                    placeholder="Nhập lý do từ chối chứng từ..."
                                    value={rejectReasonInput}
                                    onChange={(e) => setRejectReasonInput(e.target.value)}
                                    style={{
                                      flex: 1,
                                      minWidth: 220,
                                      padding: '6px 10px',
                                      borderRadius: 8,
                                      border: '1px solid #cbd5e1',
                                      fontSize: '0.8rem',
                                    }}
                                  />
                                  <button
                                    type="button"
                                    className="quotation-btn-sm danger"
                                    disabled={acting}
                                    onClick={() =>
                                      void handleVerifyProof(
                                        selectedQuotation.id,
                                        proof.id,
                                        false,
                                        rejectReasonInput
                                      )
                                    }
                                  >
                                    Xác nhận từ chối
                                  </button>
                                  <button
                                    type="button"
                                    className="quotation-btn-sm"
                                    onClick={() => {
                                      setRejectingProofId(null);
                                      setRejectReasonInput('');
                                    }}
                                  >
                                    Hủy
                                  </button>
                                </div>
                              ) : (
                                <div className="quotation-proof-actions">
                                  <button
                                    type="button"
                                    className="quotation-btn-sm primary"
                                    disabled={acting}
                                    onClick={() =>
                                      void handleVerifyProof(selectedQuotation.id, proof.id, true)
                                    }
                                  >
                                    <CheckCircle2 size={13} style={{ display: 'inline', marginRight: 4 }} />
                                    Xác nhận đã nhận tiền
                                  </button>
                                  <button
                                    type="button"
                                    className="quotation-btn-sm danger"
                                    disabled={acting}
                                    onClick={() => {
                                      setRejectingProofId(proof.id);
                                      setRejectReasonInput('');
                                    }}
                                  >
                                    <XCircle size={13} style={{ display: 'inline', marginRight: 4 }} />
                                    Từ chối chứng từ
                                  </button>
                                </div>
                              )}
                            </div>
                          )}
                        </div>
                      ))
                    )}
                  </div>
                </>
              );
            })()
          )}
        </div>
      </div>

      <CreateQuotationModal
        isOpen={isCreateOpen}
        onClose={() => {
          setIsCreateOpen(false);
          setEditingQuotation(null);
          setPinnedOrder(undefined);
        }}
        initialCustomerId={createForCustomer?.id || null}
        initialCustomerName={createForCustomer?.name || null}
        pinnedOrder={pinnedOrder}
        editingQuotation={editingQuotation}
        isManagerOrAbove={canApproveQuotations}
        onCreated={(saved, sentNow) => {
          showToast?.(
            saved.status === 'PENDING_APPROVAL'
              ? `Đã lưu báo giá ${saved.quoteCode} và gửi Admin / Quản lý phê duyệt`
              : editingQuotation
              ? `Đã cập nhật báo giá ${saved.quoteCode}`
              : sentNow
              ? `Đã tạo và gửi báo giá ${saved.quoteCode} (${saved.itemCount} máy)`
              : `Đã lưu nháp báo giá ${saved.quoteCode}`
          );
          setIsCreateOpen(false);
          setEditingQuotation(null);
          setPinnedOrder(undefined);
          setSelectedId(saved.id);
          setFilterPreset('ALL');
          void fetchQuotationsAndOrders(true);
        }}
      />

      <RepairPricingCatalogModal
        isOpen={isCatalogOpen}
        onClose={() => setIsCatalogOpen(false)}
        showToast={showToast}
      />
    </div>
  );
};
