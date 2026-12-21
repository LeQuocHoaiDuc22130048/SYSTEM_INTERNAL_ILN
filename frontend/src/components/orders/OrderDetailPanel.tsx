import { usePermissionCheck } from '../../utils/permissionContext';
import React, { useState, useEffect } from 'react';
import {
  Edit2,
  Trash2,
  UserPlus,
  Paperclip,
  X,
  Play,
  FileText,
  User,
  AlertTriangle,
  CheckCircle2,
  Link2,
  RefreshCw,
  Zap,
  Clock,
  Check,
} from '@/components/icons';
import { isOrderAwaitingCustomerConfirmation, type RepairOrder, type TimelineEvent } from '../../types/orders';
import type { RepairWorkflowStep } from '../../types/workflow';
import type { UserInfo } from '../../mockData';
import type { Customer } from '../../types/customer';
import type { InverterTransferRequest } from '../../types/warehouse';
import { hasPermission } from '../../utils/permissions';
import { getAuthHeaders, getJsonAuthHeaders } from '../../utils/auth';
import { getCustomers, linkRepairOrderCustomer } from '../../utils/customerApi';
import { isVideoMediaItem } from '../../utils/statusMediaUtils';
import { OrderCustomerPublishSection } from './OrderCustomerPublishSection';
import { OrderQuotationSection } from './OrderQuotationSection';
import { OrderInverterQrCard } from './OrderInverterQrCard';
import { InverterTransferRequestModal } from './InverterTransferRequestModal';

interface OrderDetailPanelProps {
  selectedOrder: RepairOrder;
  isManager: boolean;
  currentUser?: UserInfo | null;
  openEditModal: (order: RepairOrder) => void;
  handleDeleteOrder: () => void;
  getStatusMeta: (statusOrOrder: string | RepairOrder) => { label: string; color: string; hexColor?: string };
  setNewStatus: (status: string) => void;
  setIsStatusModalOpen: (val: boolean) => void;
  onOpenStatusModal?: () => void;
  workflowSteps?: RepairWorkflowStep[];
  openAssignModal: () => void;
  handleUploadMedia: (e: React.ChangeEvent<HTMLInputElement>) => void;
  uploadingMedia: boolean;
  handleOpenMediaPreview: (index: number) => void;
  handleDeleteMedia: (mediaId: string) => void;
  loadingTimeline: boolean;
  timeline: TimelineEvent[];
  handleCancelOrder?: () => void;
  onClose?: () => void;
  onRefreshOrder?: () => void;
  showToast?: (msg: string) => void;
}

export const OrderDetailPanel: React.FC<OrderDetailPanelProps> = ({
  selectedOrder,
  currentUser,
  openEditModal,
  handleDeleteOrder,
  getStatusMeta,
  setNewStatus,
  setIsStatusModalOpen,
  onOpenStatusModal,
  workflowSteps = [],
  openAssignModal,
  handleUploadMedia,
  uploadingMedia,
  handleOpenMediaPreview,
  handleDeleteMedia,
  loadingTimeline,
  timeline,
  handleCancelOrder,
  onClose,
  onRefreshOrder,
  showToast,
}) => {
  const canAction = usePermissionCheck();
  const statusMeta = getStatusMeta(selectedOrder);
  const canViewCustomers = hasPermission(currentUser ?? null, 'CUSTOMER_VIEW');
  const canManageCustomers = canViewCustomers && hasPermission(currentUser ?? null, 'CUSTOMER_MANAGE');

  const mainSteps = React.useMemo(
    () => workflowSteps.filter((s) => s.stepType !== 'TERMINAL'),
    [workflowSteps]
  );

  const isTerminalOrder =
    selectedOrder.workflowStepType === 'TERMINAL' ||
    selectedOrder.status === 'CANCELLED' ||
    selectedOrder.status === 'RETURNED';

  const currentMainStepIndex = React.useMemo(() => {
    if (isTerminalOrder || mainSteps.length === 0) return -1;
    if (selectedOrder.workflowStepId) {
      const idxById = mainSteps.findIndex((s) => s.id === selectedOrder.workflowStepId);
      if (idxById >= 0) return idxById;
    }
    const normalized =
      selectedOrder.status === 'WAITING_FOR_CHECK'
        ? 'PENDING'
        : selectedOrder.status === 'CHECKED'
          ? 'CHECKING'
          : selectedOrder.status;
    return mainSteps.findIndex((s) => s.mappedStatus === normalized);
  }, [isTerminalOrder, mainSteps, selectedOrder.workflowStepId, selectedOrder.status]);

  // Customer linking modal state
  const [isLinkModalOpen, setIsLinkModalOpen] = useState(false);
  const [searchCustKeyword, setSearchCustKeyword] = useState('');
  const [custSearchResults, setCustSearchResults] = useState<Customer[]>([]);
  const [searchingCust, setSearchingCust] = useState(false);
  const [targetCustomer, setTargetCustomer] = useState<Customer | null>(null);
  const [linkReason, setLinkReason] = useState('');
  const [linking, setLinking] = useState(false);
  const [linkError, setLinkError] = useState('');

  // Transfer to Inverter Warehouse state
  const [transferReq, setTransferReq] = useState<InverterTransferRequest | null>(null);
  const [loadingTransfer, setLoadingTransfer] = useState(false);
  const [isTransferModalOpen, setIsTransferModalOpen] = useState(false);
  const [reviewingTransfer, setReviewingTransfer] = useState(false);

  const isAdminUser = ['SUPER_ADMIN', 'ADMIN'].includes((currentUser?.role || '').toUpperCase());

  const fetchTransferStatus = React.useCallback(async () => {
    setLoadingTransfer(true);
    try {
      const res = await fetch(`/api/v1/inverters/transfer-requests/by-order/${selectedOrder.id}`, {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const json = await res.json();
        setTransferReq(json?.data || null);
      } else {
        setTransferReq(null);
      }
    } catch {
      setTransferReq(null);
    } finally {
      setLoadingTransfer(false);
    }
  }, [selectedOrder.id]);

  useEffect(() => {
    fetchTransferStatus();
  }, [fetchTransferStatus]);

  const handleQuickReviewTransfer = async (action: 'APPROVE' | 'REJECT') => {
    if (!transferReq) return;
    let reviewNote: string | undefined;
    if (action === 'REJECT') {
      const reason = window.prompt('Nhập lý do từ chối yêu cầu chuyển biến tần qua kho:');
      if (reason === null) return;
      reviewNote = reason.trim() || undefined;
    } else {
      if (!window.confirm(`Chấp nhận chuyển biến tần "${transferReq.inverterName}" vào Kho Biến Tần?`)) {
        return;
      }
    }

    setReviewingTransfer(true);
    try {
      const endpoint =
        action === 'APPROVE'
          ? `/api/v1/inverters/transfer-requests/${transferReq.id}/approve`
          : `/api/v1/inverters/transfer-requests/${transferReq.id}/reject`;
      const res = await fetch(endpoint, {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ reviewNote }),
      });
      const json = await res.json().catch(() => ({}));
      if (res.ok && json?.data) {
        setTransferReq(json.data);
        showToast?.(
          action === 'APPROVE'
            ? `Đã chấp nhận chuyển biến tần vào Kho (QR: ${json.data.createdInverterQrCode || 'đã tạo'})!`
            : 'Đã từ chối yêu cầu chuyển kho.'
        );
        onRefreshOrder?.();
      } else {
        showToast?.(json?.message || 'Không thể xử lý yêu cầu chuyển kho');
      }
    } catch {
      showToast?.('Lỗi kết nối máy chủ');
    } finally {
      setReviewingTransfer(false);
    }
  };

  useEffect(() => {
    if (!isLinkModalOpen || !canViewCustomers) return;
    const timer = setTimeout(async () => {
      setSearchingCust(true);
      const res = await getCustomers({
        keyword: searchCustKeyword,
        active: true,
        size: 10,
      });
      if (res.success && res.data) {
        setCustSearchResults(res.data.content);
      }
      setSearchingCust(false);
    }, 300);
    return () => clearTimeout(timer);
  }, [isLinkModalOpen, canViewCustomers, searchCustKeyword]);

  const handleOpenLinkModal = () => {
    setSearchCustKeyword('');
    setTargetCustomer(null);
    setLinkReason('');
    setLinkError('');
    setIsLinkModalOpen(true);
  };

  const handleConfirmLink = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!targetCustomer) {
      setLinkError('Vui lòng chọn khách hàng');
      return;
    }
    if (!linkReason.trim()) {
      setLinkError('Vui lòng nhập lý do gán/chuyển hồ sơ');
      return;
    }
    setLinking(true);
    setLinkError('');
    const res = await linkRepairOrderCustomer(selectedOrder.id, targetCustomer.id, linkReason.trim());
    setLinking(false);
    if (res.success) {
      showToast?.('Gán hồ sơ khách hàng thành công!');
      setIsLinkModalOpen(false);
      onRefreshOrder?.();
    } else {
      setLinkError(res.message || 'Lỗi khi gán hồ sơ');
    }
  };


  return (
    <div className="detail-scroller">
      <div className="detail-header">
        <div className="detail-title-row">
          <div style={{ display: 'flex', alignItems: 'flex-start', gap: '12px' }}>
            {onClose && (
              <button
                type="button"
                className="detail-close-btn"
                onClick={onClose}
                title="Đóng chi tiết"
                aria-label="Đóng chi tiết"
              >
                <X size={18} />
              </button>
            )}
            <div>
              <span className="detail-order-code">{selectedOrder.orderCode}</span>
              <h2 className="detail-device-title">{selectedOrder.deviceName}</h2>
            </div>
          </div>
          <div className="detail-actions">
            {canAction('REPAIR_UPDATE') && (<button  className="btn-action-outline" onClick={() => openEditModal(selectedOrder)}>
              <Edit2 size={14} />
              Sửa
            </button>) }
            {hasPermission(currentUser ?? null, 'REPAIR_DELETE') && (
              (canAction('REPAIR_DELETE') && (<button className="btn-action-outline danger" onClick={handleDeleteOrder}>
                <Trash2 size={14} />
                Xóa
              </button>))
            )}
          </div>
        </div>

        <div className="status-timeline-bar">
          <span
            className={`status-badge lg ${statusMeta.color}`}
            style={
              statusMeta.hexColor
                ? {
                    backgroundColor: `${statusMeta.hexColor}1a`,
                    color: statusMeta.hexColor,
                    border: `1px solid ${statusMeta.hexColor}44`,
                  }
                : undefined
            }
          >
            {statusMeta.label}
          </span>
          {(canAction('REPAIR_STATUS_UPDATE') || canAction('REPAIR_CANCEL')) && (<button
            className="btn-update-status"
            onClick={() => {
              if (onOpenStatusModal) {
                onOpenStatusModal();
              } else {
                setNewStatus(selectedOrder.status);
                setIsStatusModalOpen(true);
              }
            }}
          >
            Cập nhật trạng thái
          </button>) }
        </div>

        {/* Mini Workflow Progress Stepper */}
        {mainSteps.length > 0 && (
          <div className="order-detail-workflow-strip">
            {isTerminalOrder ? (
              <div
                className="order-detail-terminal-pill"
                style={{
                  borderColor: `${statusMeta.hexColor || '#EF4444'}55`,
                  backgroundColor: `${statusMeta.hexColor || '#EF4444'}14`,
                  color: statusMeta.hexColor || '#B91C1C',
                }}
              >
                <AlertTriangle size={14} />
                <span>Trạng thái kết thúc: <strong>{statusMeta.label}</strong></span>
              </div>
            ) : (
              <div className="order-detail-stepper">
                {mainSteps.map((step, idx) => {
                  const isDone = currentMainStepIndex > idx;
                  const isCurr = currentMainStepIndex === idx;
                  return (
                    <div
                      key={step.id}
                      className={`od-step-item ${isDone ? 'done' : ''} ${isCurr ? 'current' : ''}`}
                      title={step.description || step.name}
                    >
                      <div className="od-step-track">
                        {idx > 0 && <span className={`od-step-line ${isDone || isCurr ? 'active' : ''}`} />}
                        <span
                          className="od-step-dot"
                          style={
                            isCurr
                              ? { backgroundColor: step.color || '#2563EB', borderColor: step.color || '#2563EB' }
                              : isDone
                                ? { backgroundColor: '#10B981', borderColor: '#10B981' }
                                : undefined
                          }
                        >
                          {isDone ? '✓' : idx + 1}
                        </span>
                        {idx < mainSteps.length - 1 && (
                          <span className={`od-step-line ${isDone ? 'active' : ''}`} />
                        )}
                      </div>
                      <span className="od-step-label">{step.name}</span>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}
      </div>

      {isOrderAwaitingCustomerConfirmation(selectedOrder) && (
        <div className="order-confirm-warning-banner" role="status">
          <AlertTriangle size={16} />
          <div>
            <strong>Cảnh báo: Chờ xác nhận từ khách hàng</strong>
            <span>Đơn sửa chữa này chưa được khách hàng xác nhận phương án hoặc báo giá.</span>
          </div>
        </div>
      )}

      {/* Mã QR Biến Tần (Theo Số S/N) */}
      <div className="detail-content-section">
        <OrderInverterQrCard order={selectedOrder} showToast={showToast} />
      </div>

      {/* Chuyển biến tần qua Kho Biến Tần */}
      {selectedOrder.status !== 'CANCELLED' && (
        <div className="detail-content-section">
          <div
            style={{
              backgroundColor:
                transferReq?.status === 'APPROVED'
                  ? '#f0fdf4'
                  : transferReq?.status === 'PENDING'
                    ? '#fffbeb'
                    : '#f8fafc',
              border:
                transferReq?.status === 'APPROVED'
                  ? '1px solid #86efac'
                  : transferReq?.status === 'PENDING'
                    ? '1.5px solid #f59e0b'
                    : '1px solid #cbd5e1',
              borderRadius: '12px',
              padding: '12px 14px',
              display: 'flex',
              flexDirection: 'column',
              gap: '8px',
            }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                <Zap size={18} style={{ color: '#0284c7' }} />
                <div>
                  <div style={{ fontWeight: 700, fontSize: '0.9rem', color: '#0f172a' }}>
                    Chuyển biến tần qua Kho Biến Tần
                  </div>
                  <div style={{ fontSize: '0.8rem', color: '#475569' }}>
                    {loadingTransfer
                      ? 'Đang kiểm tra trạng thái chuyển kho...'
                      : transferReq?.status === 'APPROVED'
                        ? `Đã nhập Kho Biến Tần · QR: ${transferReq.createdInverterQrCode || 'Đã cấp'} · Vị trí: ${transferReq.targetLocation || 'Kho chung'}`
                        : transferReq?.status === 'PENDING'
                          ? `Đang chờ Admin duyệt (Yêu cầu bởi ${transferReq.requestedByName})`
                          : transferReq?.status === 'REJECTED'
                            ? `Yêu cầu trước bị từ chối${transferReq.reviewNote ? `: "${transferReq.reviewNote}"` : ''}. Có thể gửi lại yêu cầu mới.`
                            : 'Tạo yêu cầu chuyển biến tần đang sửa chữa sang Kho Biến Tần để Admin duyệt.'}
                  </div>
                </div>
              </div>

              {transferReq?.status === 'APPROVED' ? (
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', color: '#15803d', fontWeight: 700, fontSize: '0.82rem', background: '#dcfce7', padding: '4px 10px', borderRadius: '999px' }}>
                  <CheckCircle2 size={14} /> Đã vào kho
                </span>
              ) : transferReq?.status === 'PENDING' ? (
                <div style={{ display: 'flex', alignItems: 'center', gap: '6px', flexWrap: 'wrap' }}>
                  <span style={{ display: 'inline-flex', alignItems: 'center', gap: '4px', color: '#b45309', fontWeight: 700, fontSize: '0.8rem', background: '#fef3c7', padding: '4px 10px', borderRadius: '999px' }}>
                    <Clock size={13} /> Chờ Admin duyệt
                  </span>
                  {isAdminUser && (
                    <>
                      <button
                        type="button"
                        disabled={reviewingTransfer}
                        onClick={() => handleQuickReviewTransfer('APPROVE')}
                        style={{
                          backgroundColor: '#16a34a',
                          color: '#ffffff',
                          border: 'none',
                          borderRadius: '7px',
                          padding: '5px 10px',
                          fontSize: '0.8rem',
                          fontWeight: 700,
                          cursor: 'pointer',
                          display: 'inline-flex',
                          alignItems: 'center',
                          gap: '4px',
                        }}
                      >
                        <Check size={13} /> Chấp nhận
                      </button>
                      <button
                        type="button"
                        disabled={reviewingTransfer}
                        onClick={() => handleQuickReviewTransfer('REJECT')}
                        style={{
                          backgroundColor: '#ffffff',
                          color: '#dc2626',
                          border: '1px solid #fecaca',
                          borderRadius: '7px',
                          padding: '5px 10px',
                          fontSize: '0.8rem',
                          fontWeight: 600,
                          cursor: 'pointer',
                        }}
                      >
                        Từ chối
                      </button>
                    </>
                  )}
                </div>
              ) : (
                <button
                  type="button"
                  onClick={() => setIsTransferModalOpen(true)}
                  style={{
                    backgroundColor: '#0284c7',
                    color: '#ffffff',
                    border: 'none',
                    borderRadius: '8px',
                    padding: '7px 12px',
                    fontSize: '0.82rem',
                    fontWeight: 700,
                    cursor: 'pointer',
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                  }}
                >
                  <Zap size={14} /> Chuyển qua Kho Biến Tần
                </button>
              )}
            </div>
          </div>

          <InverterTransferRequestModal
            isOpen={isTransferModalOpen}
            order={selectedOrder}
            onClose={() => setIsTransferModalOpen(false)}
            onSuccess={(created) => {
              setTransferReq(created);
              onRefreshOrder?.();
            }}
            showToast={showToast}
          />
        </div>
      )}

      <div className="detail-content-section">
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '8px' }}>
          <h4 className="section-title" style={{ margin: 0 }}>Thông tin khách hàng</h4>
          {selectedOrder.customerId ? (
            <span className="customer-badge-linked">
              <CheckCircle2 size={12} />
              Đã liên kết hồ sơ
            </span>
          ) : (
            <span className="customer-badge-unlinked">
              <AlertTriangle size={12} />
              Chưa liên kết hồ sơ
            </span>
          )}
        </div>
        <div className="detail-info-card">
          <div className="info-row">
            <span className="info-lbl">Khách hàng:</span>
            <span className="info-val">{selectedOrder.customerName}</span>
          </div>
          {selectedOrder.customerPhone && (
            <div className="info-row">
              <span className="info-lbl">Số điện thoại:</span>
              <span className="info-val">{selectedOrder.customerPhone}</span>
            </div>
          )}
          <div className="info-row">
            <span className="info-lbl">Ngày tạo:</span>
            <span className="info-val">
              {new Date(selectedOrder.createdAt).toLocaleDateString('vi-VN', {
                day: '2-digit',
                month: '2-digit',
                year: 'numeric',
                hour: '2-digit',
                minute: '2-digit',
              })}
            </span>
          </div>

          {canManageCustomers && (
            <div style={{ marginTop: '10px', paddingTop: '10px', borderTop: '1px solid #e2e8f0', display: 'flex', justifyContent: 'flex-end' }}>
              {(selectedOrder.customerId ? canAction('CUSTOMER_TRANSFER') : canAction('CUSTOMER_ASSIGN')) && (<button
                type="button"
                className="btn-action-outline"
                style={{ fontSize: '0.8rem', padding: '4px 10px', display: 'inline-flex', alignItems: 'center', gap: '5px' }}
                onClick={handleOpenLinkModal}
              >
                <Link2 size={13} />
                {selectedOrder.customerId ? 'Chuyển hồ sơ khách hàng' : 'Liên kết hồ sơ khách hàng'}
              </button>) }
            </div>
          )}
        </div>
      </div>

      <div className="detail-content-section">
        <div className="section-header-row">
          <h4 className="section-title">Thiết bị trong đơn ({selectedOrder.devices.length})</h4>
        </div>
        <div className="devices-detail-list">
          {selectedOrder.devices.map((device, idx) => (
            <div key={device.id || idx} className="device-detail-card">
              <div className="device-card-header">
                <span className="device-name">{device.deviceName}</span>
                {device.underWarranty ? (
                  <span className="warranty-tag true">Bảo hành</span>
                ) : (
                  <span className="warranty-tag false">Hết/Không BH</span>
                )}
              </div>
              <div className="device-card-body">
                {device.deviceType && (
                  <div className="device-body-item">
                    <span className="lbl">Loại:</span> <span>{device.deviceType}</span>
                  </div>
                )}
                {device.serialNumber && (
                  <div className="device-body-item">
                    <span className="lbl">Serial:</span> <span>{device.serialNumber}</span>
                  </div>
                )}
                {device.underWarranty && device.warrantyExpiry && (
                  <div className="device-body-item">
                    <span className="lbl">Hạn bảo hành:</span>{' '}
                    <span>{new Date(device.warrantyExpiry).toLocaleDateString('vi-VN')}</span>
                  </div>
                )}
                {device.description && (
                  <div className="device-body-item full">
                    <span className="lbl">Mô tả lỗi:</span> <p>{device.description}</p>
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="detail-content-section">
        <div className="section-header-row">
          <h4 className="section-title">Kỹ thuật viên sửa chữa</h4>
          {canAction('REPAIR_ASSIGN') && (<button  className="btn-action-outline sm" onClick={openAssignModal}>
            <UserPlus size={14} />
            Phân công
          </button>) }
        </div>
        <div className="detail-assignees-card">
          {selectedOrder.assignees.length > 0 ? (
            <div className="assignees-list">
              {selectedOrder.assignees.map((tech) => (
                <div key={tech.id} className="tech-badge-item">
                  <User size={14} />
                  <span>{tech.fullName}</span>
                </div>
              ))}
            </div>
          ) : (
            <p className="no-data-text">Chưa phân công kỹ thuật viên nào cho đơn hàng này.</p>
          )}
        </div>
      </div>

      {/* Attachments Section */}
      <div className="detail-content-section">
        <div className="section-header-row">
          <h4 className="section-title">Phương tiện & Tài liệu đính kèm</h4>
          <div className="upload-btn-wrapper">
            {canAction('REPAIR_MEDIA_UPLOAD') && (<button className="btn-action-outline sm">
              <Paperclip size={14} />
              Đính kèm file
            </button>) }
            {canAction('REPAIR_MEDIA_UPLOAD') && (<input
              type="file"

              accept="image/*,video/*,.pdf,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.txt,.zip,.rar,.csv"
              onChange={handleUploadMedia}
            />) }
          </div>
        </div>
        <div className="media-attachments-card">
          {uploadingMedia && <div className="media-uploading">Đang tải lên tệp đính kèm...</div>}
          {selectedOrder.images && selectedOrder.images.length > 0 ? (
            <div className="media-grid">
              {selectedOrder.images.map((media, idx) => {
                const isVid = media.mediaType === 'VIDEO' || /\.(mp4|mov|webm|avi|mkv|3gp)$/i.test(media.imageUrl);
                const isDoc = media.mediaType === 'DOCUMENT' || /\.(pdf|doc|docx|xls|xlsx|ppt|pptx|txt|zip|rar|7z|csv)$/i.test(media.imageUrl);
                return (
                  <div
                    key={media.id || idx}
                    className="media-item-wrapper"
                    onClick={() => handleOpenMediaPreview(idx)}
                    title="Click để xem chi tiết / phát video / phóng to ảnh"
                  >
                    {canAction('REPAIR_MEDIA_DELETE') && (<button
                      className="delete-media-btn"

                      onClick={(e) => {
                        e.stopPropagation();
                        handleDeleteMedia(media.id);
                      }}
                      title="Xóa tệp đính kèm"
                    >
                      <X size={12} />
                    </button>) }
                    {isVid ? (
                      <div className="media-video-placeholder">
                        <div className="media-overlay-icon">
                          <Play size={24} className="play-icon" />
                        </div>
                        <span className="media-type-badge vid">VIDEO</span>
                        <video src={media.imageUrl} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                      </div>
                    ) : isDoc ? (
                      <div className="media-doc-placeholder">
                        <FileText size={32} className="doc-grid-icon" />
                        <span className="media-type-badge doc">DOC</span>
                      </div>
                    ) : (
                      <div className="media-image-placeholder">
                        <img src={media.imageUrl} alt={media.caption || 'Media'} />
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          ) : (
            <p className="no-data-text">Chưa có ảnh/video/tài liệu đính kèm.</p>
          )}
        </div>
      </div>

      {/* Báo giá sửa chữa gom nhóm theo khách hàng */}
      <OrderQuotationSection
        orderId={selectedOrder.id}
        orderCode={selectedOrder.orderCode}
        deviceName={selectedOrder.deviceName}
        serialNumber={selectedOrder.serialNumber}
        customerId={selectedOrder.customerId}
        customerName={selectedOrder.customerName}
        orderStatus={selectedOrder.status}
        orderDescription={selectedOrder.description}
        canManage={
          canAction('REPAIR_QUOTATION_MANAGE') ||
          canAction('REPAIR_CUSTOMER_PUBLISH') ||
          canAction('REPAIR_UPDATE')
        }
        isManagerOrAbove={
          ['SUPER_ADMIN', 'ADMIN', 'MANAGER'].includes((currentUser?.role || '').toUpperCase())
        }
        onRefreshOrder={onRefreshOrder}
        showToast={showToast}
      />

      {/* Customer Portal Published Updates & Media */}
      <OrderCustomerPublishSection
        orderId={selectedOrder.id}
        orderCode={selectedOrder.orderCode}
        canPublish={canAction('REPAIR_CUSTOMER_PUBLISH')}
        orderImages={selectedOrder.images}
        showToast={showToast}
      />

      {/* Timeline Event History */}
      {canAction('REPAIR_TIMELINE_VIEW') && (<div className="detail-content-section">
        <h4 className="section-title">Nhật ký xử lý đơn hàng</h4>
        <div className="timeline-flow-card">
          {loadingTimeline ? (
            <p className="no-data-text">Đang tải nhật ký...</p>
          ) : timeline.length > 0 ? (
            <div className="timeline-events-list">
              {timeline.map((event, idx) => {
                const matchedStep = event.workflowStepId
                  ? workflowSteps.find((s) => s.id === event.workflowStepId)
                  : undefined;
                const actionLabel = event.workflowStepName || event.action || event.status || 'Cập nhật';
                const evtStatusMeta = event.statusCode || event.status
                  ? getStatusMeta(event.statusCode || event.status || '')
                  : { label: actionLabel, color: 'status-default', hexColor: undefined };
                const badgeText = event.workflowStepName || event.action || evtStatusMeta.label || 'Cập nhật';
                const badgeHex = matchedStep?.color || evtStatusMeta.hexColor;
                const performer = event.changedByName || event.performedBy?.fullName || 'Hệ thống';

                const rawDate = event.changedAt || event.createdAt;
                let formattedTime = 'Vừa xong';
                if (rawDate) {
                  const d = new Date(rawDate);
                  if (!isNaN(d.getTime())) {
                    formattedTime = d.toLocaleString('vi-VN');
                  }
                }

                return (
                  <div key={event.id || idx} className="timeline-event-item">
                    <div
                      className="event-marker"
                      style={badgeHex ? { backgroundColor: badgeHex } : undefined}
                    />
                    <div className="event-content">
                      <div className="event-header-row">
                        <span
                          className={`status-badge sm ${evtStatusMeta.color || 'status-default'}`}
                          style={
                            badgeHex
                              ? {
                                  backgroundColor: `${badgeHex}1a`,
                                  color: badgeHex,
                                  border: `1px solid ${badgeHex}44`,
                                }
                              : undefined
                          }
                        >
                          {badgeText}
                        </span>
                        <span className="event-time">
                          {formattedTime}
                        </span>
                      </div>
                      <div className="event-author">Thực hiện bởi: <strong>{performer}</strong></div>
                      {event.note && <div className="event-note">{event.note}</div>}
                      {event.media && event.media.length > 0 && (
                        <div className="timeline-media-thumbs">
                          {event.media.map((m) => {
                            const orderIdx = selectedOrder.images.findIndex((img) => img.id === m.id);
                            const isVideo = isVideoMediaItem(m);
                            return (
                              <button
                                key={m.id}
                                type="button"
                                className="timeline-media-thumb-btn"
                                title={m.caption || (isVideo ? 'Xem video trạng thái' : 'Xem ảnh trạng thái')}
                                onClick={() => {
                                  if (orderIdx >= 0) {
                                    handleOpenMediaPreview(orderIdx);
                                  } else {
                                    window.open(m.imageUrl, '_blank', 'noopener,noreferrer');
                                  }
                                }}
                              >
                                {isVideo ? (
                                  <>
                                    <video src={m.imageUrl} muted preload="metadata" playsInline />
                                    <span className="timeline-video-play-overlay">
                                      <Play size={18} />
                                    </span>
                                  </>
                                ) : (
                                  <img src={m.imageUrl} alt={m.caption || badgeText} />
                                )}
                              </button>
                            );
                          })}
                        </div>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          ) : (
            <p className="no-data-text">Chưa có nhật ký thay đổi nào.</p>
          )}
        </div>
      </div>) }

      {handleCancelOrder &&
        selectedOrder.status !== 'CANCELLED' &&
        selectedOrder.status !== 'DELIVERED' &&
        selectedOrder.status !== 'RETURNED' && (
        <div className="cancel-order-footer">
          {canAction('REPAIR_CANCEL') && (<button  className="btn-cancel-order" onClick={handleCancelOrder}>
            <AlertTriangle size={14} />
            Hủy đơn sửa chữa
          </button>) }
        </div>
      )}

      {/* Modal: Gán / Chuyển hồ sơ khách hàng */}
      {isLinkModalOpen && (
        <div className="orders-modal-overlay">
          <div className="orders-modal-card" style={{ maxWidth: '520px' }}>
            <div className="modal-header">
              <h3>
                <Link2 size={18} />
                {selectedOrder.customerId ? 'Chuyển hồ sơ khách hàng' : 'Liên kết hồ sơ khách hàng'}
              </h3>
              <button
                type="button"
                className="close-modal-btn"
                onClick={() => !linking && setIsLinkModalOpen(false)}
              >
                <X size={18} />
              </button>
            </div>

            {(selectedOrder.customerId ? canAction('CUSTOMER_TRANSFER') : canAction('CUSTOMER_ASSIGN')) && (<form onSubmit={handleConfirmLink} className="modal-form">
              <div style={{ fontSize: '0.85rem', color: '#64748b', marginBottom: '8px' }}>
                Đơn hàng: <strong>{selectedOrder.orderCode}</strong> — Khách hiện tại:{' '}
                <strong>{selectedOrder.customerName}</strong>
              </div>

              {linkError && (
                <div style={{ padding: '8px 12px', background: '#fee2e2', color: '#dc2626', borderRadius: '6px', fontSize: '0.82rem' }}>
                  {linkError}
                </div>
              )}

              <div className="form-group">
                <label>Tìm chọn khách hàng (Hồ sơ đang hoạt động) *</label>
                <div style={{ position: 'relative' }}>
                  <input
                    type="text"
                    placeholder="Gõ tên, mã khách, SĐT để tìm..."
                    value={searchCustKeyword}
                    onChange={(e) => setSearchCustKeyword(e.target.value)}
                  />
                  {searchingCust && (
                    <RefreshCw size={14} className="animate-spin" style={{ position: 'absolute', right: 10, top: 12, color: '#94a3b8' }} />
                  )}
                </div>

                {targetCustomer ? (
                  <div className="customer-selected-card" style={{ marginTop: '8px' }}>
                    <div className="customer-selected-info">
                      <div className="customer-selected-name">{targetCustomer.customerName}</div>
                      <div className="customer-selected-meta">
                        <span>Mã: {targetCustomer.customerCode.slice(0, 15)}...</span>
                        {targetCustomer.phone && <span>SĐT: {targetCustomer.phone}</span>}
                      </div>
                    </div>
                    <button
                      type="button"
                      className="btn-icon-action"
                      onClick={() => setTargetCustomer(null)}
                      title="Bỏ chọn"
                    >
                      <X size={16} />
                    </button>
                  </div>
                ) : (
                  <div className="customer-picker-results" style={{ marginTop: '4px' }}>
                    {custSearchResults.length === 0 ? (
                      <div style={{ padding: '12px', textAlign: 'center', color: '#94a3b8', fontSize: '0.82rem' }}>
                        {searchingCust ? 'Đang tìm kiếm...' : 'Nhập từ khóa để tìm khách hàng'}
                      </div>
                    ) : (
                      custSearchResults.map((c) => (
                        <div
                          key={c.id}
                          className="customer-picker-item"
                          onClick={() => setTargetCustomer(c)}
                        >
                          <div>
                            <div style={{ fontWeight: 600 }}>{c.customerName}</div>
                            <div style={{ fontSize: '0.75rem', color: '#64748b' }}>
                              {c.customerCode.slice(0, 15)}... {c.phone ? `• ${c.phone}` : ''}
                            </div>
                          </div>
                          <span style={{ fontSize: '0.75rem', color: '#2563eb' }}>Chọn</span>
                        </div>
                      ))
                    )}
                  </div>
                )}
              </div>

              <div className="form-group">
                <label>Lý do gán / chuyển hồ sơ * (Tối đa 500 ký tự)</label>
                <textarea
                  rows={3}
                  required
                  maxLength={500}
                  placeholder="VD: Đã xác minh thông tin khách hàng và số điện thoại liên hệ"
                  value={linkReason}
                  onChange={(e) => setLinkReason(e.target.value)}
                />
              </div>

              <div className="modal-actions" style={{ marginTop: '16px' }}>
                <button
                  type="button"
                  className="btn-cancel"
                  disabled={linking}
                  onClick={() => setIsLinkModalOpen(false)}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  className="btn-submit"
                  disabled={linking || !targetCustomer || !linkReason.trim()}
                >
                  {linking && <RefreshCw size={14} className="animate-spin" />}
                  Xác nhận liên kết
                </button>
              </div>
            </form>) }
          </div>
        </div>
      )}
    </div>
  );
};
