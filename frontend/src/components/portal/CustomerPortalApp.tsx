import React, { useState, useEffect, useCallback, useRef, useMemo } from 'react';
import {
  Wrench,
  Search,
  CheckCircle2,
  Clock,
  Package,
  Cpu,
  Image,
  MessageSquare,
  ArrowLeft,
  RefreshCw,
  LogOut,
  LogIn,
  AlertCircle,
  User,
  Key,
  Eye,
  EyeOff,
  ChevronDown,
  Camera,
  UserCog,
  Building2,
  Calendar,
  CheckCheck,
  PackageCheck,
  X,
  RotateCcw,
  Inbox,
  ArrowUpDown,
  AlertTriangle,
  FileText,
  Layers,
  ShieldCheck,
} from '@/components/icons';
import type { UserInfo } from '../../mockData';
import { isOrderAwaitingCustomerConfirmation } from '../../types/orders';
import type {
  Customer,
  CustomerOrderResponse,
  CustomerOrderDetailResponse,
  CustomerAccountProfileResponse,
  CustomerWarrantyDeviceResponse,
} from '../../types/customer';
import type { QuotationResponse } from '../../types/quotation';
import { DEFAULT_WORKFLOW_STEPS, type RepairWorkflowStep } from '../../types/workflow';
import { getPublicWorkflowSteps } from '../../utils/workflowApi';
import {
  trackPortalOrder,
  getMyCustomerOrders,
  getMyCustomerOrderDetail,
  getMyCustomerProfile,
  getMyActiveWarranties,
  changeCustomerPassword,
  getCustomerAccountProfile,
  updateCustomerAccountProfile,
  uploadCustomerAvatar,
} from '../../utils/portalApi';
import {
  linkGoogleAccountWithIdToken,
  setAccountPassword,
} from '../../utils/googleAuth';
import { GoogleSignInButton } from '../GoogleSignInButton';
import { getMyCustomerQuotations } from '../../utils/quotationApi';
import { getCustomerSupportUnreadCount } from '../../utils/supportChatApi';
import { getPortalSupportConfig } from '../../utils/portalConfigApi';
import { NotificationBell, type SystemNotification } from '../NotificationBell';
import { CustomerQuotationModal } from './CustomerQuotationModal';
import { CustomerFeedbackPortalTab } from './CustomerFeedbackPortalTab';
import { CustomerRepairRequestPortalTab } from './CustomerRepairRequestPortalTab';
import { CustomerServicesPortalTab } from './CustomerServicesPortalTab';
import { CustomerSupportChatPortalTab } from './CustomerSupportChatPortalTab';
import './CustomerPortalApp.css';

interface CustomerPortalAppProps {
  currentUser?: UserInfo | null;
  onLogout?: () => void;
  onNavigateLogin?: () => void;
}

export const CustomerPortalApp: React.FC<CustomerPortalAppProps> = ({
  currentUser,
  onLogout,
  onNavigateLogin,
}) => {
  const isAuth = !!currentUser && currentUser.role === 'CUSTOMER';

  // Navigation tab: 'orders' | 'warranties' | 'requests' | 'services' | 'feedbacks' | 'chat' | 'track'
  const [activeTab, setActiveTab] = useState<'orders' | 'warranties' | 'requests' | 'services' | 'feedbacks' | 'chat' | 'track'>(isAuth ? 'orders' : 'track');
  const [feedbackInitialOrderCode, setFeedbackInitialOrderCode] = useState<string | null>(null);
  const [feedbackInitialMode, setFeedbackInitialMode] = useState<'CREATE' | 'HISTORY'>('CREATE');
  const [activeWarranties, setActiveWarranties] = useState<CustomerWarrantyDeviceResponse[]>([]);
  const [warrantiesLoading, setWarrantiesLoading] = useState(false);
  const [warrantySearchKeyword, setWarrantySearchKeyword] = useState('');
  const [supportChatUnreadCount, setSupportChatUnreadCount] = useState(0);

  // Customer Profile (when logged in)
  const [customerProfile, setCustomerProfile] = useState<Customer | null>(null);

  // Quick Track State
  const [trackMode, setTrackMode] = useState<'order' | 'inverter'>('order');
  const [trackOrderCode, setTrackOrderCode] = useState('');
  const [trackPhone, setTrackPhone] = useState('');
  const [trackSerial, setTrackSerial] = useState('');
  const [trackLoading, setTrackLoading] = useState(false);
  const [trackError, setTrackError] = useState<string | null>(null);
  const [showAllQuotations, setShowAllQuotations] = useState(false);

  // Active Detail View State (from either My Orders or Quick Track)
  const [selectedOrder, setSelectedOrder] = useState<CustomerOrderDetailResponse | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [previewMedia, setPreviewMedia] = useState<{ url: string; caption?: string | null; isVideo?: boolean } | null>(null);


  // My Orders State
  const [orders, setOrders] = useState<CustomerOrderResponse[]>([]);
  const [ordersLoading, setOrdersLoading] = useState(false);
  const [orderSearchKeyword, setOrderSearchKeyword] = useState('');

  // Customer Quotations State
  const [quotations, setQuotations] = useState<QuotationResponse[]>([]);
  const [activeQuotationModal, setActiveQuotationModal] = useState<{
    quotation: QuotationResponse;
    initialOrderId?: string | null;
  } | null>(null);
  const [portalHotline, setPortalHotline] = useState<string>('0964 266 771');
  const [portalZaloUrl, setPortalZaloUrl] = useState<string>('');
  const [portalSupportEmail, setPortalSupportEmail] = useState<string>('');
  const [workflowSteps, setWorkflowSteps] = useState<RepairWorkflowStep[]>(DEFAULT_WORKFLOW_STEPS);

  // Filter & Sort States
  const [selectedStatusFilter, setSelectedStatusFilter] = useState<string>('ALL');
  const [selectedTimeFilter, setSelectedTimeFilter] = useState<string>('ALL');
  const [selectedDeviceType, setSelectedDeviceType] = useState<string>('ALL');
  const [sortBy, setSortBy] = useState<'newest' | 'oldest' | 'estimated' | 'code'>('newest');

  // User Menu State
  const [isUserMenuOpen, setIsUserMenuOpen] = useState(false);
  const userMenuRef = useRef<HTMLDivElement>(null);

  // Click outside to close user dropdown
  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      if (userMenuRef.current && !userMenuRef.current.contains(event.target as Node)) {
        setIsUserMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, []);

  // Robust Logout Handler
  const handleLogoutAction = async () => {
    try {
      if (onLogout) {
        await onLogout();
      }
    } catch (err) {
      console.error('Logout error:', err);
    } finally {
      // Safeguard: Ensure local storage tokens are removed
      localStorage.removeItem('accessToken');
      localStorage.removeItem('refreshToken');
      localStorage.removeItem('currentUser');
      window.location.hash = '';
      if (!onLogout) {
        window.location.reload();
      }
    }
  };

  // Fetch customer profile if logged in
  useEffect(() => {
    if (isAuth) {
      getMyCustomerProfile().then((res) => {
        if (res.success && res.data) {
          setCustomerProfile(res.data);
        }
      });
    }
  }, [isAuth]);

  // Fetch orders list if logged in and in orders tab
  const fetchOrders = useCallback(async () => {
    if (!isAuth) return;
    setOrdersLoading(true);
    // Request with size: 100 to get customer order history for fast client-side filtering & stats
    const res = await getMyCustomerOrders({ size: 100 });
    if (res.success && res.data) {
      setOrders(res.data.content || []);
    }
    setOrdersLoading(false);
  }, [isAuth]);

  const fetchQuotations = useCallback(async () => {
    if (!isAuth) return;
    const res = await getMyCustomerQuotations({ size: 50 });
    if (res.success && res.data) {
      setQuotations(res.data.content || []);
    }
  }, [isAuth]);

  useEffect(() => {
    getPortalSupportConfig()
      .then((cfg) => {
        if (cfg?.hotlineNumber) {
          setPortalHotline(cfg.hotlineNumber);
        }
        if (cfg?.zaloUrl) {
          setPortalZaloUrl(cfg.zaloUrl);
        }
        if (cfg?.aboutEmail) {
          setPortalSupportEmail(cfg.aboutEmail);
        }
      })
      .catch(() => {});
    getPublicWorkflowSteps()
      .then((res) => {
        if (res.success && res.data && res.data.length > 0) {
          setWorkflowSteps(res.data);
        }
      })
      .catch(() => {});
  }, []);

  const fetchActiveWarranties = useCallback(async () => {
    if (!isAuth) return;
    setWarrantiesLoading(true);
    const res = await getMyActiveWarranties();
    if (res.success && res.data) {
      setActiveWarranties(res.data);
    }
    setWarrantiesLoading(false);
  }, [isAuth]);

  useEffect(() => {
    if (isAuth && activeTab === 'orders' && !selectedOrder) {
      fetchOrders();
      fetchQuotations();
    }
  }, [isAuth, activeTab, selectedOrder, fetchOrders, fetchQuotations]);

  useEffect(() => {
    if (isAuth && activeTab === 'warranties' && !selectedOrder) {
      void fetchActiveWarranties();
    }
  }, [isAuth, activeTab, selectedOrder, fetchActiveWarranties]);

  useEffect(() => {
    if (isAuth) {
      fetchQuotations();
      void fetchActiveWarranties();
    }
  }, [isAuth, fetchQuotations, fetchActiveWarranties]);

  const fetchSupportChatUnreadCount = useCallback(async () => {
    if (!isAuth) {
      setSupportChatUnreadCount(0);
      return;
    }
    const res = await getCustomerSupportUnreadCount();
    if (res.success && res.data) {
      setSupportChatUnreadCount(res.data.unreadCount);
    }
  }, [isAuth]);

  useEffect(() => {
    if (!isAuth) {
      setSupportChatUnreadCount(0);
      return;
    }
    if (activeTab === 'chat') {
      setSupportChatUnreadCount(0);
      return;
    }
    void fetchSupportChatUnreadCount();
    const timer = window.setInterval(() => {
      if (!document.hidden) {
        void fetchSupportChatUnreadCount();
      }
    }, 15000);
    return () => window.clearInterval(timer);
  }, [isAuth, activeTab, fetchSupportChatUnreadCount]);

  const findQuotationForOrder = useCallback(
    (orderId: string): QuotationResponse | undefined => {
      const matching = quotations.filter((q) =>
        q.items.some((item) => item.repairOrderId === orderId)
      );
      if (matching.length === 0) return undefined;
      return (
        matching.find((q) => q.status === 'SENT') ||
        matching.find((q) => q.status === 'APPROVED' || q.status === 'PARTIAL_APPROVED') ||
        matching[0]
      );
    },
    [quotations]
  );

  const pendingQuotations = useMemo(
    () => quotations.filter((q) => q.status === 'SENT'),
    [quotations]
  );

  const payableQuotations = useMemo(
    () =>
      quotations.filter(
        (q) =>
          (q.status === 'APPROVED' || q.status === 'PARTIAL_APPROVED') &&
          q.totalApprovedAmount > 0 &&
          !q.paymentProofs?.some((p) => p.status === 'VERIFIED')
      ),
    [quotations]
  );

  const handleQuotationUpdated = useCallback(
    (updated: QuotationResponse) => {
      setQuotations((prev) => {
        const exists = prev.some((q) => q.id === updated.id);
        return exists ? prev.map((q) => (q.id === updated.id ? updated : q)) : [updated, ...prev];
      });
      setActiveQuotationModal((prev) =>
        prev && prev.quotation.id === updated.id ? { ...prev, quotation: updated } : prev
      );
      void fetchOrders();
      if (selectedOrder && isAuth) {
        getMyCustomerOrderDetail(selectedOrder.id).then((res) => {
          if (res.success && res.data) {
            setSelectedOrder(res.data);
          }
        });
      }
    },
    [fetchOrders, selectedOrder, isAuth]
  );

  const handlePortalNotificationClick = useCallback(
    async (item: SystemNotification) => {
      if (item.refType === 'REPAIR_ORDER' && item.refId) {
        setDetailLoading(true);
        const detailRes = await getMyCustomerOrderDetail(item.refId);
        setDetailLoading(false);
        if (detailRes.success && detailRes.data) {
          setSelectedOrder(detailRes.data);
          setActiveTab('orders');
          return;
        }
      }

      if (
        item.refType === 'CONVERSATION' ||
        item.type === 'NEW_MESSAGE' ||
        item.type.startsWith('SUPPORT_CHAT_')
      ) {
        setSelectedOrder(null);
        setActiveTab('chat');
        return;
      }

      if (
        item.refType === 'SERVICE_REQUEST' ||
        item.type.startsWith('SERVICE_REQUEST_')
      ) {
        setSelectedOrder(null);
        setActiveTab('services');
        return;
      }

      if (
        item.refType === 'CUSTOMER_REPAIR_REQUEST' ||
        item.type.startsWith('CUSTOMER_REPAIR_REQUEST_')
      ) {
        setSelectedOrder(null);
        setActiveTab('requests');
        return;
      }

      if (
        item.refType === 'CUSTOMER_FEEDBACK' ||
        item.type.startsWith('CUSTOMER_FEEDBACK_')
      ) {
        setSelectedOrder(null);
        setFeedbackInitialOrderCode(null);
        setFeedbackInitialMode('HISTORY');
        setActiveTab('feedbacks');
        return;
      }

      if (
        item.refType === 'REPAIR_QUOTATION' ||
        item.type.startsWith('QUOTATION_') ||
        item.type.startsWith('PAYMENT_PROOF_')
      ) {
        let matched = quotations.find((q) => q.id === item.refId);
        if (!matched) {
          const refreshed = await getMyCustomerQuotations({ size: 50 });
          if (refreshed.success && refreshed.data) {
            const list = refreshed.data.content || [];
            setQuotations(list);
            matched = list.find((q) => q.id === item.refId);
          }
        }
        if (matched) {
          setActiveQuotationModal({ quotation: matched });
        } else {
          setSelectedOrder(null);
          setActiveTab('orders');
        }
        return;
      }

      setSelectedOrder(null);
      setActiveTab('orders');
    },
    [quotations]
  );

  // Handle Quick Track Submit
  const handleTrackSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!trackOrderCode.trim() || !trackPhone.trim() || trackLoading) return;

    setTrackLoading(true);
    setTrackError(null);
    const res = await trackPortalOrder({
      orderCode: trackOrderCode.trim().toUpperCase(),
      phone: trackPhone.trim(),
    });
    setTrackLoading(false);

    if (res.success && res.data) {
      setSelectedOrder(res.data);
    } else {
      setTrackError(res.message || 'Không tìm thấy đơn hàng phù hợp với thông tin đã nhập.');
    }
  };

  // Change Password State
  const [isChangePasswordOpen, setIsChangePasswordOpen] = useState(false);
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPwd, setShowPwd] = useState(false);
  const [changePwdLoading, setChangePwdLoading] = useState(false);
  const [changePwdError, setChangePwdError] = useState<string | null>(null);
  const [changePwdSuccess, setChangePwdSuccess] = useState<string | null>(null);

  const handleChangePasswordSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setChangePwdError(null);
    setChangePwdSuccess(null);

    if (newPassword.length < 8) {
      setChangePwdError('Mật khẩu mới tối thiểu 8 ký tự');
      return;
    }
    if (!/(?=.*[a-z])(?=.*[A-Z])(?=.*\d)/.test(newPassword)) {
      setChangePwdError('Mật khẩu mới phải bao gồm chữ hoa, chữ thường và chữ số');
      return;
    }
    if (newPassword !== confirmPassword) {
      setChangePwdError('Xác nhận mật khẩu mới không khớp');
      return;
    }

    setChangePwdLoading(true);
    const isPasswordless = accountProfile?.hasPassword === false;
    const res = isPasswordless
      ? await setAccountPassword({ newPassword, confirmPassword })
      : await changeCustomerPassword({
          currentPassword,
          newPassword,
          confirmPassword,
        });
    setChangePwdLoading(false);

    if (res.success) {
      setChangePwdSuccess(isPasswordless ? 'Thiết lập mật khẩu thành công!' : 'Đổi mật khẩu thành công!');
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
      void fetchAccountProfile();
      setTimeout(() => {
        setIsChangePasswordOpen(false);
        setChangePwdSuccess(null);
      }, 1500);
    } else {
      setChangePwdError(res.message || (isPasswordless ? 'Không thể thiết lập mật khẩu' : 'Không thể đổi mật khẩu'));
    }
  };

  // Customer Account Profile & Avatar State
  const [accountProfile, setAccountProfile] = useState<CustomerAccountProfileResponse | null>(null);
  const [isProfileModalOpen, setIsProfileModalOpen] = useState(false);
  const [profileContactName, setProfileContactName] = useState('');
  const [profilePhone, setProfilePhone] = useState('');
  const [profileEmail, setProfileEmail] = useState('');
  const [profileLoading, setProfileLoading] = useState(false);
  const [profileError, setProfileError] = useState<string | null>(null);
  const [profileSuccess, setProfileSuccess] = useState<string | null>(null);
  const [avatarUploading, setAvatarUploading] = useState(false);
  const avatarInputRef = useRef<HTMLInputElement>(null);

  // Google linking state
  const [googleLinkLoading, setGoogleLinkLoading] = useState(false);

  const handleLinkGoogleAccount = async (idToken: string) => {
    setProfileError(null);
    setProfileSuccess(null);
    setGoogleLinkLoading(true);
    const res = await linkGoogleAccountWithIdToken(idToken);
    setGoogleLinkLoading(false);
    if (res.success) {
      setProfileSuccess(res.message || 'Đã liên kết tài khoản Google thành công!');
      void fetchAccountProfile();
    } else {
      setProfileError(res.message || 'Không thể liên kết tài khoản Google');
    }
  };

  const fetchAccountProfile = useCallback(async () => {
    if (!isAuth) return;
    const res = await getCustomerAccountProfile();
    if (res.success && res.data) {
      setAccountProfile(res.data);
      setProfileContactName(res.data.contactName || '');
      setProfilePhone(res.data.phone || '');
      setProfileEmail(res.data.email || '');

      try {
        const stored = localStorage.getItem('currentUser');
        if (stored) {
          const userObj = JSON.parse(stored);
          userObj.fullName = res.data.contactName;
          if (res.data.avatarUrl) {
            userObj.avatarUrl = res.data.avatarUrl;
          }
          localStorage.setItem('currentUser', JSON.stringify(userObj));
        }
      } catch {
        // Ignore storage errors
      }
    }
  }, [isAuth]);

  useEffect(() => {
    if (isAuth) {
      void fetchAccountProfile();
    }
  }, [isAuth, fetchAccountProfile]);

  const handleAvatarFileSelected = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    if (!file.type.startsWith('image/')) {
      setProfileError('Vui lòng chọn tệp định dạng hình ảnh (JPG, PNG, WEBP,...)');
      return;
    }
    if (file.size > 10 * 1024 * 1024) {
      setProfileError('Ảnh đại diện không được vượt quá 10 MB');
      return;
    }

    setAvatarUploading(true);
    setProfileError(null);
    setProfileSuccess(null);

    const res = await uploadCustomerAvatar(file);
    setAvatarUploading(false);

    if (res.success && res.data) {
      setAccountProfile(res.data);
      setProfileSuccess('Cập nhật ảnh đại diện thành công!');
      try {
        const stored = localStorage.getItem('currentUser');
        if (stored) {
          const userObj = JSON.parse(stored);
          userObj.avatarUrl = res.data.avatarUrl;
          localStorage.setItem('currentUser', JSON.stringify(userObj));
        }
      } catch {
        // Ignore storage errors
      }
    } else {
      setProfileError(res.message || 'Không thể tải lên ảnh đại diện');
    }

    if (avatarInputRef.current) {
      avatarInputRef.current.value = '';
    }
  };

  const handleProfileSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!profileContactName.trim()) {
      setProfileError('Vui lòng nhập tên người liên hệ');
      return;
    }

    setProfileLoading(true);
    setProfileError(null);
    setProfileSuccess(null);

    const res = await updateCustomerAccountProfile({
      contactName: profileContactName.trim(),
      phone: profilePhone.trim() || undefined,
      email: profileEmail.trim() || undefined,
    });
    setProfileLoading(false);

    if (res.success && res.data) {
      setAccountProfile(res.data);
      setProfileSuccess('Cập nhật thông tin tài khoản thành công!');
      try {
        const stored = localStorage.getItem('currentUser');
        if (stored) {
          const userObj = JSON.parse(stored);
          userObj.fullName = res.data.contactName;
          localStorage.setItem('currentUser', JSON.stringify(userObj));
        }
      } catch {
        // Ignore storage errors
      }
      setTimeout(() => {
        setProfileSuccess(null);
      }, 2000);
    } else {
      setProfileError(res.message || 'Không thể cập nhật thông tin');
    }
  };


  // Open Order Detail from My Orders
  const handleOpenMyOrderDetail = async (orderId: string) => {
    setDetailLoading(true);
    const res = await getMyCustomerOrderDetail(orderId);
    setDetailLoading(false);
    if (res.success && res.data) {
      setSelectedOrder(res.data);
    }
  };

  // Status labels mapping (Vietnamese, prioritizing configured workflow step name)
  const getVietnameseStatus = (status: string, rawLabel?: string | null) => {
    const rawCodes = [
      'PENDING',
      'WAITING_FOR_CHECK',
      'CHECKING',
      'CHECKED',
      'IN_PROGRESS',
      'COMPLETED',
      'DELIVERED',
      'CANCELLED',
      'RETURNED',
    ];
    if (rawLabel && rawLabel.trim() && !rawCodes.includes(rawLabel.trim().toUpperCase())) {
      return rawLabel.trim().replace(/test/gi, 'kiểm tra');
    }
    const matched = workflowSteps.find((s) => s.mappedStatus === (status || '').toUpperCase());
    if (matched) return matched.name;
    switch ((status || '').toUpperCase()) {
      case 'PENDING':
        return 'Chưa kiểm tra';
      case 'WAITING_FOR_CHECK':
        return 'Chờ kiểm tra';
      case 'CHECKING':
        return 'Đang kiểm tra';
      case 'CHECKED':
        return 'Đã kiểm tra';
      case 'IN_PROGRESS':
        return 'Đang sửa';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'DELIVERED':
        return 'Có thể hoàn thành';
      case 'CANCELLED':
        return 'Đã hủy';
      case 'RETURNED':
        return 'Đã trả hàng';
      default:
        return 'Đang xử lý';
    }
  };

  // Status mapping for badge CSS class
  const getStatusBadgeClass = (status: string) => {
    switch ((status || '').toUpperCase()) {
      case 'PENDING':
        return 'pending';
      case 'WAITING_FOR_CHECK':
        return 'waiting-check';
      case 'CHECKING':
        return 'checking';
      case 'CHECKED':
        return 'checked';
      case 'IN_PROGRESS':
        return 'progress';
      case 'COMPLETED':
        return 'completed';
      case 'DELIVERED':
        return 'delivered';
      case 'CANCELLED':
        return 'cancelled';
      case 'RETURNED':
        return 'returned';
      default:
        return 'progress';
    }
  };

  // Render Status Badge with distinctive colors, clear text and intuitive icons
  const renderStatusBadge = (
    status: string,
    rawLabel?: string | null,
    isLarge: boolean = false,
    stepColor?: string | null
  ) => {
    const st = (status || '').toUpperCase();
    const label = getVietnameseStatus(status, rawLabel);
    let className = `portal-status-pill ${getStatusBadgeClass(st)}`;
    let iconNode: React.ReactNode;
    let hasPulse = false;

    switch (st) {
      case 'PENDING':
        iconNode = <Inbox size={isLarge ? 15 : 12} />;
        break;
      case 'WAITING_FOR_CHECK':
        iconNode = <Clock size={isLarge ? 15 : 12} />;
        break;
      case 'CHECKING':
        iconNode = <Search size={isLarge ? 15 : 12} />;
        hasPulse = true;
        break;
      case 'CHECKED':
        iconNode = <CheckCheck size={isLarge ? 15 : 12} />;
        break;
      case 'IN_PROGRESS':
        iconNode = <Wrench size={isLarge ? 15 : 12} />;
        hasPulse = true;
        break;
      case 'COMPLETED':
        iconNode = <CheckCircle2 size={isLarge ? 15 : 12} />;
        break;
      case 'DELIVERED':
        iconNode = <PackageCheck size={isLarge ? 15 : 12} />;
        break;
      case 'CANCELLED':
        iconNode = <AlertCircle size={isLarge ? 15 : 12} />;
        break;
      case 'RETURNED':
        iconNode = <RotateCcw size={isLarge ? 15 : 12} />;
        break;
      default:
        iconNode = <Clock size={isLarge ? 15 : 12} />;
    }

    if (isLarge) {
      className += ' portal-status-pill-lg';
    }

    return (
      <span
        className={className}
        style={
          stepColor
            ? {
                backgroundColor: `${stepColor}1a`,
                color: stepColor,
                borderColor: `${stepColor}44`,
              }
            : undefined
        }
      >
        {hasPulse && <span className="status-pulse-dot" />}
        {iconNode}
        <span>{label}</span>
      </span>
    );
  };

  // Resolve dynamic workflow steps & index for an order
  const activeMainWorkflowSteps = useMemo(
    () =>
      workflowSteps
        .filter((s) => s.stepType !== 'TERMINAL' && s.active !== false)
        .sort((a, b) => a.displayOrder - b.displayOrder),
    [workflowSteps]
  );

  const resolveOrderStepIndex = (
    order: { status: string; workflowStepId?: string | null },
    stepsList: RepairWorkflowStep[]
  ): number => {
    if (stepsList.length === 0) return 0;
    if (order.workflowStepId) {
      const idx = stepsList.findIndex((s) => s.id === order.workflowStepId);
      if (idx >= 0) return idx;
    }
    const st = (order.status || '').toUpperCase();
    const normalized = st === 'WAITING_FOR_CHECK' ? 'PENDING' : st === 'CHECKED' ? 'CHECKING' : st;
    const byStatus = stepsList.findIndex((s) => s.mappedStatus === normalized);
    return byStatus >= 0 ? byStatus : 0;
  };

  // Filter Helper: Time filter
  const filterByTime = (order: CustomerOrderResponse, timeRange: string): boolean => {
    if (timeRange === 'ALL') return true;
    const dateStr = order.receivedAt || order.receivedDate || order.updatedAt;
    if (!dateStr) return true;
    const orderDate = new Date(dateStr);
    if (isNaN(orderDate.getTime())) return true;
    const now = new Date();

    if (timeRange === '30_DAYS') {
      const diffDays = (now.getTime() - orderDate.getTime()) / (1000 * 3600 * 24);
      return diffDays >= 0 && diffDays <= 30;
    }
    if (timeRange === 'THIS_MONTH') {
      return orderDate.getMonth() === now.getMonth() && orderDate.getFullYear() === now.getFullYear();
    }
    if (timeRange === '3_MONTHS') {
      const diffDays = (now.getTime() - orderDate.getTime()) / (1000 * 3600 * 24);
      return diffDays >= 0 && diffDays <= 90;
    }
    if (timeRange === 'THIS_YEAR') {
      return orderDate.getFullYear() === now.getFullYear();
    }
    return true;
  };

  // Filter Helper: Status filter (supports workflow STEP:<id> and system status groups)
  const filterByStatus = (order: CustomerOrderResponse, filterKey: string): boolean => {
    if (filterKey === 'ALL') return true;
    if (filterKey.startsWith('STEP:')) {
      const targetStepId = filterKey.slice(5);
      if (order.workflowStepId) {
        return order.workflowStepId === targetStepId;
      }
      const stepObj = workflowSteps.find((s) => s.id === targetStepId);
      if (!stepObj) return false;
      const stNorm = (order.status || '').toUpperCase();
      const mapped =
        stNorm === 'WAITING_FOR_CHECK' ? 'PENDING' : stNorm === 'CHECKED' ? 'CHECKING' : stNorm;
      return mapped === stepObj.mappedStatus;
    }
    const st = (order.status || '').toUpperCase();
    if (filterKey === 'PROCESSING') {
      return ['PENDING', 'WAITING_FOR_CHECK', 'CHECKING', 'CHECKED', 'IN_PROGRESS'].includes(st);
    }
    if (filterKey === 'PENDING') {
      return st === 'PENDING' || st === 'WAITING_FOR_CHECK';
    }
    if (filterKey === 'CHECKING') {
      return st === 'CHECKING' || st === 'CHECKED';
    }
    if (filterKey === 'IN_PROGRESS') {
      return st === 'IN_PROGRESS';
    }
    if (filterKey === 'COMPLETED') {
      return st === 'COMPLETED';
    }
    if (filterKey === 'DELIVERED') {
      return st === 'DELIVERED';
    }
    if (filterKey === 'CANCELLED') {
      return st === 'CANCELLED';
    }
    if (filterKey === 'RETURNED') {
      return st === 'RETURNED';
    }
    return st === filterKey;
  };

  // Extract distinct device types
  const availableDeviceTypes = useMemo(() => {
    const typesSet = new Set<string>();
    orders.forEach((ord) => {
      if (ord.deviceType && ord.deviceType.trim()) {
        typesSet.add(ord.deviceType.trim());
      } else if (ord.deviceName && ord.deviceName.trim()) {
        typesSet.add(ord.deviceName.trim());
      }
    });
    return Array.from(typesSet);
  }, [orders]);

  // Overall KPI Metrics for customer
  const metrics = useMemo(() => {
    const total = orders.length;
    let processing = 0;
    let completed = 0;
    let delivered = 0;
    let cancelled = 0;
    let returned = 0;

    orders.forEach((ord) => {
      const st = (ord.status || '').toUpperCase();
      if (['PENDING', 'WAITING_FOR_CHECK', 'CHECKING', 'CHECKED', 'IN_PROGRESS'].includes(st)) {
        processing++;
      } else if (st === 'COMPLETED') {
        completed++;
      } else if (st === 'DELIVERED') {
        delivered++;
      } else if (st === 'CANCELLED') {
        cancelled++;
      } else if (st === 'RETURNED') {
        returned++;
      }
    });

    return { total, processing, completed, delivered, cancelled, returned };
  }, [orders]);

  // Count by status filter tab
  const statusCounts = useMemo(() => {
    const counts: Record<string, number> = {
      ALL: orders.length,
      PROCESSING: 0,
      PENDING: 0,
      CHECKING: 0,
      IN_PROGRESS: 0,
      COMPLETED: 0,
      DELIVERED: 0,
      CANCELLED: 0,
      RETURNED: 0,
    };
    orders.forEach((ord) => {
      const st = (ord.status || '').toUpperCase();
      if (['PENDING', 'WAITING_FOR_CHECK', 'CHECKING', 'CHECKED', 'IN_PROGRESS'].includes(st)) {
        counts.PROCESSING++;
      }
      if (st === 'PENDING' || st === 'WAITING_FOR_CHECK') {
        counts.PENDING++;
      } else if (st === 'CHECKING' || st === 'CHECKED') {
        counts.CHECKING++;
      } else if (st === 'IN_PROGRESS') {
        counts.IN_PROGRESS++;
      } else if (st === 'COMPLETED') {
        counts.COMPLETED++;
      } else if (st === 'DELIVERED') {
        counts.DELIVERED++;
      } else if (st === 'CANCELLED') {
        counts.CANCELLED++;
      } else if (st === 'RETURNED') {
        counts.RETURNED++;
      }
    });
    return counts;
  }, [orders]);

  // Filtered and Sorted Orders List
  const sortedAndFilteredOrders = useMemo(() => {
    return orders
      .filter((ord) => {
        // 1. Status filter
        if (!filterByStatus(ord, selectedStatusFilter)) return false;
        // 2. Time filter
        if (!filterByTime(ord, selectedTimeFilter)) return false;
        // 3. Device type filter
        if (selectedDeviceType !== 'ALL') {
          const typeMatch =
            (ord.deviceType && ord.deviceType.trim().toLowerCase() === selectedDeviceType.toLowerCase()) ||
            (ord.deviceName && ord.deviceName.trim().toLowerCase() === selectedDeviceType.toLowerCase());
          if (!typeMatch) return false;
        }
        // 4. Keyword search
        if (orderSearchKeyword.trim()) {
          const kw = orderSearchKeyword.trim().toLowerCase();
          const codeMatch = ord.orderCode.toLowerCase().includes(kw);
          const titleMatch = (ord.orderTitle || '').toLowerCase().includes(kw);
          const devMatch =
            (ord.deviceName || '').toLowerCase().includes(kw) ||
            (ord.deviceType || '').toLowerCase().includes(kw);
          const snMatch = (ord.serialNumber || '').toLowerCase().includes(kw);
          const descMatch = (ord.description || '').toLowerCase().includes(kw);
          if (!codeMatch && !titleMatch && !devMatch && !snMatch && !descMatch) return false;
        }
        return true;
      })
      .sort((a, b) => {
        if (sortBy === 'newest') {
          const dateA = new Date(a.receivedAt || a.receivedDate || a.updatedAt || 0).getTime();
          const dateB = new Date(b.receivedAt || b.receivedDate || b.updatedAt || 0).getTime();
          return dateB - dateA;
        }
        if (sortBy === 'oldest') {
          const dateA = new Date(a.receivedAt || a.receivedDate || a.updatedAt || 0).getTime();
          const dateB = new Date(b.receivedAt || b.receivedDate || b.updatedAt || 0).getTime();
          return dateA - dateB;
        }
        if (sortBy === 'estimated') {
          const dateA = new Date(a.estimatedDone || a.expectedDeliveryDate || 0).getTime();
          const dateB = new Date(b.estimatedDone || b.expectedDeliveryDate || 0).getTime();
          return dateB - dateA;
        }
        if (sortBy === 'code') {
          return a.orderCode.localeCompare(b.orderCode);
        }
        return 0;
      });
  }, [orders, selectedStatusFilter, selectedTimeFilter, selectedDeviceType, orderSearchKeyword, sortBy]);

  const isFiltering =
    selectedStatusFilter !== 'ALL' ||
    selectedTimeFilter !== 'ALL' ||
    selectedDeviceType !== 'ALL' ||
    Boolean(orderSearchKeyword.trim());

  const handleResetFilters = () => {
    setSelectedStatusFilter('ALL');
    setSelectedTimeFilter('ALL');
    setSelectedDeviceType('ALL');
    setOrderSearchKeyword('');
    setSortBy('newest');
  };

  const getTimeLabel = (key: string) => {
    switch (key) {
      case '30_DAYS':
        return '30 ngày gần nhất';
      case 'THIS_MONTH':
        return 'Trong tháng này';
      case '3_MONTHS':
        return '3 tháng gần nhất';
      case 'THIS_YEAR':
        return 'Trong năm nay';
      default:
        return 'Tất cả thời gian';
    }
  };

  const getStatusFilterLabel = (key: string) => {
    if (key.startsWith('STEP:')) {
      const step = workflowSteps.find((s) => s.id === key.slice(5));
      if (step) return step.name;
    }
    switch (key) {
      case 'PROCESSING':
        return 'Đang xử lý';
      case 'PENDING':
        return 'Chưa kiểm tra';
      case 'CHECKING':
        return 'Đang kiểm tra';
      case 'IN_PROGRESS':
        return 'Đang sửa';
      case 'COMPLETED':
        return 'Hoàn thành';
      case 'DELIVERED':
        return 'Có thể hoàn thành';
      case 'CANCELLED':
        return 'Đã hủy';
      case 'RETURNED':
        return 'Đã trả hàng';
      default:
        return 'Tất cả';
    }
  };

  return (
    <div className="portal-root">
      {/* HEADER / NAVBAR */}
      <header className="portal-navbar">
        <div className="portal-navbar-inner">
          <div
            className="portal-brand"
            onClick={() => {
              setSelectedOrder(null);
              if (isAuth) setActiveTab('orders');
            }}
          >
            <div className="portal-brand-logo-wrapper">
              <img
                src="/app_logo.png"
                alt="Logo ứng dụng"
                className="portal-brand-logo"
                onError={(e) => {
                  e.currentTarget.style.display = 'none';
                  const fallback = e.currentTarget.parentElement?.querySelector('.portal-logo-fallback') as HTMLElement;
                  if (fallback) fallback.style.display = 'flex';
                }}
              />
              <div className="portal-logo-fallback" style={{ display: 'none' }}>
                <Wrench size={20} />
              </div>
            </div>
            <div className="portal-brand-text">
              <h1>Cổng Tra Cứu Khách Hàng</h1>
              <span>Trung Tâm Dịch Vụ & Sửa Chữa Biến Tần</span>
            </div>
          </div>

          <div className="portal-nav-actions">
            {isAuth ? (
              <>
                <NotificationBell
                  currentUser={currentUser}
                  onPortalNotificationSelect={(item) => void handlePortalNotificationClick(item)}
                />
                {/* USER PROFILE DROPDOWN */}
                <div className="portal-user-dropdown-wrapper" ref={userMenuRef}>
                  <button
                    type="button"
                    className={`portal-user-chip ${isUserMenuOpen ? 'active' : ''}`}
                    onClick={() => setIsUserMenuOpen(prev => !prev)}
                    title="Menu tài khoản khách hàng"
                  >
                    <div className="portal-user-avatar">
                      {accountProfile?.avatarUrl || currentUser?.avatarUrl ? (
                        <img
                          src={accountProfile?.avatarUrl || currentUser?.avatarUrl}
                          alt="Avatar"
                          className="portal-avatar-img"
                        />
                      ) : (
                        <User size={14} />
                      )}
                    </div>
                    <span className="portal-user-name">
                      {accountProfile?.contactName || customerProfile?.customerName || currentUser?.fullName || currentUser?.username}
                    </span>
                    <ChevronDown size={14} className={`portal-chevron ${isUserMenuOpen ? 'rotate' : ''}`} />
                  </button>

                  {isUserMenuOpen && (
                    <div className="portal-user-dropdown-menu">
                      <div className="portal-user-menu-header">
                        <div className="portal-user-menu-avatar">
                          {accountProfile?.avatarUrl || currentUser?.avatarUrl ? (
                            <img
                              src={accountProfile?.avatarUrl || currentUser?.avatarUrl}
                              alt="Avatar"
                              className="portal-avatar-menu-img"
                            />
                          ) : (
                            <User size={18} />
                          )}
                        </div>
                        <div className="portal-user-menu-info">
                          <p className="portal-user-menu-name">
                            {accountProfile?.contactName || customerProfile?.customerName || currentUser?.fullName || currentUser?.username}
                          </p>
                          <span className="portal-user-menu-sub">
                            {accountProfile?.customerName || currentUser?.username}
                          </span>
                        </div>
                      </div>

                      <div className="portal-user-menu-divider" />

                      <button
                        type="button"
                        className="portal-user-menu-item"
                        onClick={() => {
                          setIsUserMenuOpen(false);
                          setProfileError(null);
                          setProfileSuccess(null);
                          setProfileContactName(accountProfile?.contactName || currentUser?.fullName || '');
                          setProfilePhone(accountProfile?.phone || '');
                          setProfileEmail(accountProfile?.email || '');
                          setIsProfileModalOpen(true);
                        }}
                      >
                        <UserCog size={15} />
                        <span>Hồ sơ & Ảnh đại diện</span>
                      </button>

                      <button
                        type="button"
                        className="portal-user-menu-item"
                        onClick={() => {
                          setIsUserMenuOpen(false);
                          setIsChangePasswordOpen(true);
                        }}
                      >
                        <Key size={15} />
                        <span>{accountProfile?.hasPassword === false ? 'Thiết lập mật khẩu' : 'Đổi mật khẩu'}</span>
                      </button>

                      <button
                        type="button"
                        className="portal-user-menu-item"
                        onClick={() => {
                          setIsUserMenuOpen(false);
                          setActiveTab('orders');
                          setSelectedOrder(null);
                        }}
                      >
                        <Package size={15} />
                        <span>Đơn hàng của tôi</span>
                      </button>

                      <button
                        type="button"
                        className="portal-user-menu-item"
                        onClick={() => {
                          setIsUserMenuOpen(false);
                          setFeedbackInitialOrderCode(null);
                          setFeedbackInitialMode('CREATE');
                          setActiveTab('feedbacks');
                          setSelectedOrder(null);
                        }}
                      >
                        <MessageSquare size={15} />
                        <span>Đánh giá & Bảo hành</span>
                      </button>

                      <div className="portal-user-menu-divider" />

                      <button
                        type="button"
                        className="portal-user-menu-item portal-user-menu-logout"
                        onClick={() => {
                          setIsUserMenuOpen(false);
                          void handleLogoutAction();
                        }}
                      >
                        <LogOut size={15} />
                        <span>Đăng xuất</span>
                      </button>
                    </div>
                  )}
                </div>

                {/* QUICK ACTION: ĐỔI / THIẾT LẬP MẬT KHẨU */}
                <button
                  type="button"
                  className="btn-portal-change-pwd"
                  onClick={() => setIsChangePasswordOpen(true)}
                  title={accountProfile?.hasPassword === false ? 'Thiết lập mật khẩu tài khoản' : 'Đổi mật khẩu tài khoản'}
                >
                  <Key size={13} />
                  <span>{accountProfile?.hasPassword === false ? 'Đặt MK' : 'Đổi MK'}</span>
                </button>

                {/* QUICK ACTION: ĐĂNG XUẤT */}
                <button
                  type="button"
                  className="btn-portal-logout"
                  onClick={() => void handleLogoutAction()}
                  title="Đăng xuất khỏi cổng thông tin"
                >
                  <LogOut size={14} />
                  <span>Đăng xuất</span>
                </button>
              </>
            ) : (
              onNavigateLogin && (
                <button type="button" className="btn-portal-login" onClick={onNavigateLogin}>
                  <LogIn size={15} />
                  Đăng nhập
                </button>
              )
            )}
          </div>
        </div>
      </header>

      {/* MAIN CONTAINER */}
      <main className="portal-main">
        {isAuth && accountProfile && !accountProfile.phone?.trim() && (
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: '12px',
              flexWrap: 'wrap',
              padding: '12px 16px',
              marginBottom: '14px',
              borderRadius: '12px',
              background: '#eff6ff',
              border: '1px solid #bfdbfe',
              color: '#1e3a8a',
              fontSize: '0.86rem',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <AlertCircle size={16} />
              <span>
                Bổ sung <strong>số điện thoại</strong> để thuận tiện gửi yêu cầu sửa chữa và theo dõi đơn hàng.
              </span>
            </div>
            <button
              type="button"
              className="btn-portal-login"
              style={{ padding: '6px 12px', fontSize: '0.8rem' }}
              onClick={() => {
                setProfileError(null);
                setProfileSuccess(null);
                setProfileContactName(accountProfile.contactName || currentUser?.fullName || '');
                setProfilePhone(accountProfile.phone || '');
                setProfileEmail(accountProfile.email || '');
                setIsProfileModalOpen(true);
              }}
            >
              Cập nhật ngay
            </button>
          </div>
        )}
        {/* TABS (When authenticated or switching between list & track) */}
        {isAuth && !selectedOrder && (
          <nav className="portal-tabs-nav" aria-label="Điều hướng cổng khách hàng">
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'orders' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('orders');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <Package size={17} />
                {pendingQuotations.length + payableQuotations.length > 0 && (
                  <span className="portal-nav-dot" aria-hidden="true" />
                )}
              </span>
              <span className="portal-nav-label-desktop">Đơn hàng của tôi</span>
              <span className="portal-nav-label-mobile">Đơn hàng</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'warranties' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('warranties');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <ShieldCheck size={17} />
              </span>
              <span className="portal-nav-label-desktop">
                Bảo hành điện tử{activeWarranties.length > 0 ? ` (${activeWarranties.length})` : ''}
              </span>
              <span className="portal-nav-label-mobile">Bảo hành</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'requests' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('requests');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <Wrench size={17} />
              </span>
              <span className="portal-nav-label-desktop">Yêu cầu sửa chữa</span>
              <span className="portal-nav-label-mobile">Gửi sửa</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'services' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('services');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <Layers size={17} />
              </span>
              <span className="portal-nav-label-desktop">Dịch vụ</span>
              <span className="portal-nav-label-mobile">Dịch vụ</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'feedbacks' ? 'active' : ''}`}
              onClick={() => {
                setFeedbackInitialOrderCode(null);
                setFeedbackInitialMode('CREATE');
                setActiveTab('feedbacks');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <MessageSquare size={17} />
              </span>
              <span className="portal-nav-label-desktop">Đánh giá & Bảo hành</span>
              <span className="portal-nav-label-mobile">Bảo hành</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'chat' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('chat');
                setSelectedOrder(null);
                setSupportChatUnreadCount(0);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <MessageSquare size={17} />
                {supportChatUnreadCount > 0 && (
                  <span
                    className="portal-nav-icon-badge"
                    aria-label={`${supportChatUnreadCount} tin nhắn chưa đọc`}
                  >
                    {supportChatUnreadCount > 9 ? '9+' : supportChatUnreadCount}
                  </span>
                )}
              </span>
              <span className="portal-nav-label-desktop">Chat hỗ trợ</span>
              <span className="portal-nav-label-mobile">Chat</span>
            </button>
            <button
              type="button"
              className={`portal-nav-btn ${activeTab === 'track' ? 'active' : ''}`}
              onClick={() => {
                setActiveTab('track');
                setSelectedOrder(null);
              }}
            >
              <span className="portal-nav-icon-wrap">
                <Search size={17} />
              </span>
              <span className="portal-nav-label-desktop">Tra cứu theo mã</span>
              <span className="portal-nav-label-mobile">Tra cứu</span>
            </button>
          </nav>
        )}

        {/* VIEW 1: DETAIL VIEW (When an order is selected) */}
        {detailLoading ? (
          <div style={{ textAlign: 'center', padding: '60px', color: '#64748b' }}>
            <RefreshCw size={28} className="animate-spin" style={{ margin: '0 auto 12px' }} />
            <p>Đang tải chi tiết đơn hàng...</p>
          </div>
        ) : selectedOrder ? (
          <div className="portal-detail-card">
            <div className="detail-header-bar">
              <div className="detail-header-left">
                <button
                  type="button"
                  className="btn-back-portal"
                  onClick={() => setSelectedOrder(null)}
                >
                  <ArrowLeft size={15} />
                  Quay lại danh sách
                </button>
                <div>
                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                    <span className="order-code-badge">{selectedOrder.orderCode}</span>
                    {renderStatusBadge(selectedOrder.status, selectedOrder.statusLabel || selectedOrder.friendlyStatus, true)}
                  </div>
                  <h3 style={{ margin: '6px 0 0', fontSize: '1.25rem', color: '#0f172a' }}>
                    {selectedOrder.orderTitle || selectedOrder.deviceName || selectedOrder.deviceType || 'Đơn sửa chữa thiết bị'}
                  </h3>
                </div>
              </div>

              <div style={{ fontSize: '0.82rem', color: '#64748b', textAlign: 'right', display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '8px' }}>
                <div>
                  {(selectedOrder.receivedAt || selectedOrder.receivedDate) && (
                    <div>
                      Ngày nhận: {new Date((selectedOrder.receivedAt || selectedOrder.receivedDate) as string).toLocaleDateString('vi-VN')}
                    </div>
                  )}
                  {(selectedOrder.estimatedDone || selectedOrder.expectedDeliveryDate) && (
                    <div>
                      Dự kiến giao: {new Date((selectedOrder.estimatedDone || selectedOrder.expectedDeliveryDate) as string).toLocaleDateString('vi-VN')}
                    </div>
                  )}
                </div>
                {isAuth && (
                  <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', justifyContent: 'flex-end' }}>
                    {(() => {
                      const matchedQuotation = findQuotationForOrder(selectedOrder.id);
                      if (!matchedQuotation) return null;
                      const isSent = matchedQuotation.status === 'SENT';
                      return (
                        <button
                          type="button"
                          className={`portal-quote-open-btn ${isSent ? 'is-pending' : ''}`}
                          onClick={() =>
                            setActiveQuotationModal({
                              quotation: matchedQuotation,
                              initialOrderId: selectedOrder.id,
                            })
                          }
                        >
                          <FileText size={15} />
                          <span>
                            {isSent
                              ? `Xác nhận báo giá (${matchedQuotation.quoteCode})`
                              : `Xem báo giá & Thanh toán (${matchedQuotation.quoteCode})`}
                          </span>
                        </button>
                      );
                    })()}
                    <button
                      type="button"
                      className="btn-back-portal"
                      onClick={() => {
                        setFeedbackInitialOrderCode(selectedOrder.orderCode);
                        setFeedbackInitialMode('CREATE');
                        setSelectedOrder(null);
                        setActiveTab('feedbacks');
                      }}
                    >
                      <MessageSquare size={14} />
                      <span>Đánh giá / Báo bảo hành</span>
                    </button>
                  </div>
                )}
              </div>
            </div>

            {/* STEPPER PROGRESS */}
            {isOrderAwaitingCustomerConfirmation(selectedOrder) && (
              <div className="portal-confirm-warning-banner" role="status">
                <AlertTriangle size={16} />
                <div>
                  <strong>Cảnh báo: Chờ xác nhận</strong>
                  <span>Đơn hàng này chưa được Quý khách xác nhận phương án sửa chữa hoặc báo giá.</span>
                </div>
              </div>
            )}

            {(() => {
              const detailWorkflowSteps = (
                selectedOrder.workflowSteps && selectedOrder.workflowSteps.length > 0
                  ? selectedOrder.workflowSteps
                  : workflowSteps
              )
                .filter((s) => s.stepType !== 'TERMINAL' && s.active !== false)
                .sort((a, b) => a.displayOrder - b.displayOrder);

              const isTerminal =
                selectedOrder.workflowStepType === 'TERMINAL' ||
                selectedOrder.status === 'CANCELLED' ||
                selectedOrder.status === 'RETURNED';

              if (isTerminal) {
                const isReturned = selectedOrder.status === 'RETURNED';
                const terminalColor = selectedOrder.workflowStepColor || (isReturned ? '#EC4899' : '#EF4444');
                const terminalName =
                  selectedOrder.workflowStepName ||
                  selectedOrder.statusLabel ||
                  (isReturned ? 'Đã trả hàng' : 'Đã hủy');
                return (
                  <div
                    className="portal-terminal-status-banner"
                    style={{
                      borderColor: `${terminalColor}55`,
                      backgroundColor: `${terminalColor}12`,
                      color: terminalColor,
                    }}
                  >
                    {isReturned ? <RotateCcw size={18} /> : <AlertCircle size={18} />}
                    <div>
                      <strong>{terminalName}</strong>
                      <span>
                        {isReturned
                          ? 'Thiết bị đã được hoàn trả cho Quý khách.'
                          : 'Đơn sửa chữa này đã được hủy xử lý.'}
                      </span>
                    </div>
                  </div>
                );
              }

              const currentStep = resolveOrderStepIndex(selectedOrder, detailWorkflowSteps);
              return (
                <div className="portal-stepper">
                  {detailWorkflowSteps.map((s, idx) => {
                    const isDone = idx < currentStep;
                    const isCurr = idx === currentStep;
                    return (
                      <div
                        key={s.id}
                        className={`portal-step-item ${isDone ? 'completed' : ''} ${
                          isCurr ? 'current' : ''
                        }`}
                      >
                        <div
                          className="step-circle"
                          style={
                            isCurr && s.color
                              ? { backgroundColor: s.color, borderColor: s.color, color: '#fff' }
                              : undefined
                          }
                        >
                          {isDone ? <CheckCircle2 size={18} /> : idx + 1}
                        </div>
                        <span className="step-label">{s.name}</span>
                        {s.description && <span className="step-sub">{s.description}</span>}
                      </div>
                    );
                  })}
                </div>
              );
            })()}

            {/* DEVICES IN ORDER */}
            <div className="detail-section-block">
              <h4 className="detail-section-title">
                <Cpu size={18} className="text-blue-500" />
                Thiết bị sửa chữa ({selectedOrder.devices?.length || 0})
              </h4>
              <div className="portal-devices-list">
                {selectedOrder.devices?.map((dev) => (
                  <div key={dev.id} className="portal-device-card">
                    <div className="portal-device-name">{dev.deviceName || dev.modelName || 'Thiết bị'}</div>
                    <div className="portal-device-meta">
                      {(dev.deviceType || dev.model) && <span><strong>Loại thiết bị:</strong> {dev.deviceType || dev.model}</span>}
                      {dev.serialNumber && <span><strong>Số sê-ri:</strong> {dev.serialNumber}</span>}
                      {(dev.description || dev.issueDescription || dev.symptom) && (
                        <span><strong>Tình trạng:</strong> {dev.description || dev.issueDescription || dev.symptom}</span>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* PROGRESS UPDATES FROM WORKSHOP */}
            <div className="detail-section-block">
              <h4 className="detail-section-title">
                <MessageSquare size={18} className="text-blue-500" />
                Nhật ký tiến độ theo quy trình ({selectedOrder.updates?.length || 0})
              </h4>
              {selectedOrder.updates && selectedOrder.updates.length > 0 ? (
                <div className="portal-timeline-flow">
                  {selectedOrder.updates.map((upd) => (
                    <div key={upd.id} className="portal-timeline-node">
                      <div className="timeline-node-header">
                        <div className="timeline-node-title-wrap">
                          {upd.workflowStepName && (
                            <span
                              className="portal-timeline-step-pill"
                              style={{
                                backgroundColor: `${upd.workflowStepColor || '#2563EB'}1a`,
                                color: upd.workflowStepColor || '#2563EB',
                                borderColor: `${upd.workflowStepColor || '#2563EB'}44`,
                              }}
                            >
                              {upd.workflowStepName}
                            </span>
                          )}
                          {(!upd.workflowStepName || upd.title !== upd.workflowStepName) && (
                            <span className="timeline-node-title">{upd.title}</span>
                          )}
                        </div>
                        <span className="timeline-node-time">
                          <Clock size={12} style={{ display: 'inline', marginRight: '4px' }} />
                          {upd.publishedAt && !isNaN(new Date(upd.publishedAt).getTime())
                            ? new Date(upd.publishedAt).toLocaleString('vi-VN')
                            : 'Vừa xong'}
                        </span>
                      </div>
                      <p className="timeline-node-content">{upd.content || upd.message}</p>
                      {upd.media && upd.media.length > 0 && (
                        <div className="portal-timeline-media-row">
                          {upd.media.map((m) => {
                            const url = m.fileUrl || m.mediaUrl || '';
                            const isVid =
                              m.mediaType?.toUpperCase() === 'VIDEO' ||
                              /\.(mp4|mov|m4v|webm|avi|mkv|3gp)$/i.test(url);
                            return (
                              <button
                                key={m.id}
                                type="button"
                                className="portal-timeline-media-thumb"
                                title={m.caption || (isVid ? 'Xem video trạng thái' : 'Xem ảnh trạng thái')}
                                onClick={() =>
                                  setPreviewMedia({ url, caption: m.caption, isVideo: isVid })
                                }
                              >
                                {isVid ? (
                                  <div className="portal-video-thumb-container">
                                    <video src={url} muted preload="metadata" playsInline />
                                    <div className="portal-video-play-badge">▶</div>
                                  </div>
                                ) : (
                                  <img src={url} alt={m.caption || upd.title} loading="lazy" />
                                )}
                                {m.caption && (
                                  <span className="portal-timeline-media-cap">{m.caption}</span>
                                )}
                              </button>
                            );
                          })}
                        </div>
                      )}
                    </div>
                  ))}
                </div>
              ) : (
                <p style={{ fontSize: '0.85rem', color: '#94a3b8', fontStyle: 'italic' }}>
                  Kỹ thuật viên đang xử lý và sẽ cập nhật thông tin kiểm tra tại đây.
                </p>
              )}
            </div>

            {/* MEDIA GALLERY */}
            <div className="detail-section-block">
              <h4 className="detail-section-title">
                <Image size={18} className="text-blue-500" />
                Hình ảnh kiểm tra & linh kiện ({selectedOrder.media?.length || 0})
              </h4>
              {selectedOrder.media && selectedOrder.media.length > 0 ? (
                <div className="portal-gallery-grid">
                  {selectedOrder.media.map((med) => {
                    const mediaUrl = med.fileUrl || med.mediaUrl || '';
                    const isVideo = med.mediaType?.startsWith('video') ||
                      /\.(mp4|mov|webm|avi)$/i.test(mediaUrl);
                    return (
                      <div
                        key={med.id}
                        className="portal-gallery-item"
                        onClick={() => setPreviewMedia({ url: mediaUrl, caption: med.caption, isVideo })}
                        title="Click để phóng to ảnh"
                      >
                        {isVideo ? (
                          <div className="portal-video-thumb-container">
                            <video src={mediaUrl} preload="metadata" />
                            <div className="portal-video-play-badge">▶</div>
                          </div>
                        ) : (
                          <img
                            src={mediaUrl}
                            alt={med.caption || 'Ảnh thiết bị'}
                            loading="lazy"
                            onError={(e) => {
                              const target = e.currentTarget;
                              target.style.display = 'none';
                              if (target.parentElement) {
                                target.parentElement.classList.add('media-load-error');
                              }
                            }}
                          />
                        )}
                        {med.caption && <span className="portal-gallery-caption">{med.caption}</span>}
                      </div>
                    );
                  })}
                </div>
              ) : (
                <p style={{ fontSize: '0.85rem', color: '#94a3b8', fontStyle: 'italic' }}>
                  Chưa có hình ảnh kiểm tra nào được chia sẻ.
                </p>
              )}
            </div>
          </div>
        ) : activeTab === 'track' ? (
          /* VIEW 2: QUICK TRACK FORM */
          <div className="track-hero-card">
            <div className="track-hero-header">
              <div className="track-hero-logo-box">
                <img
                  src="/app_logo.png"
                  alt="Logo ứng dụng"
                  className="track-hero-logo"
                  onError={(e) => {
                    e.currentTarget.style.display = 'none';
                  }}
                />
              </div>
              <h2>Tra Cứu Tiến Độ & Thông Tin Biến Tần</h2>
              <p>Chọn tra cứu theo mã đơn hàng hoặc nhập số Serial (S/N) trên tem QR biến tần</p>
            </div>

            <div className="portal-track-switcher" role="tablist">
              <button
                type="button"
                role="tab"
                aria-selected={trackMode === 'order'}
                className={`portal-track-mode-btn ${trackMode === 'order' ? 'active' : ''}`}
                onClick={() => setTrackMode('order')}
              >
                <FileText size={15} />
                <span>Theo Mã đơn & SĐT</span>
              </button>
              <button
                type="button"
                role="tab"
                aria-selected={trackMode === 'inverter'}
                className={`portal-track-mode-btn ${trackMode === 'inverter' ? 'active' : ''}`}
                onClick={() => setTrackMode('inverter')}
              >
                <Cpu size={15} />
                <span>Theo Số S/N (QR)</span>
              </button>
            </div>

            {trackMode === 'inverter' ? (
              <div className="portal-sn-track-panel">
                <div className="track-field">
                  <label htmlFor="track-inverter-sn">Số Serial (S/N) trên tem QR biến tần *</label>
                  <input
                    id="track-inverter-sn"
                    type="text"
                    placeholder="VD: SN-DEL-15092 hoặc dán mã từ tem QR..."
                    value={trackSerial}
                    onChange={(e) => setTrackSerial(e.target.value)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' && trackSerial.trim()) {
                        e.preventDefault();
                        window.location.hash = `#inverter/${encodeURIComponent(trackSerial.trim())}`;
                      }
                    }}
                  />
                </div>
                <p className="portal-sn-track-hint">
                  Hiển thị đầy đủ thông số thiết bị, lịch sử sửa chữa, trạng thái hiện tại và bảo hành của biến tần.
                </p>
                <button
                  type="button"
                  className="btn-track-submit"
                  disabled={!trackSerial.trim()}
                  onClick={() => {
                    const cleaned = trackSerial.trim();
                    if (!cleaned) return;
                    window.location.hash = `#inverter/${encodeURIComponent(cleaned)}`;
                  }}
                >
                  <Search size={18} />
                  <span>Xem thông tin biến tần</span>
                </button>
              </div>
            ) : (
              <form onSubmit={handleTrackSubmit} className="track-form">
                <div className="track-input-row">
                  <div className="track-field">
                    <label htmlFor="track-order-code">Mã đơn sửa chữa *</label>
                    <input
                      id="track-order-code"
                      type="text"
                      required
                      placeholder="VD: SC-20261017-001"
                      value={trackOrderCode}
                      onChange={(e) => setTrackOrderCode(e.target.value)}
                    />
                  </div>
                  <div className="track-field">
                    <label htmlFor="track-phone">Số điện thoại (hoặc 4 số cuối) *</label>
                    <input
                      id="track-phone"
                      type="text"
                      required
                      placeholder="VD: 0912345678 hoặc 5678"
                      value={trackPhone}
                      onChange={(e) => setTrackPhone(e.target.value)}
                    />
                  </div>
                </div>

                {trackError && (
                  <div className="track-error-banner">
                    <AlertCircle size={16} />
                    <span>{trackError}</span>
                  </div>
                )}

                <button
                  id="btn-portal-search-order"
                  type="submit"
                  className="btn-track-submit"
                  disabled={trackLoading}
                >
                  {trackLoading ? (
                    <>
                      <RefreshCw size={18} className="animate-spin" /> Đang tra cứu...
                    </>
                  ) : (
                    <>
                      <Search size={18} /> Tra cứu tiến độ ngay
                    </>
                  )}
                </button>
              </form>
            )}
          </div>
        ) : activeTab === 'warranties' && isAuth ? (
          /* VIEW 2.3: ELECTRONIC WARRANTY — ACTIVE WARRANTY DEVICES */
          <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
            <div
              style={{
                background: 'linear-gradient(135deg, #132668 0%, #1769e0 100%)',
                color: '#ffffff',
                borderRadius: '16px',
                padding: '20px 22px',
                display: 'flex',
                flexWrap: 'wrap',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: '14px',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                <div
                  style={{
                    width: '44px',
                    height: '44px',
                    borderRadius: '12px',
                    background: 'rgba(255,255,255,0.16)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <ShieldCheck size={24} />
                </div>
                <div>
                  <h3 style={{ margin: 0, fontSize: '1.15rem', fontWeight: 800 }}>
                    Bảo hành điện tử — Máy của bạn còn bảo hành
                  </h3>
                  <p style={{ margin: '4px 0 0', fontSize: '0.84rem', opacity: 0.9 }}>
                    Danh sách các thiết bị còn thời hạn bảo hành điện tử theo từng máy.
                  </p>
                </div>
              </div>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
                <span
                  style={{
                    background: 'rgba(255,255,255,0.18)',
                    padding: '6px 12px',
                    borderRadius: '999px',
                    fontSize: '0.82rem',
                    fontWeight: 700,
                  }}
                >
                  {activeWarranties.length} máy còn bảo hành
                </span>
                <button
                  type="button"
                  onClick={() => void fetchActiveWarranties()}
                  style={{
                    background: 'rgba(255,255,255,0.14)',
                    color: '#ffffff',
                    border: '1px solid rgba(255,255,255,0.28)',
                    borderRadius: '999px',
                    padding: '6px 12px',
                    fontSize: '0.8rem',
                    fontWeight: 600,
                    cursor: 'pointer',
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '6px',
                  }}
                >
                  <RefreshCw size={13} className={warrantiesLoading ? 'animate-spin' : ''} />
                  Làm mới
                </button>
              </div>
            </div>

            {activeWarranties.length > 0 && (
              <div style={{ position: 'relative', maxWidth: '420px' }}>
                <Search
                  size={16}
                  style={{
                    position: 'absolute',
                    left: '12px',
                    top: '50%',
                    transform: 'translateY(-50%)',
                    color: '#64748b',
                  }}
                />
                <input
                  type="text"
                  value={warrantySearchKeyword}
                  onChange={(e) => setWarrantySearchKeyword(e.target.value)}
                  placeholder="Tìm theo tên máy, loại máy, số Serial, mã đơn..."
                  style={{
                    width: '100%',
                    padding: '9px 12px 9px 36px',
                    borderRadius: '10px',
                    border: '1px solid #cbd5e1',
                    fontSize: '0.88rem',
                  }}
                />
              </div>
            )}

            {warrantiesLoading && activeWarranties.length === 0 ? (
              <div style={{ textAlign: 'center', padding: '48px 16px', color: '#64748b' }}>
                <RefreshCw size={24} className="animate-spin" style={{ margin: '0 auto 10px' }} />
                <p style={{ margin: 0 }}>Đang tải danh sách máy còn bảo hành...</p>
              </div>
            ) : (() => {
              const kw = warrantySearchKeyword.trim().toLowerCase();
              const filtered = kw
                ? activeWarranties.filter((w) =>
                    [w.deviceName, w.deviceType, w.serialNumber, w.orderCode, w.warrantyCode]
                      .filter(Boolean)
                      .some((v) => String(v).toLowerCase().includes(kw))
                  )
                : activeWarranties;

              if (filtered.length === 0) {
                return (
                  <div
                    style={{
                      background: '#ffffff',
                      border: '1px solid #e2e8f0',
                      borderRadius: '16px',
                      padding: '44px 20px',
                      textAlign: 'center',
                      color: '#475569',
                    }}
                  >
                    <ShieldCheck size={36} style={{ color: '#94a3b8', margin: '0 auto 10px' }} />
                    <div style={{ fontWeight: 700, fontSize: '0.98rem', color: '#0f172a' }}>
                      {activeWarranties.length === 0
                        ? 'Bạn chưa có máy nào còn thời hạn bảo hành'
                        : 'Không tìm thấy máy phù hợp với từ khóa'}
                    </div>
                    <p style={{ margin: '6px 0 0', fontSize: '0.84rem', color: '#64748b' }}>
                      {activeWarranties.length === 0
                        ? 'Các thiết bị sửa chữa hoàn tất còn hạn bảo hành sẽ tự động hiển thị tại đây.'
                        : 'Vui lòng thử tìm bằng tên thiết bị, số Serial hoặc mã đơn khác.'}
                    </p>
                  </div>
                );
              }

              return (
                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))',
                    gap: '14px',
                  }}
                >
                  {filtered.map((item) => {
                    const days = typeof item.daysRemaining === 'number' ? item.daysRemaining : null;
                    const expiringSoon = days !== null && days <= 30;
                    const badgeLabel =
                      days === null
                        ? 'Còn bảo hành'
                        : days === 0
                          ? 'Hết hạn hôm nay'
                          : expiringSoon
                            ? `Sắp hết hạn • Còn ${days} ngày`
                            : `Còn ${days} ngày`;
                    const formatDate = (val?: string | null) =>
                      val ? new Date(val).toLocaleDateString('vi-VN') : '—';

                    return (
                      <div
                        key={`${item.orderId}-${item.deviceId}`}
                        style={{
                          background: '#ffffff',
                          border: '1px solid #e2e8f0',
                          borderRadius: '14px',
                          padding: '16px',
                          display: 'flex',
                          flexDirection: 'column',
                          gap: '10px',
                          boxShadow: '0 1px 3px rgba(15, 23, 42, 0.04)',
                        }}
                      >
                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: '8px' }}>
                          <div>
                            <div style={{ fontWeight: 800, fontSize: '0.98rem', color: '#0f172a' }}>
                              {item.deviceName}
                            </div>
                            <div style={{ fontSize: '0.78rem', color: '#64748b', marginTop: '2px' }}>
                              {item.deviceType ? `${item.deviceType}` : ''}
                              {item.deviceType && item.serialNumber ? ' • ' : ''}
                              {item.serialNumber ? `S/N: ${item.serialNumber}` : ''}
                            </div>
                          </div>
                          <span
                            style={{
                              padding: '4px 9px',
                              borderRadius: '999px',
                              fontSize: '0.74rem',
                              fontWeight: 700,
                              whiteSpace: 'nowrap',
                              background: expiringSoon ? '#fef3c7' : '#dcfce7',
                              color: expiringSoon ? '#b45309' : '#15803d',
                            }}
                          >
                            {badgeLabel}
                          </span>
                        </div>

                        <div
                          style={{
                            display: 'grid',
                            gridTemplateColumns: '1fr 1fr',
                            gap: '8px',
                            background: '#f8fafc',
                            border: '1px solid #eef2f6',
                            borderRadius: '10px',
                            padding: '10px 12px',
                            fontSize: '0.8rem',
                          }}
                        >
                          <div>
                            <div style={{ color: '#64748b', fontSize: '0.72rem' }}>Mã bảo hành</div>
                            <div style={{ fontWeight: 700, color: '#0f172a' }}>{item.warrantyCode || item.orderCode}</div>
                          </div>
                          <div>
                            <div style={{ color: '#64748b', fontSize: '0.72rem' }}>Gói bảo hành</div>
                            <div style={{ fontWeight: 700, color: '#0f172a' }}>{item.warrantyPackageLabel || 'Tiêu chuẩn'}</div>
                          </div>
                          <div>
                            <div style={{ color: '#64748b', fontSize: '0.72rem' }}>Ngày bắt đầu</div>
                            <div style={{ fontWeight: 600, color: '#334155' }}>{formatDate(item.warrantyStartDate)}</div>
                          </div>
                          <div>
                            <div style={{ color: '#64748b', fontSize: '0.72rem' }}>Hạn bảo hành</div>
                            <div style={{ fontWeight: 700, color: expiringSoon ? '#b45309' : '#0f172a' }}>
                              {item.warrantyExpiry ? formatDate(item.warrantyExpiry) : 'Theo phiếu BH'}
                            </div>
                          </div>
                        </div>

                        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '8px', paddingTop: '2px' }}>
                          <button
                            type="button"
                            onClick={async () => {
                              setDetailLoading(true);
                              const detailRes = await getMyCustomerOrderDetail(item.orderId);
                              setDetailLoading(false);
                              if (detailRes.success && detailRes.data) {
                                setSelectedOrder(detailRes.data);
                              }
                            }}
                            style={{
                              background: 'transparent',
                              border: 'none',
                              color: '#1d4ed8',
                              fontWeight: 700,
                              fontSize: '0.8rem',
                              cursor: 'pointer',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '5px',
                              padding: '4px 0',
                            }}
                          >
                            <FileText size={14} /> Xem đơn hàng
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              setFeedbackInitialOrderCode(item.orderCode);
                              setFeedbackInitialMode('CREATE');
                              setActiveTab('feedbacks');
                              setSelectedOrder(null);
                            }}
                            style={{
                              background: 'transparent',
                              border: 'none',
                              color: '#dc2626',
                              fontWeight: 700,
                              fontSize: '0.8rem',
                              cursor: 'pointer',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '5px',
                              padding: '4px 0',
                            }}
                          >
                            <AlertTriangle size={14} /> Báo sự cố bảo hành
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              );
            })()}
          </div>
        ) : activeTab === 'requests' && isAuth ? (
          /* VIEW 2.4: CUSTOMER NEW REPAIR REQUESTS */
          <CustomerRepairRequestPortalTab
            customerPhone={accountProfile?.phone || customerProfile?.phone || null}
            onPhoneSaved={() => {
              void fetchAccountProfile();
            }}
            onPreviewImage={(url, caption) => setPreviewMedia({ url, caption })}
            onOpenOrderById={async (orderId) => {
              setDetailLoading(true);
              const detailRes = await getMyCustomerOrderDetail(orderId);
              setDetailLoading(false);
              if (detailRes.success && detailRes.data) {
                setSelectedOrder(detailRes.data);
                setActiveTab('orders');
              }
            }}
          />
        ) : activeTab === 'services' && isAuth ? (
          /* VIEW 2.45: CUSTOMER SERVICE BOOKING */
          <CustomerServicesPortalTab
            customerPhone={accountProfile?.phone || customerProfile?.phone || null}
            onPhoneSaved={() => {
              void fetchAccountProfile();
            }}
          />
        ) : activeTab === 'feedbacks' && isAuth ? (
          /* VIEW 2.5: CUSTOMER FEEDBACK & WARRANTY CLAIM */
          <CustomerFeedbackPortalTab
            orders={orders}
            initialOrderCode={feedbackInitialOrderCode}
            initialViewMode={feedbackInitialMode}
            customerEmail={accountProfile?.email || customerProfile?.email || null}
            customerPhone={accountProfile?.phone || customerProfile?.phone || null}
            supportZaloUrl={portalZaloUrl || null}
            supportEmail={portalSupportEmail || null}
            onOpenDirectChat={() => {
              setActiveTab('chat');
              setSelectedOrder(null);
            }}
            onPreviewImage={(url, caption) => setPreviewMedia({ url, caption })}
          />
        ) : activeTab === 'chat' && isAuth ? (
          /* VIEW 2.6: DIRECT CUSTOMER SUPPORT CHAT */
          <CustomerSupportChatPortalTab
            currentUserId={currentUser?.id}
            hotlineNumber={portalHotline}
            zaloUrl={portalZaloUrl || undefined}
            supportEmail={portalSupportEmail || undefined}
            orders={orders}
            onUnreadCleared={() => setSupportChatUnreadCount(0)}
          />
        ) : (
          /* VIEW 3: MY ORDERS LIST (When Authenticated) */
          <div>
            {/* PENDING & PAYABLE QUOTATIONS ACTION CENTER */}
            {(pendingQuotations.length > 0 || payableQuotations.length > 0) && (() => {
              const allActionItems = [
                ...pendingQuotations.map((q) => ({ kind: 'pending' as const, q })),
                ...payableQuotations.map((q) => ({ kind: 'payment' as const, q })),
              ];
              const visibleItems = showAllQuotations ? allActionItems : allActionItems.slice(0, 1);
              const hiddenCount = allActionItems.length - visibleItems.length;

              return (
                <section className="portal-action-center" aria-label="Báo giá và thanh toán cần xử lý">
                  <div className="portal-action-center-header">
                    <div className="portal-action-center-title">
                      <span className="portal-action-pulse" aria-hidden="true" />
                      <strong>Cần xử lý ({allActionItems.length})</strong>
                      <span className="portal-action-summary">
                        {pendingQuotations.length > 0 ? `${pendingQuotations.length} chờ duyệt` : ''}
                        {pendingQuotations.length > 0 && payableQuotations.length > 0 ? ' · ' : ''}
                        {payableQuotations.length > 0 ? `${payableQuotations.length} chờ thanh toán` : ''}
                      </span>
                    </div>
                    {allActionItems.length > 1 && (
                      <button
                        type="button"
                        className="portal-action-toggle-btn"
                        onClick={() => setShowAllQuotations((prev) => !prev)}
                      >
                        {showAllQuotations ? 'Thu gọn' : `Xem tất cả (+${hiddenCount})`}
                        <ChevronDown
                          size={14}
                          className={showAllQuotations ? 'portal-chevron rotate' : 'portal-chevron'}
                        />
                      </button>
                    )}
                  </div>

                  <div className="portal-quotations-banner-list">
                    {visibleItems.map(({ kind, q }) => {
                      if (kind === 'pending') {
                        return (
                          <div key={q.id} className="portal-quotation-banner is-pending">
                            <div className="pq-banner-left">
                              <div className="pq-banner-icon">
                                <FileText size={18} />
                              </div>
                              <div className="pq-banner-info">
                                <div className="pq-banner-title-row">
                                  <span className="pq-banner-badge">Chờ xác nhận</span>
                                  <strong className="pq-quote-code">{q.quoteCode}</strong>
                                  <span className="pq-banner-meta">
                                    • {q.items.length} thiết bị ({q.items.map((it) => it.orderCode).join(', ')})
                                  </span>
                                </div>
                                <p className="pq-banner-sub">
                                  Dự kiến:{' '}
                                  <strong>{q.totalEstimatedAmount.toLocaleString('vi-VN')} đ</strong> — Kiểm tra lỗi & chọn gói bảo hành để sửa chữa.
                                </p>
                              </div>
                            </div>
                            <button
                              type="button"
                              className="pq-banner-cta"
                              onClick={() => setActiveQuotationModal({ quotation: q })}
                            >
                              Xem & Xác nhận ngay
                            </button>
                          </div>
                        );
                      }

                      const hasPendingProof = q.paymentProofs?.some((p) => p.status === 'PENDING_VERIFY');
                      return (
                        <div key={q.id} className="portal-quotation-banner is-payment">
                          <div className="pq-banner-left">
                            <div className="pq-banner-icon payment">
                              <FileText size={18} />
                            </div>
                            <div className="pq-banner-info">
                              <div className="pq-banner-title-row">
                                <span className="pq-banner-badge payment">
                                  {hasPendingProof ? 'Đang đối soát CK' : 'Chờ thanh toán'}
                                </span>
                                <strong className="pq-quote-code">{q.quoteCode}</strong>
                                <span className="pq-banner-meta">
                                  • {q.items.filter((i) => i.decision === 'APPROVED').length}/{q.items.length} thiết bị đã duyệt
                                </span>
                              </div>
                              <p className="pq-banner-sub">
                                Thanh toán:{' '}
                                <strong>{q.totalApprovedAmount.toLocaleString('vi-VN')} đ</strong>
                                {hasPendingProof
                                  ? ' — Chứng từ đang chờ kế toán xác nhận.'
                                  : ' — Quét mã VietQR & tải ảnh chuyển khoản.'}
                              </p>
                            </div>
                          </div>
                          <button
                            type="button"
                            className="pq-banner-cta secondary"
                            onClick={() => setActiveQuotationModal({ quotation: q })}
                          >
                            {hasPendingProof ? 'Xem chứng từ' : 'Thanh toán / QR'}
                          </button>
                        </div>
                      );
                    })}
                  </div>
                </section>
              );
            })()}

            {/* METRICS KPI OVERVIEW */}
            {orders.length > 0 && (
              <div className="portal-metrics-overview">
                <div
                  className={`portal-metric-card ${selectedStatusFilter === 'ALL' ? 'active' : ''}`}
                  onClick={() => setSelectedStatusFilter('ALL')}
                  title="Nhấn để xem toàn bộ đơn hàng"
                >
                  <div className="metric-icon-box total">
                    <Package size={20} />
                  </div>
                  <div className="metric-content">
                    <span className="metric-label">Tổng đơn hàng</span>
                    <span className="metric-val">{metrics.total}</span>
                  </div>
                </div>

                <div
                  className={`portal-metric-card ${selectedStatusFilter === 'PROCESSING' ? 'active' : ''}`}
                  onClick={() => setSelectedStatusFilter('PROCESSING')}
                  title="Nhấn để xem các đơn đang trong quá trình tiếp nhận, kiểm tra hoặc sửa chữa"
                >
                  <div className="metric-icon-box processing">
                    <Wrench size={20} />
                  </div>
                  <div className="metric-content">
                    <span className="metric-label">Đang xử lý / sửa</span>
                    <span className="metric-val">{metrics.processing}</span>
                  </div>
                </div>

                <div
                  className={`portal-metric-card ${selectedStatusFilter === 'COMPLETED' ? 'active' : ''}`}
                  onClick={() => setSelectedStatusFilter('COMPLETED')}
                  title="Nhấn để xem các đơn đã sửa xong, kiểm thử hoàn tất"
                >
                  <div className="metric-icon-box completed">
                    <CheckCircle2 size={20} />
                  </div>
                  <div className="metric-content">
                    <span className="metric-label">Đã sửa xong</span>
                    <span className="metric-val">{metrics.completed}</span>
                  </div>
                </div>

                <div
                  className={`portal-metric-card ${selectedStatusFilter === 'DELIVERED' ? 'active' : ''}`}
                  onClick={() => setSelectedStatusFilter('DELIVERED')}
                  title="Nhấn để xem các đơn đã bàn giao cho khách"
                >
                  <div className="metric-icon-box delivered">
                    <PackageCheck size={20} />
                  </div>
                  <div className="metric-content">
                    <span className="metric-label">Đã bàn giao</span>
                    <span className="metric-val">{metrics.delivered}</span>
                  </div>
                </div>
              </div>
            )}

            {/* ADVANCED FILTER & SEARCH TOOLBAR */}
            {orders.length > 0 && (
              <div className="portal-filter-container">
                {/* TOP ROW: SEARCH + TIME FILTER + DEVICE FILTER + SORT */}
                <div className="portal-filter-top">
                  <div className="portal-search-wrapper">
                    <Search size={16} className="search-icon" />
                    <input
                      type="text"
                      placeholder="Tìm theo mã đơn, model máy, sê-ri, lỗi..."
                      value={orderSearchKeyword}
                      onChange={(e) => setOrderSearchKeyword(e.target.value)}
                    />
                    {orderSearchKeyword && (
                      <button
                        type="button"
                        className="btn-clear-search"
                        onClick={() => setOrderSearchKeyword('')}
                        title="Xóa tìm kiếm"
                      >
                        <X size={14} />
                      </button>
                    )}
                  </div>

                  <div className="portal-filter-controls">
                    {/* Time filter */}
                    <div className="portal-select-wrapper">
                      <Calendar size={14} className="select-icon" />
                      <select
                        value={selectedTimeFilter}
                        onChange={(e) => setSelectedTimeFilter(e.target.value)}
                        aria-label="Lọc theo thời gian"
                      >
                        <option value="ALL">Tất cả thời gian</option>
                        <option value="30_DAYS">30 ngày gần nhất</option>
                        <option value="THIS_MONTH">Trong tháng này</option>
                        <option value="3_MONTHS">3 tháng gần nhất</option>
                        <option value="THIS_YEAR">Trong năm nay</option>
                      </select>
                      <ChevronDown size={13} className="select-arrow" />
                    </div>

                    {/* Device filter */}
                    {availableDeviceTypes.length > 0 && (
                      <div className="portal-select-wrapper">
                        <Cpu size={14} className="select-icon" />
                        <select
                          value={selectedDeviceType}
                          onChange={(e) => setSelectedDeviceType(e.target.value)}
                          aria-label="Lọc theo loại thiết bị"
                        >
                          <option value="ALL">Tất cả thiết bị ({availableDeviceTypes.length})</option>
                          {availableDeviceTypes.map((type) => (
                            <option key={type} value={type}>
                              {type}
                            </option>
                          ))}
                        </select>
                        <ChevronDown size={13} className="select-arrow" />
                      </div>
                    )}

                    {/* Sort */}
                    <div className="portal-select-wrapper">
                      <ArrowUpDown size={14} className="select-icon" />
                      <select
                        value={sortBy}
                        onChange={(e) => setSortBy(e.target.value as any)}
                        aria-label="Sắp xếp danh sách"
                      >
                        <option value="newest">Mới nhất trước</option>
                        <option value="oldest">Cũ nhất trước</option>
                        <option value="estimated">Theo ngày hẹn giao</option>
                        <option value="code">Theo mã đơn (A-Z)</option>
                      </select>
                      <ChevronDown size={13} className="select-arrow" />
                    </div>
                  </div>
                </div>

                {/* BOTTOM ROW: STATUS FILTER PILLS */}
                <div className="portal-status-pills-bar">
                  {[
                    { key: 'ALL', label: 'Tất cả', count: statusCounts.ALL },
                    { key: 'PROCESSING', label: 'Đang xử lý', count: statusCounts.PROCESSING },
                    ...activeMainWorkflowSteps.map((step) => ({
                      key: `STEP:${step.id}`,
                      label: step.name,
                      count: orders.filter((o) => filterByStatus(o, `STEP:${step.id}`)).length,
                    })),
                    ...(statusCounts.CANCELLED > 0
                      ? [{ key: 'CANCELLED', label: 'Đã hủy', count: statusCounts.CANCELLED }]
                      : []),
                    ...(statusCounts.RETURNED > 0
                      ? [{ key: 'RETURNED', label: 'Đã trả hàng', count: statusCounts.RETURNED }]
                      : []),
                  ].map((tab) => (
                    <button
                      key={tab.key}
                      type="button"
                      className={`portal-filter-pill-btn ${selectedStatusFilter === tab.key ? 'active' : ''}`}
                      onClick={() => setSelectedStatusFilter(tab.key)}
                    >
                      <span>{tab.label}</span>
                      <span className="pill-count-tag">{tab.count}</span>
                    </button>
                  ))}
                </div>

                {/* ACTIVE FILTER CHIPS & RESET BUTTON */}
                {isFiltering && (
                  <div className="portal-active-filters-row">
                    <div className="active-filters-chips">
                      <span className="active-filters-label">Đang áp dụng:</span>
                      {selectedStatusFilter !== 'ALL' && (
                        <span className="filter-chip">
                          Trạng thái: <strong>{getStatusFilterLabel(selectedStatusFilter)}</strong>
                          <button type="button" onClick={() => setSelectedStatusFilter('ALL')} title="Bỏ lọc trạng thái">✕</button>
                        </span>
                      )}
                      {selectedTimeFilter !== 'ALL' && (
                        <span className="filter-chip">
                          Thời gian: <strong>{getTimeLabel(selectedTimeFilter)}</strong>
                          <button type="button" onClick={() => setSelectedTimeFilter('ALL')} title="Bỏ lọc thời gian">✕</button>
                        </span>
                      )}
                      {selectedDeviceType !== 'ALL' && (
                        <span className="filter-chip">
                          Thiết bị: <strong>{selectedDeviceType}</strong>
                          <button type="button" onClick={() => setSelectedDeviceType('ALL')} title="Bỏ lọc thiết bị">✕</button>
                        </span>
                      )}
                      {orderSearchKeyword.trim() && (
                        <span className="filter-chip">
                          Từ khóa: <strong>"{orderSearchKeyword.trim()}"</strong>
                          <button type="button" onClick={() => setOrderSearchKeyword('')} title="Xóa từ khóa">✕</button>
                        </span>
                      )}
                    </div>

                    <button
                      type="button"
                      className="btn-reset-filters"
                      onClick={handleResetFilters}
                    >
                      <RotateCcw size={12} />
                      Đặt lại bộ lọc
                    </button>
                  </div>
                )}
              </div>
            )}

            {/* ORDERS HEADER BAR */}
            <div className="portal-orders-header">
              <h2 className="portal-orders-title">
                Đơn hàng của Quý khách
                {orders.length > 0 && (
                  <span className="portal-orders-count-badge">
                    {sortedAndFilteredOrders.length} / {orders.length} đơn
                  </span>
                )}
              </h2>
            </div>

            {ordersLoading ? (
              <div style={{ textAlign: 'center', padding: '50px', color: '#64748b' }}>
                <RefreshCw size={26} className="animate-spin" style={{ margin: '0 auto 10px' }} />
                <p>Đang tải danh sách đơn hàng của bạn...</p>
              </div>
            ) : orders.length === 0 ? (
              <div className="track-hero-card" style={{ textAlign: 'center' }}>
                <Package size={40} style={{ color: '#94a3b8', margin: '0 auto 12px' }} />
                <h3>Chưa có đơn hàng nào</h3>
                <p>Quý khách chưa có đơn sửa chữa nào được liên kết với tài khoản này.</p>
              </div>
            ) : sortedAndFilteredOrders.length === 0 ? (
              <div className="portal-empty-filtered">
                <div className="empty-filter-icon">
                  <Search size={28} />
                </div>
                <h3>Không tìm thấy đơn hàng phù hợp</h3>
                <p>Không có đơn sửa chữa nào khớp với bộ lọc hoặc từ khóa tìm kiếm hiện tại.</p>
                <button
                  type="button"
                  className="btn-portal-reset"
                  onClick={handleResetFilters}
                >
                  <RotateCcw size={14} /> Xóa bộ lọc & xem tất cả ({orders.length} đơn)
                </button>
              </div>
            ) : (
              <div className="portal-orders-grid">
                {sortedAndFilteredOrders.map((ord) => {
                  const receivedStr = ord.receivedAt || ord.receivedDate;
                  const estimatedStr = ord.estimatedDone || ord.expectedDeliveryDate;
                  const isTerminalOrd =
                    ord.workflowStepType === 'TERMINAL' ||
                    ord.status === 'CANCELLED' ||
                    ord.status === 'RETURNED';
                  const currentStepIdx = resolveOrderStepIndex(ord, activeMainWorkflowSteps);
                  const stepObj = activeMainWorkflowSteps[currentStepIdx];
                  const stepText = isTerminalOrd
                    ? ''
                    : `Bước ${currentStepIdx + 1}/${Math.max(activeMainWorkflowSteps.length, 1)}: ${
                        ord.workflowStepName || stepObj?.name || getVietnameseStatus(ord.status, ord.statusLabel)
                      }`;

                  return (
                    <div
                      key={ord.id}
                      className="portal-order-card"
                      onClick={() => handleOpenMyOrderDetail(ord.id)}
                    >
                      <div>
                        <div className="card-top-row">
                          <span className="order-code-badge">{ord.orderCode}</span>
                          {renderStatusBadge(
                            ord.status,
                            ord.workflowStepName || ord.statusLabel || ord.friendlyStatus,
                            false,
                            ord.workflowStepColor
                          )}
                        </div>
                        {(() => {
                          const matchedQ = findQuotationForOrder(ord.id);
                          if (matchedQ && matchedQ.status === 'SENT') {
                            return (
                              <button
                                type="button"
                                className="portal-card-quote-pill"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  setActiveQuotationModal({
                                    quotation: matchedQ,
                                    initialOrderId: ord.id,
                                  });
                                }}
                              >
                                <FileText size={12} />
                                <span>Có báo giá mới ({matchedQ.quoteCode}) — Nhấn để duyệt</span>
                              </button>
                            );
                          }
                          if (isOrderAwaitingCustomerConfirmation(ord)) {
                            return (
                              <div className="portal-confirm-warning-pill" role="status">
                                <AlertTriangle size={12} />
                                <span>Chờ xác nhận</span>
                              </div>
                            );
                          }
                          return null;
                        })()}
                        <h4 className="order-title">
                          {ord.orderTitle || ord.deviceName || ord.deviceType || 'Đơn sửa chữa thiết bị'}
                        </h4>
                        {(ord.deviceType || ord.deviceName) && (
                          <div className="order-device-tag">
                            <Cpu size={12} />
                            <span>{ord.deviceType || ord.deviceName}</span>
                          </div>
                        )}
                      </div>

                      <div className="order-meta-info">
                        {stepText && (
                          <div className="meta-progress-block">
                            <div className="meta-row meta-progress-row">
                              <span className="step-hint-badge">{stepText}</span>
                              <span className="meta-progress-pct">
                                {Math.round(((currentStepIdx + 1) / Math.max(activeMainWorkflowSteps.length, 1)) * 100)}%
                              </span>
                            </div>
                            <div className="portal-order-progress-track">
                              <div
                                className="portal-order-progress-fill"
                                style={{
                                  width: `${Math.min(
                                    100,
                                    Math.max(8, Math.round(((currentStepIdx + 1) / Math.max(activeMainWorkflowSteps.length, 1)) * 100))
                                  )}%`,
                                }}
                              />
                            </div>
                          </div>
                        )}
                        {ord.serialNumber && (
                          <div className="meta-row">
                            <span>Số sê-ri:</span>
                            <strong>{ord.serialNumber}</strong>
                          </div>
                        )}
                        <div className="meta-row">
                          <span>Số lượng thiết bị:</span>
                          <strong>{ord.deviceCount ?? ord.devicesCount ?? 1} máy</strong>
                        </div>
                        {receivedStr && (
                          <div className="meta-row">
                            <span>Ngày nhận:</span>
                            <span>{new Date(receivedStr).toLocaleDateString('vi-VN')}</span>
                          </div>
                        )}
                        {estimatedStr && (
                          <div className="meta-row">
                            <span>Dự kiến giao:</span>
                            <span style={{ color: '#4778b8', fontWeight: 600 }}>
                              {new Date(estimatedStr).toLocaleDateString('vi-VN')}
                            </span>
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}
      </main>

      {/* FOOTER */}
      <footer className="portal-footer">
        <p>© 2026 Hệ Thống Sửa Chữa Biến Tần — Cổng thông tin & tra cứu khách hàng trực tuyến.</p>
        {isAuth && (
          <div className="portal-footer-account">
            <span>Tài khoản: <strong>{customerProfile?.customerName || currentUser?.fullName || currentUser?.username}</strong></span>
            <span className="portal-footer-dot">•</span>
            <button
              type="button"
              className="portal-footer-link"
              onClick={() => setIsChangePasswordOpen(true)}
            >
              <Key size={12} />
              {accountProfile?.hasPassword === false ? 'Thiết lập mật khẩu' : 'Đổi mật khẩu'}
            </button>
            <span className="portal-footer-dot">•</span>
            <button
              type="button"
              className="portal-footer-link portal-footer-logout"
              onClick={() => void handleLogoutAction()}
            >
              <LogOut size={12} />
              Đăng xuất
            </button>
          </div>
        )}
      </footer>

      {/* MODAL: HỒ SƠ TÀI KHOẢN & AVATAR */}
      {isProfileModalOpen && (
        <div className="portal-modal-overlay">
          <div className="portal-modal-card">
            <div className="portal-modal-header">
              <h3>
                <UserCog size={18} className="text-blue-600" />
                Hồ sơ tài khoản & Ảnh đại diện
              </h3>
              <button
                type="button"
                className="portal-modal-close"
                onClick={() => {
                  setIsProfileModalOpen(false);
                  setProfileError(null);
                  setProfileSuccess(null);
                }}
              >
                ✕
              </button>
            </div>

            <div className="portal-modal-body">
              {profileSuccess && (
                <div className="portal-success-banner">
                  <CheckCircle2 size={16} />
                  <span>{profileSuccess}</span>
                </div>
              )}

              {profileError && (
                <div className="track-error-banner" style={{ marginBottom: '14px' }}>
                  <AlertCircle size={16} />
                  <span>{profileError}</span>
                </div>
              )}

              {/* AVATAR UPLOAD SECTION */}
              <div className="portal-avatar-upload-section">
                <input
                  type="file"
                  ref={avatarInputRef}
                  style={{ display: 'none' }}
                  accept="image/png,image/jpeg,image/jpg,image/webp"
                  onChange={handleAvatarFileSelected}
                />
                <div
                  className="portal-avatar-large-wrapper"
                  onClick={() => avatarInputRef.current?.click()}
                  title="Nhấn để đổi ảnh đại diện"
                >
                  {accountProfile?.avatarUrl || currentUser?.avatarUrl ? (
                    <img
                      src={accountProfile?.avatarUrl || currentUser?.avatarUrl}
                      alt="Avatar"
                      className="portal-avatar-large-img"
                    />
                  ) : (
                    <div className="portal-avatar-large-placeholder">
                      <User size={38} />
                    </div>
                  )}
                  <div className="portal-avatar-overlay">
                    <Camera size={20} />
                    <span>{avatarUploading ? 'Đang tải...' : 'Đổi ảnh'}</span>
                  </div>
                </div>

                <button
                  type="button"
                  className="btn-portal-change-avatar"
                  onClick={() => avatarInputRef.current?.click()}
                  disabled={avatarUploading}
                >
                  <Camera size={14} />
                  <span>{avatarUploading ? 'Đang cập nhật ảnh...' : 'Tải lên ảnh mới'}</span>
                </button>
                <span className="portal-avatar-hint">
                  Hỗ trợ PNG, JPG, JPEG, WEBP. Tối đa 10 MB.
                </span>
              </div>

              {/* PROFILE FORM */}
              <form onSubmit={handleProfileSubmit}>
                <div className="portal-field-group">
                  <label>Tên người liên hệ (Họ và tên) *</label>
                  <input
                    type="text"
                    required
                    maxLength={100}
                    placeholder="Nhập họ và tên người liên hệ"
                    value={profileContactName}
                    onChange={(e) => setProfileContactName(e.target.value)}
                  />
                </div>

                <div className="portal-field-group">
                  <label>Số điện thoại liên hệ</label>
                  <input
                    type="tel"
                    placeholder="Ví dụ: 0912345678"
                    value={profilePhone}
                    onChange={(e) => setProfilePhone(e.target.value)}
                  />
                </div>

                <div className="portal-field-group">
                  <label>Email liên hệ</label>
                  <input
                    type="email"
                    placeholder="Ví dụ: contact@company.com"
                    value={profileEmail}
                    onChange={(e) => setProfileEmail(e.target.value)}
                  />
                </div>

                {/* READ-ONLY COMPANY INFO */}
                <div className="portal-info-box">
                  <div className="portal-info-box-title">
                    <Building2 size={15} />
                    <span>Thông tin doanh nghiệp liên kết</span>
                  </div>
                  <div className="portal-info-box-row">
                    <span>Khách hàng / Công ty:</span>
                    <span className="portal-info-box-val">
                      {accountProfile?.customerName || customerProfile?.customerName || 'Đang cập nhật'}
                    </span>
                  </div>
                  <div className="portal-info-box-row">
                    <span>Mã khách hàng:</span>
                    <span className="portal-info-box-val">
                      {accountProfile?.customerCode || customerProfile?.customerCode || '—'}
                    </span>
                  </div>
                  {accountProfile?.companyTaxCode && (
                    <div className="portal-info-box-row">
                      <span>Mã số thuế:</span>
                      <span className="portal-info-box-val">{accountProfile.companyTaxCode}</span>
                    </div>
                  )}
                  {accountProfile?.companyAddress && (
                    <div className="portal-info-box-row">
                      <span>Địa chỉ:</span>
                      <span className="portal-info-box-val" style={{ textAlign: 'right', maxWidth: '60%' }}>
                        {accountProfile.companyAddress}
                      </span>
                    </div>
                  )}
                </div>

                <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '20px' }}>
                  <button
                    type="button"
                    className="btn-portal-logout"
                    onClick={() => setIsProfileModalOpen(false)}
                    disabled={profileLoading}
                  >
                    Đóng
                  </button>
                  <button
                    type="submit"
                    className="btn-portal-login"
                    disabled={profileLoading}
                  >
                    {profileLoading ? 'Đang lưu...' : 'Lưu thông tin'}
                  </button>
                </div>
              </form>

              {/* GOOGLE ACCOUNT LINKING SECTION */}
              <div
                className="portal-info-box"
                style={{ marginTop: '18px', borderTop: '1px solid #e2e8f0', paddingTop: '14px' }}
              >
                <div className="portal-info-box-title">
                  <span>Liên kết đăng nhập Google</span>
                </div>
                {accountProfile?.googleLinked ? (
                  <div style={{ fontSize: '0.84rem', color: '#166534', display: 'flex', alignItems: 'center', gap: '6px', marginTop: '6px' }}>
                    <CheckCircle2 size={15} />
                    <span>
                      Đã liên kết Google: <strong>{accountProfile.googleEmail || accountProfile.email}</strong>
                    </span>
                  </div>
                ) : (
                  <div style={{ marginTop: '8px' }}>
                    <p style={{ margin: '0 0 10px', fontSize: '0.8rem', color: '#64748b' }}>
                      Liên kết tài khoản Google để đăng nhập nhanh 1 chạm mà không cần nhập mật khẩu.
                    </p>
                    <GoogleSignInButton
                      text="continue_with"
                      width={280}
                      disabled={googleLinkLoading}
                      onCredential={handleLinkGoogleAccount}
                      onError={(msg) => setProfileError(msg)}
                    />
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>
      )}

      {/* MODAL: ĐỔI / THIẾT LẬP MẬT KHẨU */}
      {isChangePasswordOpen && (
        <div className="portal-modal-overlay">
          <div className="portal-modal-card">
            <div className="portal-modal-header">
              <h3>
                <Key size={18} className="text-blue-600" />
                {accountProfile?.hasPassword === false ? 'Thiết lập mật khẩu tài khoản' : 'Đổi mật khẩu tài khoản'}
              </h3>
              <button
                type="button"
                className="portal-modal-close"
                onClick={() => {
                  setIsChangePasswordOpen(false);
                  setChangePwdError(null);
                  setChangePwdSuccess(null);
                }}
              >
                ✕
              </button>
            </div>
            <form onSubmit={handleChangePasswordSubmit} className="portal-modal-body">
              {changePwdSuccess && (
                <div className="portal-success-banner">
                  <CheckCircle2 size={16} />
                  <span>{changePwdSuccess}</span>
                </div>
              )}

              {changePwdError && (
                <div className="track-error-banner" style={{ marginBottom: '14px' }}>
                  <AlertCircle size={16} />
                  <span>{changePwdError}</span>
                </div>
              )}

              {accountProfile?.hasPassword !== false && (
                <div className="portal-field-group">
                  <label>Mật khẩu hiện tại *</label>
                  <div style={{ position: 'relative' }}>
                    <input
                      type={showPwd ? 'text' : 'password'}
                      required
                      placeholder="Nhập mật khẩu hiện tại"
                      value={currentPassword}
                      onChange={(e) => setCurrentPassword(e.target.value)}
                    />
                    <button
                      type="button"
                      onClick={() => setShowPwd(!showPwd)}
                      style={{
                        position: 'absolute',
                        right: '10px',
                        top: '50%',
                        transform: 'translateY(-50%)',
                        background: 'none',
                        border: 'none',
                        cursor: 'pointer',
                        color: '#64748b',
                      }}
                    >
                      {showPwd ? <EyeOff size={16} /> : <Eye size={16} />}
                    </button>
                  </div>
                </div>
              )}

              <div className="portal-field-group">
                <label>Mật khẩu mới (tối thiểu 8 ký tự, gồm chữ hoa, thường & số) *</label>
                <div style={{ position: 'relative' }}>
                  <input
                    type={showPwd ? 'text' : 'password'}
                    required
                    placeholder="Nhập mật khẩu mới"
                    value={newPassword}
                    onChange={(e) => setNewPassword(e.target.value)}
                  />
                  {accountProfile?.hasPassword === false && (
                    <button
                      type="button"
                      onClick={() => setShowPwd(!showPwd)}
                      style={{
                        position: 'absolute',
                        right: '10px',
                        top: '50%',
                        transform: 'translateY(-50%)',
                        background: 'none',
                        border: 'none',
                        cursor: 'pointer',
                        color: '#64748b',
                      }}
                    >
                      {showPwd ? <EyeOff size={16} /> : <Eye size={16} />}
                    </button>
                  )}
                </div>
              </div>

              <div className="portal-field-group">
                <label>Xác nhận mật khẩu mới *</label>
                <input
                  type={showPwd ? 'text' : 'password'}
                  required
                  placeholder="Nhập lại mật khẩu mới"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                />
              </div>

              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '10px', marginTop: '20px' }}>
                <button
                  type="button"
                  className="btn-portal-logout"
                  onClick={() => setIsChangePasswordOpen(false)}
                  disabled={changePwdLoading}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  className="btn-portal-login"
                  disabled={changePwdLoading}
                >
                  {changePwdLoading ? 'Đang cập nhật...' : 'Cập nhật mật khẩu'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* CUSTOMER QUOTATION CONFIRMATION & PAYMENT MODAL */}
      {activeQuotationModal && (
        <CustomerQuotationModal
          quotation={activeQuotationModal.quotation}
          hotlineNumber={portalHotline}
          initialOrderId={activeQuotationModal.initialOrderId}
          onClose={() => setActiveQuotationModal(null)}
          onUpdated={handleQuotationUpdated}
        />
      )}

      {/* LIGHTBOX PREVIEW MODAL */}
      {previewMedia && (
        <div className="portal-lightbox-overlay" onClick={() => setPreviewMedia(null)}>
          <div className="portal-lightbox-content" onClick={(e) => e.stopPropagation()}>
            <div className="portal-lightbox-header">
              <span className="portal-lightbox-title">{previewMedia.caption || 'Chi tiết phương tiện'}</span>
              <div className="portal-lightbox-actions">
                <a
                  href={previewMedia.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="portal-lightbox-openbtn"
                  title="Mở trong tab mới"
                >
                  Mở tab mới
                </a>
                <button
                  type="button"
                  className="portal-lightbox-closebtn"
                  onClick={() => setPreviewMedia(null)}
                >
                  ✕
                </button>
              </div>
            </div>
            <div className="portal-lightbox-body">
              {previewMedia.isVideo ? (
                <video src={previewMedia.url} controls autoPlay className="portal-lightbox-media" />
              ) : (
                <img src={previewMedia.url} alt={previewMedia.caption || 'Chi tiết'} className="portal-lightbox-media" />
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

