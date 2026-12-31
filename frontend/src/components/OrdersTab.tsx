import { usePermissionCheck } from '../utils/permissionContext';
import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  Wrench,
  Plus,
  X,
  Search,
  RefreshCw,
  Camera,
  ImagePlus,
  Play,
} from '@/components/icons';
import { getAuthHeaders, getJsonAuthHeaders } from '../utils/auth';
import { isManagerOrAbove as _isManagerOrAbove, hasPermission } from '../utils/permissions';
import { MediaPreviewModal } from './MediaPreviewModal';
import type {
  RepairDevice,
  RepairOrder,
  RepairOrderStats,
  Employee,
  TimelineEvent,
  OrdersTabProps,
} from '../types/orders';
import { DEFAULT_WORKFLOW_STEPS, type RepairWorkflowStep } from '../types/workflow';
import type { Customer } from '../types/customer';
import { getCustomers, createCustomer } from '../utils/customerApi';
import { getRepairWorkflowSteps, uploadRepairStatusMedia } from '../utils/workflowApi';
import { STATUS_MEDIA_ACCEPT, validateStatusMediaFile } from '../utils/statusMediaUtils';
import { normalizeCustomerName } from '../utils/customerNameHelper';
import { OrderListPanel } from './orders/OrderListPanel';
import { OrderDetailPanel } from './orders/OrderDetailPanel';
import { OrderInverterQrModal } from './orders/OrderInverterQrCard';
import { RepairWorkflowConfigModal } from './orders/RepairWorkflowConfigModal';
import './OrdersTab.css';


export const OrdersTab: React.FC<OrdersTabProps> = ({ showToast, currentUser }) => {
  const canAction = usePermissionCheck();
  const isManager = React.useMemo(() => _isManagerOrAbove(currentUser ?? null), [currentUser]);
  const canViewCustomers = React.useMemo(() => hasPermission(currentUser ?? null, 'CUSTOMER_VIEW'), [currentUser]);
  const canManageCustomers = React.useMemo(() => hasPermission(currentUser ?? null, 'CUSTOMER_CREATE'), [currentUser]);
  const canManageWorkflow = React.useMemo(
    () => hasPermission(currentUser ?? null, 'REPAIR_WORKFLOW_MANAGE'),
    [currentUser]
  );

  // Workflow steps state
  const [workflowSteps, setWorkflowSteps] = useState<RepairWorkflowStep[]>(DEFAULT_WORKFLOW_STEPS);
  const [isWorkflowConfigOpen, setIsWorkflowConfigOpen] = useState<boolean>(false);

  // State
  const [orders, setOrders] = useState<RepairOrder[]>([]);
  const [totalOrdersInDb, setTotalOrdersInDb] = useState<number | null>(null);
  const [serverTotalElements, setServerTotalElements] = useState<number | null>(null);
  const [orderStats, setOrderStats] = useState<RepairOrderStats | null>(null);
  const [employees, setEmployees] = useState<Employee[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [searchTerm, setSearchTerm] = useState<string>('');
  const [statusFilter, setStatusFilter] = useState<string>('ALL');
  const [warrantyFilter, setWarrantyFilter] = useState<string>('ALL');
  const [dateFilter, setDateFilter] = useState<string>('');

  // Infinite scroll / Server-side pagination
  const [visibleCount, setVisibleCount] = useState<number>(30);
  const [serverPage, setServerPage] = useState<number>(0);
  const [hasMoreServerPages, setHasMoreServerPages] = useState<boolean>(false);
  const [loadingMore, setLoadingMore] = useState<boolean>(false);
  const [debouncedSearch, setDebouncedSearch] = useState<string>('');
  const listWrapperRef = React.useRef<HTMLDivElement | null>(null);
  const ordersRequestSeqRef = React.useRef<number>(0);
  const ordersAbortControllerRef = React.useRef<AbortController | null>(null);

  useEffect(() => {
    const timer = window.setTimeout(() => setDebouncedSearch(searchTerm.trim()), 300);
    return () => window.clearTimeout(timer);
  }, [searchTerm]);

  // Selected Order details
  const [selectedOrder, setSelectedOrder] = useState<RepairOrder | null>(null);
  const [timeline, setTimeline] = useState<TimelineEvent[]>([]);
  const [loadingTimeline, setLoadingTimeline] = useState<boolean>(false);

  // Modals
  const [isCreateModalOpen, setIsCreateModalOpen] = useState<boolean>(false);
  const [createdOrderForQr, setCreatedOrderForQr] = useState<RepairOrder | null>(null);
  const [isEditModalOpen, setIsEditModalOpen] = useState<boolean>(false);
  const [isStatusModalOpen, setIsStatusModalOpen] = useState<boolean>(false);
  const [isAssignModalOpen, setIsAssignModalOpen] = useState<boolean>(false);

  // Customer Picker in Create Order
  const [customerMode, setCustomerMode] = useState<'SELECT' | 'MANUAL'>(() => (canViewCustomers ? 'SELECT' : 'MANUAL'));
  const [selectedCustomer, setSelectedCustomer] = useState<Customer | null>(null);
  const [customerSearch, setCustomerSearch] = useState<string>('');
  const [customerOptions, setCustomerOptions] = useState<Customer[]>([]);
  useEffect(() => {
    if (!canViewCustomers && customerMode === 'SELECT') {
      setCustomerMode('MANUAL');
      setSelectedCustomer(null);
      setCustomerOptions([]);
    }
  }, [canViewCustomers, customerMode]);
  const [isSearchingCustomers, setIsSearchingCustomers] = useState<boolean>(false);
  const [isQuickCreateOpen, setIsQuickCreateOpen] = useState<boolean>(false);
  const [quickName, setQuickName] = useState<string>('');
  const [quickPhone, setQuickPhone] = useState<string>('');
  const [quickType, setQuickType] = useState<'INDIVIDUAL' | 'COMPANY'>('INDIVIDUAL');
  const [quickCreating, setQuickCreating] = useState<boolean>(false);

  // Form states
  const [customerName, setCustomerName] = useState<string>('');
  const [customerPhone, setCustomerPhone] = useState<string>('');
  const [formDevices, setFormDevices] = useState<Omit<RepairDevice, 'id'>[]>([
    { deviceName: '', deviceType: '', serialNumber: '', underWarranty: false, warrantyExpiry: '', description: '' },
  ]);

  const [newStatus, setNewStatus] = useState<string>('');
  const [selectedWorkflowStepId, setSelectedWorkflowStepId] = useState<string>('');
  const [statusNote, setStatusNote] = useState<string>('');
  const [statusPhotos, setStatusPhotos] = useState<
    { id: string; file: File; previewUrl: string; caption: string; mediaType: 'IMAGE' | 'VIDEO' }[]
  >([]);
  const [updatingStatus, setUpdatingStatus] = useState<boolean>(false);

  const [selectedTechs, setSelectedTechs] = useState<string[]>([]);
  const [assignNote, setAssignNote] = useState<string>('');

  // Media upload progress/loading & preview modal
  const [uploadingMedia, setUploadingMedia] = useState<boolean>(false);
  const [isPreviewModalOpen, setIsPreviewModalOpen] = useState<boolean>(false);
  const [previewMediaIndex, setPreviewMediaIndex] = useState<number>(0);

  const handleOpenMediaPreview = (index: number) => {
    setPreviewMediaIndex(index);
    setIsPreviewModalOpen(true);
  };

  const selectedStepMappedStatus = useMemo<string | null>(() => {
    if (!statusFilter.startsWith('STEP:')) return null;
    const targetStepId = statusFilter.slice(5);
    const stepObj = workflowSteps.find((s) => s.id === targetStepId);
    if (
      stepObj?.mappedStatus &&
      stepObj.mappedStatus !== 'PENDING' &&
      stepObj.mappedStatus !== 'CHECKING'
    ) {
      return stepObj.mappedStatus;
    }
    return null;
  }, [statusFilter, workflowSteps]);

  const buildOrdersQuery = useCallback(
    (page: number) => {
      const params = new URLSearchParams({
        page: String(page),
        size: '30',
      });
      if (debouncedSearch) {
        params.set('keyword', debouncedSearch);
      }
      if (statusFilter !== 'ALL' && !statusFilter.startsWith('STEP:')) {
        params.set('status', statusFilter);
      } else if (selectedStepMappedStatus) {
        params.set('status', selectedStepMappedStatus);
      }
      return params.toString();
    },
    [debouncedSearch, statusFilter, selectedStepMappedStatus]
  );

  // Fetch DB-wide order stats
  const fetchOrderStats = useCallback(async () => {
    try {
      const response = await fetch('/api/v1/repair-orders/stats', {
        headers: getAuthHeaders(),
      });
      if (response.ok) {
        const result = await response.json();
        if (result?.data) {
          setOrderStats(result.data);
        }
      }
    } catch (e) {
      console.error('Lỗi tải thống kê đơn hàng:', e);
    }
  }, []);

  // Fetch orders với phân trang phía server (30 đơn/trang + nạp thêm khi cuộn)
  const fetchOrders = useCallback(async (isSilent = false) => {
    if (ordersAbortControllerRef.current) {
      ordersAbortControllerRef.current.abort();
    }
    const controller = new AbortController();
    ordersAbortControllerRef.current = controller;
    const reqSeq = ++ordersRequestSeqRef.current;

    if (!isSilent) setLoading(true);
    try {
      const response = await fetch(`/api/v1/repair-orders?${buildOrdersQuery(0)}`, {
        headers: getAuthHeaders(),
        signal: controller.signal,
      });
      if (reqSeq !== ordersRequestSeqRef.current) return;
      if (response.ok) {
        const result = await response.json();
        if (reqSeq !== ordersRequestSeqRef.current) return;
        if (result?.data?.content) {
          const content: RepairOrder[] = result.data.content;
          const totalPages = result.data.totalPages || 1;
          const totalElements = result.data.totalElements ?? content.length;
          const hasMore =
            content.length > 0 &&
            (typeof result.data.last === 'boolean' ? !result.data.last : totalPages > 1);
          setOrders(content);
          setServerTotalElements(totalElements);
          if (!debouncedSearch && statusFilter === 'ALL') {
            setTotalOrdersInDb(totalElements);
          }
          setServerPage(0);
          setHasMoreServerPages(hasMore);
          setVisibleCount(Math.max(30, content.length));
        } else if (Array.isArray(result?.data)) {
          setOrders(result.data);
          setServerTotalElements(result.data.length);
          if (!debouncedSearch && statusFilter === 'ALL') {
            setTotalOrdersInDb(result.data.length);
          }
          setServerPage(0);
          setHasMoreServerPages(false);
          setVisibleCount(Math.max(30, result.data.length));
        }
      } else {
        showToast('Không thể tải danh sách đơn hàng');
      }
    } catch (e: any) {
      if (e?.name === 'AbortError') return;
      if (reqSeq !== ordersRequestSeqRef.current) return;
      console.error(e);
      showToast('Lỗi kết nối server');
    } finally {
      if (!isSilent && ordersRequestSeqRef.current === reqSeq) {
        setLoading(false);
      }
    }
  }, [buildOrdersQuery, debouncedSearch, statusFilter, showToast]);

  const loadMoreOrders = useCallback(async () => {
    if (loadingMore || loading || !hasMoreServerPages) return;
    setLoadingMore(true);
    const nextPage = serverPage + 1;
    const reqSeq = ordersRequestSeqRef.current;
    try {
      const response = await fetch(`/api/v1/repair-orders?${buildOrdersQuery(nextPage)}`, {
        headers: getAuthHeaders(),
      });
      if (reqSeq !== ordersRequestSeqRef.current) return;
      if (response.ok) {
        const result = await response.json();
        if (reqSeq !== ordersRequestSeqRef.current) return;
        const incoming: RepairOrder[] = result?.data?.content || [];
        const totalPages = result?.data?.totalPages || 1;
        const totalElements =
          result?.data?.totalElements ?? serverTotalElements ?? incoming.length;
        const hasMore =
          incoming.length > 0 &&
          (typeof result?.data?.last === 'boolean'
            ? !result.data.last
            : nextPage + 1 < totalPages);
        setOrders((prev) => {
          const seen = new Set(prev.map((o) => o.id));
          return [...prev, ...incoming.filter((o) => !seen.has(o.id))];
        });
        setVisibleCount((prev) => prev + incoming.length);
        setServerPage(nextPage);
        setHasMoreServerPages(hasMore);
        setServerTotalElements(totalElements);
      } else {
        showToast('Không thể tải thêm đơn hàng');
      }
    } catch (e) {
      if (reqSeq !== ordersRequestSeqRef.current) return;
      console.error('Lỗi tải thêm đơn hàng:', e);
      showToast('Lỗi kết nối khi tải thêm đơn hàng');
    } finally {
      setLoadingMore(false);
    }
  }, [
    loadingMore,
    loading,
    hasMoreServerPages,
    serverPage,
    serverTotalElements,
    buildOrdersQuery,
    showToast,
  ]);

  // Fetch employees (for assignment dropdown)
  const fetchEmployees = useCallback(async () => {
    try {
      const response = await fetch('/api/v1/employees/repair-assignees', {
        headers: getAuthHeaders(),
      });
      if (response.ok) {
        const result = await response.json();
        if (result?.data?.content) {
          setEmployees(result.data.content);
        } else if (Array.isArray(result?.data)) {
          setEmployees(result.data);
        }
      } else {
        setEmployees([]);
        showToast(response.status === 403
          ? 'Bạn không có quyền tải danh sách kỹ thuật viên'
          : 'Không thể tải danh sách kỹ thuật viên');
      }
    } catch (e) {
      console.error(e);
      setEmployees([]);
      showToast('Lỗi kết nối khi tải danh sách kỹ thuật viên');
    }
  }, [showToast]);

  const canAssign = React.useMemo(() => hasPermission(currentUser ?? null, 'REPAIR_ASSIGN'), [currentUser]);

  // Tải danh sách bước quy trình sửa chữa
  const fetchWorkflowSteps = useCallback(async () => {
    const res = await getRepairWorkflowSteps(false);
    if (res.success && res.data && res.data.length > 0) {
      setWorkflowSteps(res.data);
    }
  }, []);

  // Tải bước quy trình & thống kê tổng quan 1 lần khi mount
  useEffect(() => {
    void fetchWorkflowSteps();
    void fetchOrderStats();
  }, [fetchWorkflowSteps, fetchOrderStats]);

  // Tải danh sách đơn hàng khi bộ lọc / tìm kiếm server thay đổi
  useEffect(() => {
    void fetchOrders();
  }, [fetchOrders]);

  // Hủy request đang chạy khi unmount
  useEffect(() => {
    return () => {
      if (ordersAbortControllerRef.current) {
        ordersAbortControllerRef.current.abort();
      }
    };
  }, []);

  // Tải danh sách kỹ thuật viên nếu có quyền phân công
  useEffect(() => {
    if (canAssign) {
      fetchEmployees();
    }
  }, [canAssign, fetchEmployees]);

  // Fetch timeline of selected order
  const fetchTimeline = async (orderId: string) => {
    setLoadingTimeline(true);
    try {
      const response = await fetch(`/api/v1/repair-orders/${orderId}/timeline`, {
        headers: getAuthHeaders(),
      });
      if (response.ok) {
        const result = await response.json();
        if (result?.data) {
          setTimeline(result.data);
        }
      }
    } catch (e) {
      console.error(e);
    } finally {
      setLoadingTimeline(false);
    }
  };

  // Select order and open detail pane
  const handleSelectOrder = (order: RepairOrder) => {
    setSelectedOrder(order);
    fetchTimeline(order.id);
  };

  const refreshSelectedOrder = useCallback(async () => {
    if (!selectedOrder) return;
    try {
      const res = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const result = await res.json();
        if (result?.data) setSelectedOrder(result.data);
      }
      fetchTimeline(selectedOrder.id);
      fetchOrders(true);
      void fetchOrderStats();
    } catch (e) {
      console.error(e);
    }
  }, [selectedOrder, fetchOrders, fetchOrderStats]);

  // Status mapping to label, CSS class, and configured hex color
  const getStatusMeta = useCallback(
    (statusOrOrder: string | RepairOrder): { label: string; color: string; hexColor?: string } => {
      const isObj = typeof statusOrOrder !== 'string';
      const status = isObj ? statusOrOrder.status : statusOrOrder;
      const stepId = isObj ? statusOrOrder.workflowStepId : null;
      const stepName = isObj ? statusOrOrder.workflowStepName : null;
      const stepColor = isObj ? statusOrOrder.workflowStepColor : null;

      const matchedStep =
        (stepId ? workflowSteps.find((s) => s.id === stepId) : undefined) ||
        workflowSteps.find((s) => s.mappedStatus === status);

      const fallback = (() => {
        switch ((status || '').toUpperCase()) {
          case 'PENDING':
            return { label: 'Chưa kiểm tra', color: 'status-pending' };
          case 'WAITING_FOR_CHECK':
            return { label: 'Chờ kiểm tra', color: 'status-waiting' };
          case 'CHECKING':
            return { label: 'Đang kiểm tra', color: 'status-checking' };
          case 'CHECKED':
            return { label: 'Đã kiểm tra', color: 'status-checked' };
          case 'IN_PROGRESS':
            return { label: 'Đang sửa', color: 'status-inprogress' };
          case 'COMPLETED':
            return { label: 'Hoàn thành', color: 'status-completed' };
          case 'DELIVERED':
            return { label: 'Có thể hoàn thành', color: 'status-delivered' };
          case 'CANCELLED':
            return { label: 'Đã hủy', color: 'status-cancelled' };
          case 'RETURNED':
            return { label: 'Đã trả hàng', color: 'status-returned' };
          default:
            return { label: status || 'Chưa xác định', color: 'status-default' };
        }
      })();

      return {
        label: stepName?.trim() || matchedStep?.name || fallback.label,
        color: fallback.color,
        hexColor: stepColor || matchedStep?.color,
      };
    },
    [workflowSteps]
  );

  // Filter orders
  const filteredOrders = orders.filter((order) => {
    const term = searchTerm.toLowerCase();
    const matchesSearch =
      order.orderCode.toLowerCase().includes(term) ||
      order.deviceName.toLowerCase().includes(term) ||
      order.customerName.toLowerCase().includes(term) ||
      (order.customerPhone && order.customerPhone.includes(term)) ||
      (order.serialNumber && order.serialNumber.toLowerCase().includes(term)) ||
      order.devices.some((d) => d.serialNumber && d.serialNumber.toLowerCase().includes(term));

    let matchesStatus = true;
    if (statusFilter !== 'ALL') {
      if (statusFilter.startsWith('STEP:')) {
        const targetStepId = statusFilter.slice(5);
        const stepObj = workflowSteps.find((s) => s.id === targetStepId);
        if (order.workflowStepId) {
          matchesStatus = order.workflowStepId === targetStepId;
        } else if (stepObj) {
          const normalized =
            order.status === 'WAITING_FOR_CHECK'
              ? 'PENDING'
              : order.status === 'CHECKED'
                ? 'CHECKING'
                : order.status;
          matchesStatus = normalized === stepObj.mappedStatus;
        } else {
          matchesStatus = false;
        }
      } else {
        matchesStatus = order.status === statusFilter;
      }
    }

    const matchesWarranty =
      warrantyFilter === 'ALL' ||
      (warrantyFilter === 'WARRANTY' && order.devices.some((d) => d.underWarranty)) ||
      (warrantyFilter === 'NO_WARRANTY' && order.devices.every((d) => !d.underWarranty));

    let matchesDate = true;
    if (dateFilter) {
      const orderDate = new Date(order.createdAt).toISOString().split('T')[0];
      matchesDate = orderDate === dateFilter;
    }

    return matchesSearch && matchesStatus && matchesWarranty && matchesDate;
  });

  // Displayed orders sliced by visibleCount for infinite scrolling
  const displayedOrders = filteredOrders.slice(0, visibleCount);

  // Handle infinite scroll event on orders list container
  const handleScrollList = (e: React.UIEvent<HTMLDivElement>) => {
    const { scrollTop, scrollHeight, clientHeight } = e.currentTarget;
    if (scrollTop + clientHeight >= scrollHeight - 80) {
      if (visibleCount < filteredOrders.length) {
        setVisibleCount((prev) => Math.min(prev + 30, filteredOrders.length));
      } else if (hasMoreServerPages && !loadingMore && !loading) {
        void loadMoreOrders();
      }
    }
  };

  // Form device handler (1 biến tần / đơn)
  const handleDeviceChange = (index: number, key: keyof Omit<RepairDevice, 'id'>, val: any) => {
    const updated = [...formDevices];
    updated[index] = { ...updated[index], [key]: val };
    setFormDevices(updated);
  };

  // Debounce searching active customers for Create Order picker
  useEffect(() => {
    if (!isCreateModalOpen || !canViewCustomers || customerMode !== 'SELECT') return;
    const timer = setTimeout(async () => {
      setIsSearchingCustomers(true);
      const res = await getCustomers({
        keyword: customerSearch,
        active: true,
        size: 10,
      });
      if (res.success && res.data) {
        setCustomerOptions(res.data.content);
      }
      setIsSearchingCustomers(false);
    }, 300);
    return () => clearTimeout(timer);
  }, [isCreateModalOpen, canViewCustomers, customerMode, customerSearch]);

  // Quick create customer
  const handleQuickCreateCustomer = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanName = normalizeCustomerName(quickName, quickType);
    if (!cleanName) {
      showToast('Vui lòng nhập tên khách hàng');
      return;
    }
    setQuickCreating(true);
    const res = await createCustomer({
      customerName: cleanName,
      type: quickType,
      phone: quickPhone.trim() || null,
    });
    setQuickCreating(false);
    if (res.success && res.data) {
      showToast('Tạo khách hàng thành công!');
      setSelectedCustomer(res.data);
      setIsQuickCreateOpen(false);
      setQuickName('');
      setQuickPhone('');
    } else {
      showToast(res.message || 'Lỗi tạo khách hàng');
    }
  };

  // Open Create Modal
  const openCreateModal = () => {
    setCustomerMode('SELECT');
    setSelectedCustomer(null);
    setCustomerSearch('');
    setCustomerOptions([]);
    setCustomerName('');
    setCustomerPhone('');
    setFormDevices([
      { deviceName: '', deviceType: '', serialNumber: '', underWarranty: false, warrantyExpiry: '', description: '' },
    ]);
    setIsCreateModalOpen(true);
  };

  // Create Order API
  const handleCreateOrder = async (e: React.FormEvent) => {
    e.preventDefault();
    if (customerMode === 'SELECT') {
      if (!selectedCustomer) {
        showToast('Vui lòng chọn khách hàng');
        return;
      }
    } else {
      if (!customerName.trim()) {
        showToast('Vui lòng nhập tên khách hàng');
        return;
      }
    }
    if (formDevices.some((d) => !d.deviceName.trim())) {
      showToast('Vui lòng điền tên biến tần');
      return;
    }
    const primaryDevice = formDevices[0];
    if (!primaryDevice?.serialNumber?.trim()) {
      showToast('Vui lòng nhập số Serial (S/N) của biến tần để tạo mã QR');
      return;
    }

    const payload: any = {
      devices: [
        {
          ...primaryDevice,
          deviceName: primaryDevice.deviceName.trim(),
          deviceType: primaryDevice.deviceType?.trim() || undefined,
          serialNumber: primaryDevice.serialNumber.trim(),
          warrantyExpiry: primaryDevice.underWarranty && primaryDevice.warrantyExpiry ? primaryDevice.warrantyExpiry : undefined,
        },
      ],
    };

    if (customerMode === 'SELECT' && selectedCustomer) {
      payload.customerId = selectedCustomer.id;
    } else {
      payload.customerName = customerName.trim();
      if (customerPhone.trim()) {
        payload.customerPhone = customerPhone.trim();
      }
    }

    try {
      const response = await fetch('/api/v1/repair-orders', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify(payload),
      });

      if (response.ok) {
        const result = await response.json().catch(() => null);
        showToast('Tạo đơn hàng và mã QR biến tần thành công!');
        setIsCreateModalOpen(false);
        if (result?.data) {
          setSelectedOrder(result.data);
          setCreatedOrderForQr(result.data);
        }
        fetchOrders();
        void fetchOrderStats();
      } else {
        const errData = await response.json();
        showToast(`Lỗi: ${errData.message || 'Không tạo được đơn'}`);
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi tạo đơn');
    }
  };

  // Open Edit Modal
  const openEditModal = (order: RepairOrder) => {
    setCustomerName(order.customerName);
    setCustomerPhone(order.customerPhone || '');
    setFormDevices(
      order.devices.length > 0
        ? [
            {
              deviceName: order.devices[0].deviceName,
              deviceType: order.devices[0].deviceType || '',
              serialNumber: order.devices[0].serialNumber || order.serialNumber || '',
              underWarranty: order.devices[0].underWarranty,
              warrantyExpiry: order.devices[0].warrantyExpiry ? order.devices[0].warrantyExpiry.split('T')[0] : '',
              description: order.devices[0].description || '',
              assignedTo: order.devices[0].assignedTo,
            },
          ]
        : [
            {
              deviceName: order.deviceName || '',
              deviceType: '',
              serialNumber: order.serialNumber || '',
              underWarranty: false,
              warrantyExpiry: '',
              description: order.description || '',
            },
          ]
    );
    setIsEditModalOpen(true);
  };

  // Update Order API
  const handleUpdateOrder = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedOrder) return;

    try {
      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          customerName: customerName.trim(),
          customerPhone: customerPhone.trim() || undefined,
          devices: formDevices.map((d) => ({
            ...d,
            warrantyExpiry: d.underWarranty && d.warrantyExpiry ? d.warrantyExpiry : undefined,
          })),
          note: 'Cập nhật từ Web Admin',
        }),
      });

      if (response.ok) {
        showToast('Cập nhật đơn sửa chữa thành công!');
        setIsEditModalOpen(false);
        // Refresh selected order details
        const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
          headers: getAuthHeaders(),
        });
        if (refreshedOrder.ok) {
          const result = await refreshedOrder.json();
          if (result?.data) setSelectedOrder(result.data);
        }
        fetchOrders(true);
      } else {
        const errData = await response.json();
        showToast(`Lỗi: ${errData.message || 'Không cập nhật được đơn'}`);
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi cập nhật đơn');
    }
  };

  const clearStatusPhotos = useCallback(() => {
    setStatusPhotos((prev) => {
      prev.forEach((p) => URL.revokeObjectURL(p.previewUrl));
      return [];
    });
  }, []);

  const openStatusModal = useCallback(() => {
    if (!selectedOrder) return;
    clearStatusPhotos();
    setStatusNote('');
    const matchedStep =
      (selectedOrder.workflowStepId
        ? workflowSteps.find((s) => s.id === selectedOrder.workflowStepId)
        : undefined) ||
      workflowSteps.find((s) => s.mappedStatus === selectedOrder.status) ||
      workflowSteps[0];
    setSelectedWorkflowStepId(matchedStep?.id || '');
    setNewStatus(matchedStep?.mappedStatus || selectedOrder.status);
    setIsStatusModalOpen(true);
  }, [selectedOrder, workflowSteps, clearStatusPhotos]);

  const closeStatusModal = useCallback(() => {
    if (updatingStatus) return;
    clearStatusPhotos();
    setIsStatusModalOpen(false);
  }, [updatingStatus, clearStatusPhotos]);

  const handleSelectStatusPhotos = (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = e.target.files;
    if (!files || files.length === 0) return;
    const added: { id: string; file: File; previewUrl: string; caption: string; mediaType: 'IMAGE' | 'VIDEO' }[] = [];
    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      const check = validateStatusMediaFile(file);
      if (!check.ok) {
        showToast(check.error);
        continue;
      }
      added.push({
        id: `${Date.now()}-${i}-${Math.random().toString(36).slice(2, 8)}`,
        file,
        previewUrl: URL.createObjectURL(file),
        caption: '',
        mediaType: check.mediaType,
      });
    }
    if (added.length > 0) {
      setStatusPhotos((prev) => [...prev, ...added]);
    }
    e.target.value = '';
  };

  const handleRemoveStatusPhoto = (photoId: string) => {
    setStatusPhotos((prev) => {
      const target = prev.find((p) => p.id === photoId);
      if (target) URL.revokeObjectURL(target.previewUrl);
      return prev.filter((p) => p.id !== photoId);
    });
  };

  // Update Status API (with workflow step & status photos)
  const handleUpdateStatus = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedOrder || updatingStatus) return;

    const chosenStep = workflowSteps.find((s) => s.id === selectedWorkflowStepId);
    const targetStatus = chosenStep?.mappedStatus || newStatus;
    if (!targetStatus) {
      showToast('Vui lòng chọn bước quy trình / trạng thái cần cập nhật');
      return;
    }

    setUpdatingStatus(true);
    try {
      // 1. Tải các ảnh/video đính kèm của lần cập nhật trạng thái này (nếu có)
      const uploadedMediaIds: string[] = [];
      for (const item of statusPhotos) {
        const uploadRes = await uploadRepairStatusMedia(
          selectedOrder.id,
          item.file,
          item.caption.trim() || chosenStep?.name || undefined,
          item.mediaType
        );
        if (!uploadRes.success || !uploadRes.data?.id) {
          showToast(uploadRes.message || `Không thể tải lên tệp "${item.file.name}"`);
          setUpdatingStatus(false);
          return;
        }
        uploadedMediaIds.push(uploadRes.data.id);
      }

      // 2. Gọi API cập nhật trạng thái kèm workflowStepId và mediaIds
      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}/status`, {
        method: 'PATCH',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          status: targetStatus,
          workflowStepId: chosenStep?.id || undefined,
          note: statusNote.trim() || undefined,
          mediaIds: uploadedMediaIds.length > 0 ? uploadedMediaIds : undefined,
        }),
      });

      const resJson = await response.json().catch(() => null);
      if (response.ok) {
        showToast(
          uploadedMediaIds.length > 0
            ? `Cập nhật trạng thái kèm ${uploadedMediaIds.length} ảnh thành công!`
            : 'Cập nhật trạng thái thành công!'
        );
        clearStatusPhotos();
        setIsStatusModalOpen(false);
        setStatusNote('');
        if (resJson?.data) {
          setSelectedOrder(resJson.data);
        } else {
          const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
            headers: getAuthHeaders(),
          });
          if (refreshedOrder.ok) {
            const result = await refreshedOrder.json();
            if (result?.data) setSelectedOrder(result.data);
          }
        }
        fetchTimeline(selectedOrder.id);
        fetchOrders(true);
        void fetchOrderStats();
      } else {
        showToast(resJson?.message || 'Cập nhật trạng thái thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi cập nhật trạng thái');
    } finally {
      setUpdatingStatus(false);
    }
  };

  // Open Assign Modal
  const openAssignModal = () => {
    if (!selectedOrder) return;
    setSelectedTechs(selectedOrder.assignees.map((a) => a.id));
    setAssignNote('');
    setIsAssignModalOpen(true);
    fetchEmployees();
  };

  // Assign Technicians API
  const handleAssignTechs = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedOrder) return;

    try {
      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}/assign`, {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          technicianIds: selectedTechs,
          note: assignNote.trim() || undefined,
        }),
      });

      if (response.ok) {
        showToast('Phân công nhân viên thành công!');
        setIsAssignModalOpen(false);
        // Refresh selected order and timeline
        const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
          headers: getAuthHeaders(),
        });
        if (refreshedOrder.ok) {
          const result = await refreshedOrder.json();
          if (result?.data) setSelectedOrder(result.data);
        }
        fetchTimeline(selectedOrder.id);
        fetchOrders(true);
      } else {
        showToast('Phân công nhân viên thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi phân công');
    }
  };

  // Cancel Order API
  const handleCancelOrder = async () => {
    if (!selectedOrder) return;
    const reason = prompt('Nhập lý do hủy đơn:');
    if (reason === null) return; // User pressed Cancel

    try {
      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}/cancel?reason=${encodeURIComponent(reason)}`, {
        method: 'PATCH',
        headers: getAuthHeaders(),
      });

      if (response.ok) {
        showToast('Hủy đơn hàng thành công!');
        // Refresh
        const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
          headers: getAuthHeaders(),
        });
        if (refreshedOrder.ok) {
          const result = await refreshedOrder.json();
          if (result?.data) setSelectedOrder(result.data);
        }
        fetchTimeline(selectedOrder.id);
        fetchOrders(true);
        void fetchOrderStats();
      } else {
        showToast('Hủy đơn hàng thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi hủy đơn');
    }
  };

  // Delete Order API
  const handleDeleteOrder = async () => {
    if (!selectedOrder) return;
    if (!confirm(`Bạn có chắc chắn muốn xóa đơn sửa chữa ${selectedOrder.orderCode}?`)) return;

    try {
      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
        method: 'DELETE',
        headers: getAuthHeaders(),
      });

      if (response.ok) {
        showToast('Xóa đơn hàng thành công!');
        setSelectedOrder(null);
        fetchOrders();
        void fetchOrderStats();
      } else {
        showToast('Xóa đơn hàng thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi xóa đơn');
    }
  };

  // Media file upload handler
  const handleUploadMedia = async (e: React.ChangeEvent<HTMLInputElement>) => {
    if (!selectedOrder || !e.target.files || e.target.files.length === 0) return;
    const file = e.target.files[0];
    const isVideo = file.type.startsWith('video/') || /\.(mp4|mov|webm|avi|mkv|3gp)$/i.test(file.name);
    const isImage = file.type.startsWith('image/') || /\.(jpg|jpeg|png|gif|webp|heic|heif)$/i.test(file.name);
    const isDoc = file.type.startsWith('application/') || file.type.startsWith('text/') || /\.(pdf|doc|docx|xls|xlsx|ppt|pptx|txt|zip|rar|7z|csv)$/i.test(file.name);

    if (!isImage && !isVideo && !isDoc) {
      showToast('Chỉ hỗ trợ file hình ảnh, video hoặc tài liệu hợp lệ');
      return;
    }

    let mediaType: 'IMAGE' | 'VIDEO' | 'DOCUMENT' = 'IMAGE';
    if (isVideo) mediaType = 'VIDEO';
    else if (isDoc && !isImage) mediaType = 'DOCUMENT';

    setUploadingMedia(true);
    try {
      const formData = new FormData();
      formData.append('file', file);

      const response = await fetch(`/api/v1/repair-orders/${selectedOrder.id}/media?type=${mediaType}&caption=${encodeURIComponent(file.name)}`, {
        method: 'POST',
        headers: getAuthHeaders(), // Note: fetch multipart requires NO Content-Type header so browser inserts it with boundary
        body: formData,
      });

      if (response.ok) {
        showToast('Tải lên thành công!');
        // Refresh selected order
        const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
          headers: getAuthHeaders(),
        });
        if (refreshedOrder.ok) {
          const result = await refreshedOrder.json();
          if (result?.data) setSelectedOrder(result.data);
        }
      } else {
        showToast('Tải lên thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi tải lên phương tiện');
    } finally {
      setUploadingMedia(false);
    }
  };

  // Delete Media API
  const handleDeleteMedia = async (mediaId: string) => {
    if (!selectedOrder) return;
    if (!confirm('Bạn muốn xóa tệp đính kèm này?')) return;

    try {
      const response = await fetch(`/api/v1/repair-orders/media/${mediaId}`, {
        method: 'DELETE',
        headers: getAuthHeaders(),
      });

      if (response.ok) {
        showToast('Đã xóa phương tiện!');
        // Refresh selected order
        const refreshedOrder = await fetch(`/api/v1/repair-orders/${selectedOrder.id}`, {
          headers: getAuthHeaders(),
        });
        if (refreshedOrder.ok) {
          const result = await refreshedOrder.json();
          if (result?.data) setSelectedOrder(result.data);
        }
      } else {
        showToast('Xóa phương tiện thất bại');
      }
    } catch (err) {
      console.error(err);
      showToast('Lỗi kết nối khi xóa phương tiện');
    }
  };

  return (
    <div className="orders-container">
      {/* 2-Column Layout: Left Side List, Right Side Detail */}
      <div className="orders-layout">
        {/* Left Column: Filter + List */}
        <div className="orders-list-panel">
          {/* Header Stats */}
          <div className="orders-summary-bar">
            <div className="summary-stat">
              <span className="summary-val">
                {orderStats
                  ? orderStats.totalOrders
                  : totalOrdersInDb !== null
                    ? Math.max(totalOrdersInDb, orders.length)
                    : orders.length}
              </span>
              <span className="summary-lbl">Tổng số đơn</span>
            </div>
            <div className="summary-stat">
              <span className="summary-val status-color-pending">
                {orderStats
                  ? orderStats.pendingOrders
                  : orders.filter((o) => o.status === 'PENDING' || o.status === 'WAITING_FOR_CHECK').length}
              </span>
              <span className="summary-lbl">Chưa kiểm tra</span>
            </div>
            <div className="summary-stat">
              <span className="summary-val status-color-inprogress">
                {orderStats
                  ? orderStats.inProgressOrders
                  : orders.filter((o) => o.status === 'IN_PROGRESS').length}
              </span>
              <span className="summary-lbl">Đang sửa</span>
            </div>
            <div className="summary-stat">
              <span className="summary-val status-color-completed">
                {orderStats
                  ? orderStats.completedOrders
                  : orders.filter((o) => o.status === 'COMPLETED').length}
              </span>
              <span className="summary-lbl">Hoàn thành</span>
            </div>
          </div>

          <OrderListPanel
            searchTerm={searchTerm}
            setSearchTerm={setSearchTerm}
            statusFilter={statusFilter}
            setStatusFilter={setStatusFilter}
            warrantyFilter={warrantyFilter}
            setWarrantyFilter={setWarrantyFilter}
            dateFilter={dateFilter}
            setDateFilter={setDateFilter}
            setVisibleCount={setVisibleCount}
            openCreateModal={openCreateModal}
            listWrapperRef={listWrapperRef}
            handleScrollList={handleScrollList}
            loading={loading}
            displayedOrders={displayedOrders}
            filteredOrders={filteredOrders}
            selectedOrder={selectedOrder}
            handleSelectOrder={handleSelectOrder}
            getStatusMeta={getStatusMeta}
            visibleCount={visibleCount}
            hasMoreServerPages={hasMoreServerPages}
            loadingMore={loadingMore}
            loadedOrdersCount={orders.length}
            serverTotalElements={serverTotalElements}
            onLoadMore={loadMoreOrders}
            workflowSteps={workflowSteps}
            canManageWorkflow={canManageWorkflow}
            onOpenWorkflowConfig={() => setIsWorkflowConfigOpen(true)}
          />
        </div>

        {/* Right Column: Detail Pane */}
        <div className="orders-detail-panel">
          {selectedOrder ? (
            <OrderDetailPanel
              selectedOrder={selectedOrder}
              isManager={isManager}
              currentUser={currentUser}
              openEditModal={openEditModal}
              handleDeleteOrder={handleDeleteOrder}
              getStatusMeta={getStatusMeta}
              setNewStatus={setNewStatus}
              setIsStatusModalOpen={setIsStatusModalOpen}
              onOpenStatusModal={openStatusModal}
              workflowSteps={workflowSteps}
              openAssignModal={openAssignModal}
              handleUploadMedia={handleUploadMedia}
              uploadingMedia={uploadingMedia}
              handleOpenMediaPreview={handleOpenMediaPreview}
              handleDeleteMedia={handleDeleteMedia}
              loadingTimeline={loadingTimeline}
              timeline={timeline}
              handleCancelOrder={handleCancelOrder}
              onClose={() => setSelectedOrder(null)}
              onRefreshOrder={refreshSelectedOrder}
              showToast={showToast}
            />
          ) : (
            <div className="detail-empty-state">
              <Wrench size={48} className="empty-icon" />
              <h3>Chọn một đơn hàng / biến tần</h3>
              <p>Chọn đơn hàng từ danh sách bên trái để xem thông tin chi tiết, mã QR biến tần (S/N), timeline vòng đời và tệp đính kèm.</p>
            </div>
          )}
        </div>
      </div>

      {/* CREATE MODAL */}
      {isCreateModalOpen && (
        <div className="orders-modal-overlay">
          <div className="orders-modal-card large">
            <div className="modal-header">
              <h3>Tạo đơn hàng & Quản lý biến tần mới</h3>
              <button className="close-modal-btn" onClick={() => setIsCreateModalOpen(false)}>
                <X size={20} />
              </button>
            </div>
            {canAction('REPAIR_CREATE') && (<form onSubmit={handleCreateOrder} className="modal-form">
              <div className="form-section-title flex-header">
                <span>Thông tin khách hàng</span>
                {canManageCustomers && customerMode === 'SELECT' && (
                  (canAction('CUSTOMER_CREATE') && (<button
                    type="button"
                    className="btn-add-device-row"
                    onClick={() => setIsQuickCreateOpen(true)}
                  >
                    <Plus size={13} />
                    Tạo nhanh khách hàng
                  </button>))
                )}
              </div>

              <div className="customer-picker-container" style={{ marginBottom: '16px' }}>
                {canViewCustomers && (
                  <div className="customer-picker-mode-switch">
                    <button
                      type="button"
                      className={`customer-picker-mode-btn ${customerMode === 'SELECT' ? 'active' : ''}`}
                      onClick={() => setCustomerMode('SELECT')}
                    >
                      Chọn hồ sơ khách hàng (Khuyên dùng)
                    </button>
                    <button
                      type="button"
                      className={`customer-picker-mode-btn ${customerMode === 'MANUAL' ? 'active' : ''}`}
                      onClick={() => setCustomerMode('MANUAL')}
                    >
                      Nhập thủ công (Không liên kết)
                    </button>
                  </div>
                )}

                {canViewCustomers && customerMode === 'SELECT' ? (
                  selectedCustomer ? (
                    <div className="customer-selected-card">
                      <div className="customer-selected-info">
                        <div className="customer-selected-name">
                          {selectedCustomer.customerName}
                          <span style={{ marginLeft: '8px', fontSize: '0.72rem', background: '#dbeafe', color: '#1e40af', padding: '2px 6px', borderRadius: '4px' }}>
                            {selectedCustomer.type === 'COMPANY' ? 'Doanh nghiệp' : 'Cá nhân'}
                          </span>
                        </div>
                        <div className="customer-selected-meta">
                          <span>Mã: {selectedCustomer.customerCode.slice(0, 16)}...</span>
                          {selectedCustomer.phone && <span>• SĐT: {selectedCustomer.phone}</span>}
                          {selectedCustomer.email && <span>• Email: {selectedCustomer.email}</span>}
                        </div>
                      </div>
                      <button
                        type="button"
                        className="btn-icon-action"
                        onClick={() => setSelectedCustomer(null)}
                        title="Đổi khách hàng khác"
                      >
                        <X size={16} />
                      </button>
                    </div>
                  ) : (
                    <div>
                      <div style={{ position: 'relative' }}>
                        <input
                          type="text"
                          placeholder="Gõ tên, mã khách, SĐT để tìm hồ sơ..."
                          value={customerSearch}
                          onChange={(e) => setCustomerSearch(e.target.value)}
                          style={{
                            width: '100%',
                            padding: '8px 12px 8px 32px',
                            border: '1px solid #cbd5e1',
                            borderRadius: '6px',
                            fontSize: '0.85rem',
                          }}
                        />
                        <Search size={15} style={{ position: 'absolute', left: 10, top: 10, color: '#94a3b8' }} />
                        {isSearchingCustomers && (
                          <RefreshCw size={14} className="animate-spin" style={{ position: 'absolute', right: 10, top: 10, color: '#94a3b8' }} />
                        )}
                      </div>

                      <div className="customer-picker-results" style={{ marginTop: '6px' }}>
                        {customerOptions.length === 0 ? (
                          <div style={{ padding: '12px', textAlign: 'center', color: '#94a3b8', fontSize: '0.82rem' }}>
                            {isSearchingCustomers ? 'Đang tìm kiếm...' : 'Nhập từ khóa tìm kiếm hồ sơ khách hàng'}
                          </div>
                        ) : (
                          customerOptions.map((c) => (
                            <div
                              key={c.id}
                              className="customer-picker-item"
                              onClick={() => setSelectedCustomer(c)}
                            >
                              <div>
                                <div style={{ fontWeight: 600 }}>{c.customerName}</div>
                                <div style={{ fontSize: '0.75rem', color: '#64748b' }}>
                                  {c.customerCode.slice(0, 15)}... {c.phone ? `• SĐT: ${c.phone}` : ''}
                                </div>
                              </div>
                              <span style={{ fontSize: '0.75rem', color: '#2563eb', fontWeight: 600 }}>Chọn</span>
                            </div>
                          ))
                        )}
                      </div>
                    </div>
                  )
                ) : (
                  <div className="form-row-grid" style={{ marginTop: '4px' }}>
                    <div className="form-group">
                      <label>Tên khách hàng *</label>
                      <input
                        type="text"
                        required
                        value={customerName}
                        onChange={(e) => setCustomerName(e.target.value)}
                        placeholder="Nguyễn Văn A"
                      />
                    </div>
                    <div className="form-group">
                      <label>Số điện thoại</label>
                      <input
                        type="text"
                        value={customerPhone}
                        onChange={(e) => setCustomerPhone(e.target.value)}
                        placeholder="0901234567"
                      />
                    </div>
                  </div>
                )}
              </div>

              <div className="form-section-title flex-header">
                <span>Thông tin biến tần (1 máy / đơn — Mã QR tạo theo số S/N)</span>
              </div>

              <div className="modal-devices-scroll">
                {formDevices.slice(0, 1).map((device, idx) => (
                  <div key={idx} className="device-form-item">
                    <div className="form-row-grid">
                      <div className="form-group">
                        <label>Tên biến tần *</label>
                        <input
                          type="text"
                          required
                          value={device.deviceName}
                          onChange={(e) => handleDeviceChange(idx, 'deviceName', e.target.value)}
                          placeholder="Biến tần Delta VFD-M"
                        />
                      </div>
                      <div className="form-group">
                        <label>Model / Loại biến tần</label>
                        <input
                          type="text"
                          value={device.deviceType}
                          onChange={(e) => handleDeviceChange(idx, 'deviceType', e.target.value)}
                          placeholder="VFD015M21A"
                        />
                      </div>
                      <div className="form-group">
                        <label>Số Serial (S/N — Mã QR) *</label>
                        <input
                          type="text"
                          required
                          value={device.serialNumber}
                          onChange={(e) => handleDeviceChange(idx, 'serialNumber', e.target.value)}
                          placeholder="SN12345678"
                        />
                      </div>
                    </div>
                    <div className="form-row-grid items-center">
                      <div className="form-group-checkbox">
                        <input
                          type="checkbox"
                          id={`warranty-${idx}`}
                          checked={device.underWarranty}
                          onChange={(e) => handleDeviceChange(idx, 'underWarranty', e.target.checked)}
                        />
                        <label htmlFor={`warranty-${idx}`}>Hỗ trợ bảo hành</label>
                      </div>
                      {device.underWarranty && (
                        <div className="form-group">
                          <label>Hạn bảo hành</label>
                          <input
                            type="date"
                            value={device.warrantyExpiry}
                            onChange={(e) => handleDeviceChange(idx, 'warrantyExpiry', e.target.value)}
                          />
                        </div>
                      )}
                    </div>
                    <div className="form-group">
                      <label>Mô tả lỗi / Yêu cầu sửa chữa</label>
                      <textarea
                        value={device.description}
                        onChange={(e) => handleDeviceChange(idx, 'description', e.target.value)}
                        placeholder="Thiết bị báo lỗi OC khi tăng tốc..."
                        rows={2}
                      />
                    </div>
                  </div>
                ))}
              </div>

              <div className="modal-actions-footer">
                <button type="button" className="btn-cancel" onClick={() => setIsCreateModalOpen(false)}>
                  Hủy
                </button>
                <button type="submit" className="btn-submit">
                  Tạo đơn hàng
                </button>
              </div>
            </form>) }
          </div>
        </div>
      )}

      {/* QUICK CREATE CUSTOMER MODAL */}
      {isQuickCreateOpen && (
        <div className="orders-modal-overlay" style={{ zIndex: 1100 }}>
          <div className="orders-modal-card" style={{ maxWidth: '480px' }}>
            <div className="modal-header">
              <h3>
                <Plus size={18} />
                Tạo nhanh khách hàng
              </h3>
              <button
                type="button"
                className="close-modal-btn"
                onClick={() => !quickCreating && setIsQuickCreateOpen(false)}
              >
                <X size={18} />
              </button>
            </div>
            {canAction('CUSTOMER_CREATE') && (<form onSubmit={handleQuickCreateCustomer} className="modal-form">
              <div className="form-group">
                <label>Tên khách hàng / Đơn vị *</label>
                <input
                  type="text"
                  required
                  maxLength={100}
                  placeholder="VD: Công ty TNHH ABC hoặc Anh Tuấn"
                  value={quickName}
                  autoComplete="off"
                  autoCorrect="off"
                  autoCapitalize="none"
                  spellCheck={false}
                  onChange={(e) => setQuickName(e.target.value)}
                  onBlur={() => setQuickName((prev) => normalizeCustomerName(prev, quickType))}
                />
              </div>

              <div className="form-row-grid">
                <div className="form-group">
                  <label>Phân loại *</label>
                  <select
                    value={quickType}
                    onChange={(e) => setQuickType(e.target.value as any)}
                  >
                    <option value="INDIVIDUAL">Cá nhân</option>
                    <option value="COMPANY">Doanh nghiệp</option>
                  </select>
                </div>
                <div className="form-group">
                  <label>Số điện thoại</label>
                  <input
                    type="text"
                    maxLength={20}
                    placeholder="VD: 0901234567"
                    value={quickPhone}
                    onChange={(e) => setQuickPhone(e.target.value)}
                  />
                </div>
              </div>

              <div className="modal-actions-footer" style={{ marginTop: '16px' }}>
                <button
                  type="button"
                  className="btn-cancel"
                  disabled={quickCreating}
                  onClick={() => setIsQuickCreateOpen(false)}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  className="btn-submit"
                  disabled={quickCreating || !quickName.trim()}
                >
                  {quickCreating && <RefreshCw size={14} className="animate-spin" />}
                  Tạo và chọn ngay
                </button>
              </div>
            </form>) }
          </div>
        </div>
      )}

      {/* EDIT MODAL */}
      {isEditModalOpen && (
        <div className="orders-modal-overlay">
          <div className="orders-modal-card large">
            <div className="modal-header">
              <h3>Chỉnh sửa đơn sửa chữa</h3>
              <button className="close-modal-btn" onClick={() => setIsEditModalOpen(false)}>
                <X size={20} />
              </button>
            </div>
            {canAction('REPAIR_UPDATE') && (<form onSubmit={handleUpdateOrder} className="modal-form">
              <div className="form-section-title">Thông tin khách hàng</div>
              <div className="form-row-grid">
                <div className="form-group">
                  <label>Tên khách hàng *</label>
                  <input
                    type="text"
                    required
                    value={customerName}
                    onChange={(e) => setCustomerName(e.target.value)}
                    placeholder="Nguyễn Văn A"
                  />
                </div>
                <div className="form-group">
                  <label>Số điện thoại</label>
                  <input
                    type="text"
                    value={customerPhone}
                    onChange={(e) => setCustomerPhone(e.target.value)}
                    placeholder="0901234567"
                  />
                </div>
              </div>

              <div className="form-section-title flex-header">
                <span>Thông tin biến tần (1 máy / đơn — Mã QR tạo theo số S/N)</span>
              </div>

              <div className="modal-devices-scroll">
                {formDevices.slice(0, 1).map((device, idx) => (
                  <div key={idx} className="device-form-item">
                    <div className="form-row-grid">
                      <div className="form-group">
                        <label>Tên biến tần *</label>
                        <input
                          type="text"
                          required
                          value={device.deviceName}
                          onChange={(e) => handleDeviceChange(idx, 'deviceName', e.target.value)}
                          placeholder="Biến tần Delta VFD-M"
                        />
                      </div>
                      <div className="form-group">
                        <label>Model / Loại biến tần</label>
                        <input
                          type="text"
                          value={device.deviceType}
                          onChange={(e) => handleDeviceChange(idx, 'deviceType', e.target.value)}
                          placeholder="VFD015M21A"
                        />
                      </div>
                      <div className="form-group">
                        <label>Số Serial (S/N — Mã QR) *</label>
                        <input
                          type="text"
                          required
                          value={device.serialNumber}
                          onChange={(e) => handleDeviceChange(idx, 'serialNumber', e.target.value)}
                          placeholder="SN12345678"
                        />
                      </div>
                    </div>
                    <div className="form-row-grid items-center">
                      <div className="form-group-checkbox">
                        <input
                          type="checkbox"
                          id={`edit-warranty-${idx}`}
                          checked={device.underWarranty}
                          onChange={(e) => handleDeviceChange(idx, 'underWarranty', e.target.checked)}
                        />
                        <label htmlFor={`edit-warranty-${idx}`}>Hỗ trợ bảo hành</label>
                      </div>
                      {device.underWarranty && (
                        <div className="form-group">
                          <label>Hạn bảo hành</label>
                          <input
                            type="date"
                            value={device.warrantyExpiry}
                            onChange={(e) => handleDeviceChange(idx, 'warrantyExpiry', e.target.value)}
                          />
                        </div>
                      )}
                    </div>
                    <div className="form-group">
                      <label>Mô tả lỗi / Yêu cầu sửa chữa</label>
                      <textarea
                        value={device.description}
                        onChange={(e) => handleDeviceChange(idx, 'description', e.target.value)}
                        placeholder="Thiết bị báo lỗi OC..."
                        rows={2}
                      />
                    </div>
                  </div>
                ))}
              </div>

              <div className="modal-actions-footer">
                <button type="button" className="btn-cancel" onClick={() => setIsEditModalOpen(false)}>
                  Hủy
                </button>
                <button type="submit" className="btn-submit">
                  Lưu thay đổi
                </button>
              </div>
            </form>) }
          </div>
        </div>
      )}

      {/* UPDATE STATUS MODAL */}
      {isStatusModalOpen && (
        <div className="orders-modal-overlay">
          <div className="orders-modal-card status-workflow-modal">
            <div className="modal-header">
              <h3>Cập nhật trạng thái theo quy trình</h3>
              <button className="close-modal-btn" onClick={closeStatusModal} disabled={updatingStatus}>
                <X size={20} />
              </button>
            </div>
            <form onSubmit={handleUpdateStatus} className="modal-form">
              <div className="form-group">
                <label>Quy trình sửa chữa chính *</label>
                <div className="status-step-picker-grid">
                  {workflowSteps
                    .filter((s) => s.stepType !== 'TERMINAL')
                    .map((step, idx) => {
                      const isSelected = selectedWorkflowStepId === step.id;
                      const stepColor = step.color || '#3B82F6';
                      return (
                        <button
                          key={step.id}
                          type="button"
                          className={`status-step-card ${isSelected ? 'selected' : ''}`}
                          style={
                            isSelected
                              ? {
                                  borderColor: stepColor,
                                  backgroundColor: `${stepColor}14`,
                                }
                              : undefined
                          }
                          disabled={updatingStatus}
                          onClick={() => {
                            setSelectedWorkflowStepId(step.id);
                            setNewStatus(step.mappedStatus);
                          }}
                        >
                          <span
                            className="status-step-num"
                            style={{ backgroundColor: stepColor }}
                          >
                            {idx + 1}
                          </span>
                          <span className="status-step-text">
                            <strong>{step.name}</strong>
                            {step.description && <small>{step.description}</small>}
                          </span>
                        </button>
                      );
                    })}
                </div>
              </div>

              {workflowSteps.some(
                (s) =>
                  s.stepType === 'TERMINAL' &&
                  (s.mappedStatus !== 'CANCELLED' || canAction('REPAIR_CANCEL'))
              ) && (
                <div className="form-group">
                  <label>Trạng thái kết thúc / ngoại lệ</label>
                  <div className="status-terminal-picker-row">
                    {workflowSteps
                      .filter(
                        (s) =>
                          s.stepType === 'TERMINAL' &&
                          (s.mappedStatus !== 'CANCELLED' || canAction('REPAIR_CANCEL'))
                      )
                      .map((step) => {
                        const isSelected = selectedWorkflowStepId === step.id;
                        const stepColor = step.color || '#EF4444';
                        return (
                          <button
                            key={step.id}
                            type="button"
                            className={`status-terminal-chip ${isSelected ? 'selected' : ''}`}
                            style={{
                              borderColor: isSelected ? stepColor : undefined,
                              backgroundColor: isSelected ? `${stepColor}18` : undefined,
                              color: isSelected ? stepColor : undefined,
                            }}
                            disabled={updatingStatus}
                            onClick={() => {
                              setSelectedWorkflowStepId(step.id);
                              setNewStatus(step.mappedStatus);
                            }}
                          >
                            <span
                              className="status-terminal-dot"
                              style={{ backgroundColor: stepColor }}
                            />
                            <span>{step.name}</span>
                          </button>
                        );
                      })}
                  </div>
                </div>
              )}

              <div className="form-group">
                <label>Ghi chú cập nhật (Khách hàng có thể xem tiến độ này)</label>
                <textarea
                  value={statusNote}
                  onChange={(e) => setStatusNote(e.target.value)}
                  placeholder="Ghi chú chi tiết công việc, tình trạng kiểm tra hoặc linh kiện thay thế..."
                  rows={3}
                  disabled={updatingStatus}
                />
              </div>

              {/* Status Update Photos & Videos */}
              <div className="form-group">
                <div className="status-photo-header-row">
                  <label style={{ margin: 0, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                    <Camera size={14} />
                    Ảnh / Video trạng thái ({statusPhotos.length})
                  </label>
                  <label className="status-photo-add-btn">
                    <ImagePlus size={14} />
                    <span>Thêm ảnh / video</span>
                    <input
                      type="file"
                      accept={STATUS_MEDIA_ACCEPT}
                      multiple
                      disabled={updatingStatus}
                      onChange={handleSelectStatusPhotos}
                    />
                  </label>
                </div>
                {statusPhotos.length > 0 ? (
                  <div className="status-photo-preview-grid">
                    {statusPhotos.map((item) => (
                      <div key={item.id} className="status-photo-preview-card">
                        <div className="status-photo-thumb-box">
                          {item.mediaType === 'VIDEO' ? (
                            <>
                              <video src={item.previewUrl} muted preload="metadata" playsInline />
                              <span className="status-video-badge">
                                <Play size={10} /> VIDEO
                              </span>
                            </>
                          ) : (
                            <img src={item.previewUrl} alt={item.file.name} />
                          )}
                          <button
                            type="button"
                            className="status-photo-remove-btn"
                            disabled={updatingStatus}
                            onClick={() => handleRemoveStatusPhoto(item.id)}
                            title={item.mediaType === 'VIDEO' ? 'Gỡ video này' : 'Gỡ ảnh này'}
                          >
                            <X size={12} />
                          </button>
                        </div>
                        <input
                          type="text"
                          className="status-photo-caption-input"
                          placeholder={item.mediaType === 'VIDEO' ? 'Chú thích video (tùy chọn)...' : 'Chú thích ảnh (tùy chọn)...'}
                          value={item.caption}
                          disabled={updatingStatus}
                          onChange={(e) => {
                            const val = e.target.value;
                            setStatusPhotos((prev) =>
                              prev.map((p) => (p.id === item.id ? { ...p, caption: val } : p))
                            );
                          }}
                        />
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="status-photo-empty-hint">
                    Đính kèm ảnh (tối đa 10 MB) hoặc video (tối đa 150 MB) tại bước này để lưu vào nhật ký và hiển thị trực tiếp cho khách hàng.
                  </p>
                )}
              </div>

              <div className="modal-actions-footer">
                <button
                  type="button"
                  className="btn-cancel"
                  onClick={closeStatusModal}
                  disabled={updatingStatus}
                >
                  Hủy
                </button>
                <button type="submit" className="btn-submit" disabled={updatingStatus}>
                  {updatingStatus ? 'Đang cập nhật...' : 'Cập nhật trạng thái'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* WORKFLOW CONFIGURATION MODAL (ADMIN / MANAGER) */}
      <RepairWorkflowConfigModal
        isOpen={isWorkflowConfigOpen}
        onClose={() => setIsWorkflowConfigOpen(false)}
        onUpdated={(nextActiveSteps) => {
          if (nextActiveSteps.length > 0) {
            setWorkflowSteps(nextActiveSteps);
          }
          fetchOrders(true);
          void fetchOrderStats();
          if (selectedOrder) {
            refreshSelectedOrder();
          }
        }}
        showToast={showToast}
      />

      {/* ASSIGN TECHNICIANS MODAL */}
      {isAssignModalOpen && (
        <div className="orders-modal-overlay">
          <div className="orders-modal-card small">
            <div className="modal-header">
              <h3>Phân công kỹ thuật viên</h3>
              <button className="close-modal-btn" onClick={() => setIsAssignModalOpen(false)}>
                <X size={20} />
              </button>
            </div>
            {canAction('REPAIR_ASSIGN') && (<form onSubmit={handleAssignTechs} className="modal-form">
              <div className="form-group">
                <label>Chọn kỹ thuật viên (Chọn nhiều)</label>
                <div className="tech-checkbox-list">
                  {employees
                    .filter((emp) => emp.role === 'EMPLOYEE' || emp.role === 'TECHNICIAN')
                    .map((emp) => {
                      const isChecked = selectedTechs.includes(emp.id);
                      return (
                        <div key={emp.id} className="tech-checkbox-row">
                          <input
                            type="checkbox"
                            id={`tech-${emp.id}`}
                            checked={isChecked}
                            onChange={(e) => {
                              if (e.target.checked) {
                                setSelectedTechs([...selectedTechs, emp.id]);
                              } else {
                                setSelectedTechs(selectedTechs.filter((id) => id !== emp.id));
                              }
                            }}
                          />
                          <label htmlFor={`tech-${emp.id}`}>
                            {emp.fullName} ({emp.employeeCode || emp.username})
                          </label>
                        </div>
                      );
                    })}
                </div>
              </div>
              <div className="form-group">
                <label>Ghi chú phân công</label>
                <textarea
                  value={assignNote}
                  onChange={(e) => setAssignNote(e.target.value)}
                  placeholder="Yêu cầu cụ thể cho nhân viên..."
                  rows={2}
                />
              </div>
              <div className="modal-actions-footer">
                <button type="button" className="btn-cancel" onClick={() => setIsAssignModalOpen(false)}>
                  Hủy
                </button>
                <button type="submit" className="btn-submit">
                  Lưu phân công
                </button>
              </div>
            </form>) }
          </div>
        </div>
      )}

      {/* QR Code Modal right after creating an order */}
      <OrderInverterQrModal
        order={createdOrderForQr}
        onClose={() => setCreatedOrderForQr(null)}
        showToast={showToast}
      />

      {/* Media Preview Lightbox & Video Player Modal */}
      {selectedOrder && selectedOrder.images && selectedOrder.images.length > 0 && (
        <MediaPreviewModal
          isOpen={isPreviewModalOpen}
          onClose={() => setIsPreviewModalOpen(false)}
          mediaList={selectedOrder.images}
          currentIndex={previewMediaIndex}
          onIndexChange={setPreviewMediaIndex}
          onDelete={(id) => {
            handleDeleteMedia(id);
            setIsPreviewModalOpen(false);
          }}
        />
      )}
    </div>
  );
};
