import { usePermissionCheck } from '../../utils/permissionContext';
import React from 'react';
import { Search, Filter, Calendar, Plus, X, User, Phone, AlertTriangle, Settings2 } from '@/components/icons';
import { isOrderAwaitingCustomerConfirmation, type RepairOrder } from '../../types/orders';
import type { RepairWorkflowStep } from '../../types/workflow';

interface OrderListPanelProps {
  searchTerm: string;
  setSearchTerm: (val: string) => void;
  statusFilter: string;
  setStatusFilter: (val: string) => void;
  warrantyFilter: string;
  setWarrantyFilter: (val: string) => void;
  dateFilter: string;
  setDateFilter: (val: string) => void;
  setVisibleCount: React.Dispatch<React.SetStateAction<number>>;
  openCreateModal: () => void;
  listWrapperRef: React.RefObject<HTMLDivElement | null>;
  handleScrollList: (e: React.UIEvent<HTMLDivElement>) => void;
  loading: boolean;
  displayedOrders: RepairOrder[];
  filteredOrders: RepairOrder[];
  selectedOrder: RepairOrder | null;
  handleSelectOrder: (order: RepairOrder) => void;
  getStatusMeta: (statusOrOrder: string | RepairOrder) => { label: string; color: string; hexColor?: string };
  visibleCount: number;
  hasMoreServerPages?: boolean;
  loadingMore?: boolean;
  loadedOrdersCount?: number;
  serverTotalElements?: number | null;
  onLoadMore?: () => void;
  workflowSteps?: RepairWorkflowStep[];
  canManageWorkflow?: boolean;
  onOpenWorkflowConfig?: () => void;
}

export const OrderListPanel: React.FC<OrderListPanelProps> = ({
  searchTerm,
  setSearchTerm,
  statusFilter,
  setStatusFilter,
  warrantyFilter,
  setWarrantyFilter,
  dateFilter,
  setDateFilter,
  setVisibleCount,
  openCreateModal,
  listWrapperRef,
  handleScrollList,
  loading,
  displayedOrders,
  filteredOrders,
  selectedOrder,
  handleSelectOrder,
  getStatusMeta,
  visibleCount,
  hasMoreServerPages = false,
  loadingMore = false,
  loadedOrdersCount,
  serverTotalElements = null,
  onLoadMore,
  workflowSteps = [],
  canManageWorkflow = false,
  onOpenWorkflowConfig,
}) => {
  const canAction = usePermissionCheck();
  const mainSteps = workflowSteps.filter((s) => s.stepType !== 'TERMINAL');
  const terminalSteps = workflowSteps.filter((s) => s.stepType === 'TERMINAL');
  return (
    <>
      {/* Top Filter Card */}
      <div className="orders-filter-card">
        <div className="search-box-row">
          <div className="search-input-wrapper">
            <Search size={18} className="search-icon" />
            <input
              type="text"
              className="orders-search-input"
              placeholder="Tìm theo mã đơn, số seri, thiết bị, tên hoặc SĐT khách..."
              value={searchTerm}
              onChange={(e) => {
                setSearchTerm(e.target.value);
                setVisibleCount(30);
              }}
            />
          </div>

          {canManageWorkflow && onOpenWorkflowConfig && (
            <button
              type="button"
              className="btn-workflow-config"
              onClick={onOpenWorkflowConfig}
              title="Chỉnh sửa các bước quy trình sửa chữa"
            >
              <Settings2 size={15} />
              <span>Quy trình</span>
            </button>
          )}

          {canAction('REPAIR_CREATE') && (<button  className="btn-create-order" onClick={openCreateModal}>
            <Plus size={16} />
            <span>Tạo đơn mới</span>
          </button>) }
        </div>

        <div className="filters-row">
          <div className="filter-item">
            <Filter size={14} className="filter-icon" />
            <select
              value={statusFilter}
              onChange={(e) => {
                setStatusFilter(e.target.value);
                setVisibleCount(30);
              }}
            >
              <option value="ALL">Tất cả trạng thái</option>
              {workflowSteps.length > 0 ? (
                <>
                  <optgroup label="Quy trình sửa chữa">
                    {mainSteps.map((step, idx) => (
                      <option key={step.id} value={`STEP:${step.id}`}>
                        {idx + 1}. {step.name}
                      </option>
                    ))}
                  </optgroup>
                  {terminalSteps.length > 0 && (
                    <optgroup label="Trạng thái kết thúc / ngoại lệ">
                      {terminalSteps.map((step) => (
                        <option key={step.id} value={`STEP:${step.id}`}>
                          {step.name}
                        </option>
                      ))}
                    </optgroup>
                  )}
                </>
              ) : (
                <>
                  <option value="PENDING">Chưa kiểm tra</option>
                  <option value="CHECKING">Đang kiểm tra</option>
                  <option value="IN_PROGRESS">Đang sửa</option>
                  <option value="COMPLETED">Hoàn thành</option>
                  <option value="DELIVERED">Có thể hoàn thành</option>
                  <option value="CANCELLED">Đã hủy</option>
                  <option value="RETURNED">Đã trả hàng</option>
                </>
              )}
            </select>
          </div>

          <div className="filter-item">
            <ShieldCheckIcon />
            <select
              value={warrantyFilter}
              onChange={(e) => {
                setWarrantyFilter(e.target.value);
                setVisibleCount(30);
              }}
            >
              <option value="ALL">Mọi bảo hành</option>
              <option value="WARRANTY">Có bảo hành</option>
              <option value="NO_WARRANTY">Không bảo hành</option>
            </select>
          </div>

          <div className="filter-item">
            <Calendar size={14} className="filter-icon" />
            <input
              type="date"
              value={dateFilter}
              onChange={(e) => {
                setDateFilter(e.target.value);
                setVisibleCount(30);
              }}
              className="filter-date-input"
            />
            {dateFilter && (
              <button
                className="clear-date-btn"
                onClick={() => {
                  setDateFilter('');
                  setVisibleCount(30);
                }}
              >
                <X size={12} />
              </button>
            )}
          </div>
        </div>
      </div>

      {/* List display */}
      <div
        className="orders-list-wrapper"
        ref={listWrapperRef}
        onScroll={handleScrollList}
      >
        {loading && displayedOrders.length === 0 ? (
          <div className="list-status-msg">Đang tải danh sách đơn hàng...</div>
        ) : displayedOrders.length === 0 ? (
          <div className="list-status-msg">Không tìm thấy đơn hàng nào.</div>
        ) : (
          <>
            {loading && (
              <div style={{ textAlign: 'center', padding: '4px 8px', fontSize: '12px', color: '#64748b', background: 'rgba(0,0,0,0.03)', borderRadius: '4px', margin: '4px 8px' }}>
                Đang làm mới dữ liệu...
              </div>
            )}
            <div className="orders-cards-list">
              {displayedOrders.map((order) => {
                const statusMeta = getStatusMeta(order);
                const isSelected = selectedOrder?.id === order.id;

                return (
                  <div
                    key={order.id}
                    className={`order-list-card ${isSelected ? 'selected' : ''}`}
                    onClick={() => handleSelectOrder(order)}
                  >
                    <div className="card-header-row">
                      <span className="order-code-tag">{order.orderCode}</span>
                      <span
                        className={`status-badge ${statusMeta.color}`}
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
                    </div>

                    {isOrderAwaitingCustomerConfirmation(order) && (
                      <div className="order-confirm-warning-pill" role="status">
                        <AlertTriangle size={12} />
                        <span>Cảnh báo: Chờ khách xác nhận</span>
                      </div>
                    )}

                    <h3 className="card-device-name" title={order.deviceName}>
                      {order.deviceName}
                    </h3>

                    <div className="card-info-grid">
                      <div className="info-item">
                        <User size={13} />
                        <span>{order.customerName}</span>
                      </div>
                      {order.customerPhone && (
                        <div className="info-item">
                          <Phone size={13} />
                          <span>{order.customerPhone}</span>
                        </div>
                      )}
                    </div>

                    <div className="card-footer-row">
                      <span className="card-date">
                        {new Date(order.createdAt).toLocaleDateString('vi-VN', {
                          hour: '2-digit',
                          minute: '2-digit',
                        })}
                      </span>
                      <div className="card-assignees">
                        {order.assignees.length > 0 ? (
                          <span
                            className="assignees-badge"
                            title={order.assignees.map((a) => a.fullName).join(', ')}
                          >
                            {order.assignees.length} kỹ thuật viên
                          </span>
                        ) : (
                          <span className="unassigned-badge">Chưa phân công</span>
                        )}
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>

            {/* Infinite Scroll Footer */}
            {(() => {
              const hasMoreClient = visibleCount < filteredOrders.length;
              const hasMore = hasMoreClient || Boolean(hasMoreServerPages);
              const hasClientOnlyFilter = warrantyFilter !== 'ALL' || Boolean(dateFilter);
              const loadedCount = loadedOrdersCount ?? filteredOrders.length;
              const totalTarget =
                serverTotalElements !== null
                  ? Math.max(serverTotalElements, loadedCount)
                  : Math.max(filteredOrders.length, loadedCount);
              const handleLoadMoreClick = () => {
                if (hasMoreClient) {
                  setVisibleCount((prev) => Math.min(prev + 30, filteredOrders.length));
                } else {
                  onLoadMore?.();
                }
              };
              return (
                <div className="infinite-scroll-footer">
                  {loadingMore ? (
                    <span className="loading-more-text">
                      Đang tải thêm đơn hàng... ({loadedCount}/{totalTarget})
                    </span>
                  ) : hasMore ? (
                    <div className="infinite-scroll-more-box">
                      <span className="loading-more-text">
                        {hasClientOnlyFilter
                          ? `Khớp ${displayedOrders.length} đơn (đã tải ${loadedCount}/${totalTarget} đơn)`
                          : `Hiển thị ${displayedOrders.length}/${totalTarget} đơn hàng`}
                      </span>
                      <button
                        type="button"
                        className="btn-load-more-orders"
                        onClick={handleLoadMoreClick}
                      >
                        Tải thêm đơn hàng
                      </button>
                    </div>
                  ) : (
                    <span className="end-list-text">
                      Đã hiển thị tất cả {filteredOrders.length} đơn hàng
                    </span>
                  )}
                </div>
              );
            })()}
          </>
        )}
      </div>
    </>
  );
};

const ShieldCheckIcon: React.FC = () => (
  <svg
    width="14"
    height="14"
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    strokeWidth="2"
    strokeLinecap="round"
    strokeLinejoin="round"
    className="filter-icon"
  >
    <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" />
    <path d="m9 12 2 2 4-4" />
  </svg>
);
