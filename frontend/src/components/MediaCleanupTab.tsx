import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  HardDrive,
  Play,
  RotateCcw,
  RefreshCw,
  CheckCircle2,
  AlertTriangle,
  Clock,
  Trash2,
  ShieldCheck,
  ShieldAlert,
  FileText,
  Database,
  X,
  ChevronLeft,
  ChevronRight,
  Loader2,
  Calendar,
  Save,
  Search,
  Eye,
  Lock,
  Unlock,
  ImageIcon,
  Layers,
} from '@/components/icons';
import { getAuthHeaders, getJsonAuthHeaders } from '../utils/auth';
import './MediaCleanupTab.css';

interface CleanupDashboardStats {
  engineEnabled: boolean;
  cronExpression: string;
  batchSize: number;
  activeMediaCount: number;
  eligibleExpiredCandidates: number;
  cleanupInProgressCount: number;
  softDeletedMediaCount: number;
  permanentlyFailedMediaCount: number;
  totalFreedBytes: number;
  expiredWarrantyOrdersWithMedia?: number;
  reclaimableWarrantyBytes?: number;
}

type CleanupScheduleMode = 'SPECIFIC_DATETIME' | 'MONTHLY' | 'WEEKLY' | 'DAILY';

interface MediaCleanupScheduleConfig {
  id: number;
  enabled: boolean;
  scheduleMode: CleanupScheduleMode;
  scheduledRunAt?: string | null;
  dayOfMonth?: number | null;
  dayOfWeek?: number | null;
  timeOfDay: string;
  unreferencedUploadTtlHours: number;
  deletedMessageMediaTtlDays: number;
  closedRepairMediaTtlDays: number;
  cleanExpiredWarrantyOrders?: boolean;
  defaultWarrantyMonths?: number;
  warrantyGraceDays?: number;
  cleanCancelledOrders?: boolean;
  cancelledOrderTtlDays?: number;
  lastTriggeredAt?: string | null;
  updatedBy?: string | null;
  updatedAt?: string | null;
}

interface MediaCleanupJob {
  id: string;
  jobCode: string;
  triggerType: 'SCHEDULED' | 'MANUAL_ADMIN' | 'MANUAL_ADMIN_SELECTION' | 'STARTUP_RECOVERY';
  status: 'RUNNING' | 'COMPLETED' | 'PARTIAL_FAILURE' | 'FAILED' | 'INTERRUPTED_RECOVERED';
  instanceId: string;
  batchSize: number;
  totalBatches: number;
  totalProcessed: number;
  deletedCount: number;
  failedCount: number;
  skippedCount: number;
  freedBytes: number;
  errorSummary?: string | null;
  startedAt: string;
  finishedAt?: string | null;
  lastHeartbeatAt: string;
}

interface MediaCleanupLog {
  id: string;
  jobId: string;
  mediaId: string;
  bucketName: string;
  objectKey: string;
  fileSize: number;
  action:
    | 'S3_DELETE_AND_SOFT_DELETE'
    | 'RETRY_SCHEDULED'
    | 'MARK_PERMANENT_FAILED'
    | 'SKIP_REFERENCED'
    | 'RECOVERY_RESET';
  outcome: 'SUCCESS' | 'FAILED' | 'SKIPPED';
  attemptNumber: number;
  durationMs: number;
  errorCode?: string | null;
  errorMessage?: string | null;
  createdAt: string;
}

interface MediaAssetItem {
  id: string;
  bucketName: string;
  objectKey: string;
  storageUrl?: string | null;
  originalFilename?: string | null;
  contentType?: string | null;
  fileSize: number;
  moduleSource: string;
  status: 'ACTIVE' | 'CLEANUP_IN_PROGRESS' | 'SOFT_DELETED' | 'FAILED_PERMANENT';
  expiresAt?: string | null;
  cleanupExempt?: boolean;
  scheduledDeleteBy?: string | null;
  deletedAt?: string | null;
  retryCount: number;
  maxRetries: number;
  nextRetryAt?: string | null;
  lastErrorCode?: string | null;
  lastErrorMessage?: string | null;
  createdAt: string;
  updatedAt: string;
}

interface OrderMediaPreview {
  repairImageId: string;
  mediaAssetId?: string | null;
  imageUrl: string;
  mediaType: string;
  caption?: string | null;
  fileSize: number;
  status: string;
  cleanupExempt: boolean;
  uploadedAt?: string | null;
}

interface ExpiredWarrantyOrderItem {
  orderId: string;
  orderCode: string;
  customerName: string;
  customerPhone?: string | null;
  deviceName: string;
  status: string;
  receivedAt?: string | null;
  completedAt?: string | null;
  deliveredAt?: string | null;
  warrantyEndDate?: string | null;
  warrantySource: string;
  warrantyExpired: boolean;
  eligibleForAutoCleanup: boolean;
  daysPastExpiry: number;
  eligibleAfterDate?: string | null;
  activeMediaCount: number;
  softDeletedMediaCount: number;
  totalMediaBytes: number;
  mediaCleanupExempt: boolean;
  mediaScheduledDeleteAt?: string | null;
  mediaCleanedAt?: string | null;
  mediaItems: OrderMediaPreview[];
}

interface MediaCleanupTabProps {
  showToast: (message: string) => void;
  refreshTrigger?: number;
}

function formatBytes(bytes: number): string {
  if (!bytes || bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  const idx = Math.min(units.length - 1, Math.floor(Math.log(bytes) / Math.log(1024)));
  const value = bytes / Math.pow(1024, idx);
  return `${value.toFixed(idx === 0 ? 0 : 2)} ${units[idx]}`;
}

function formatDateTime(iso?: string | null): string {
  if (!iso) return '—';
  try {
    return new Date(iso).toLocaleString('vi-VN');
  } catch {
    return iso;
  }
}

function formatDateOnly(iso?: string | null): string {
  if (!iso) return '—';
  try {
    return new Date(iso).toLocaleDateString('vi-VN');
  } catch {
    return iso;
  }
}

function toDatetimeLocalValue(iso?: string | null): string {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const yyyy = d.getFullYear();
  const mm = String(d.getMonth() + 1).padStart(2, '0');
  const dd = String(d.getDate()).padStart(2, '0');
  const hh = String(d.getHours()).padStart(2, '0');
  const min = String(d.getMinutes()).padStart(2, '0');
  return `${yyyy}-${mm}-${dd}T${hh}:${min}`;
}

function formatWarrantySource(source: string): string {
  if (source === 'DEVICE_EXPIRY') return 'Theo hạn thiết bị';
  if (source === 'CANCELLED_RETURNED') return 'Đơn hủy / trả';
  if (source.startsWith('CONFIRMATION_PACKAGE_')) {
    return `Gói xác nhận (${source.replace('CONFIRMATION_PACKAGE_', '')})`;
  }
  if (source.startsWith('DEFAULT_POLICY_')) {
    return `Chính sách mặc định (${source.replace('DEFAULT_POLICY_', '')})`;
  }
  return source;
}

export const MediaCleanupTab: React.FC<MediaCleanupTabProps> = ({ showToast, refreshTrigger }) => {
  const [stats, setStats] = useState<CleanupDashboardStats | null>(null);
  const [activeSubTab, setActiveSubTab] = useState<'orders' | 'assets' | 'jobs'>('orders');

  // Schedule & Warranty policy state
  const [scheduleEnabled, setScheduleEnabled] = useState<boolean>(false);
  const [scheduleMode, setScheduleMode] = useState<CleanupScheduleMode>('SPECIFIC_DATETIME');
  const [scheduledRunAtInput, setScheduledRunAtInput] = useState<string>('');
  const [dayOfMonth, setDayOfMonth] = useState<number>(1);
  const [dayOfWeek, setDayOfWeek] = useState<number>(1);
  const [timeOfDay, setTimeOfDay] = useState<string>('02:00');
  const [unreferencedTtlHours, setUnreferencedTtlHours] = useState<number>(24);
  const [deletedMsgTtlDays, setDeletedMsgTtlDays] = useState<number>(7);
  const [closedRepairTtlDays, setClosedRepairTtlDays] = useState<number>(180);
  const [cleanExpiredWarrantyOrders, setCleanExpiredWarrantyOrders] = useState<boolean>(false);
  const [defaultWarrantyMonths, setDefaultWarrantyMonths] = useState<number>(6);
  const [warrantyGraceDays, setWarrantyGraceDays] = useState<number>(30);
  const [cleanCancelledOrders, setCleanCancelledOrders] = useState<boolean>(false);
  const [cancelledOrderTtlDays, setCancelledOrderTtlDays] = useState<number>(30);
  const [lastTriggeredAt, setLastTriggeredAt] = useState<string | null>(null);
  const [savingSchedule, setSavingSchedule] = useState<boolean>(false);

  // Expired warranty orders state
  const [warrantyOrders, setWarrantyOrders] = useState<ExpiredWarrantyOrderItem[]>([]);
  const [orderFilterType, setOrderFilterType] = useState<string>('EXPIRED');
  const [orderSearch, setOrderSearch] = useState<string>('');
  const [onlyWithMedia, setOnlyWithMedia] = useState<boolean>(true);
  const [orderSortBy, setOrderSortBy] = useState<string>('warrantyEndDate');
  const [ordersPage, setOrdersPage] = useState<number>(0);
  const [ordersTotalPages, setOrdersTotalPages] = useState<number>(1);
  const [ordersTotalElements, setOrdersTotalElements] = useState<number>(0);
  const [selectedOrderIds, setSelectedOrderIds] = useState<string[]>([]);
  const [previewOrder, setPreviewOrder] = useState<ExpiredWarrantyOrderItem | null>(null);

  // Order bulk action modals
  const [showOrderDeleteModal, setShowOrderDeleteModal] = useState<boolean>(false);
  const [orderDeleteAllowNonExpired, setOrderDeleteAllowNonExpired] = useState<boolean>(false);
  const [orderDeleteReason, setOrderDeleteReason] = useState<string>('');
  const [deletingOrders, setDeletingOrders] = useState<boolean>(false);
  const [showOrderScheduleModal, setShowOrderScheduleModal] = useState<boolean>(false);
  const [orderScheduleInput, setOrderScheduleInput] = useState<string>('');
  const [schedulingOrders, setSchedulingOrders] = useState<boolean>(false);

  // Jobs state
  const [jobs, setJobs] = useState<MediaCleanupJob[]>([]);
  const [jobsPage, setJobsPage] = useState(0);
  const [jobsTotalPages, setJobsTotalPages] = useState(1);

  // Assets state
  const [assets, setAssets] = useState<MediaAssetItem[]>([]);
  const [assetStatusFilter, setAssetStatusFilter] = useState<
    'ALL' | 'FAILED_PERMANENT' | 'ACTIVE' | 'CLEANUP_IN_PROGRESS' | 'SOFT_DELETED'
  >('ACTIVE');
  const [assetBucketFilter, setAssetBucketFilter] = useState<string>('');
  const [assetSearch, setAssetSearch] = useState<string>('');
  const [assetSortBy, setAssetSortBy] = useState<string>('fileSize');
  const [assetExemptOnly, setAssetExemptOnly] = useState<boolean>(false);
  const [assetScheduledOnly, setAssetScheduledOnly] = useState<boolean>(false);
  const [assetsPage, setAssetsPage] = useState(0);
  const [assetsTotalPages, setAssetsTotalPages] = useState(1);
  const [selectedAssetIds, setSelectedAssetIds] = useState<string[]>([]);

  // Asset bulk modals
  const [showAssetDeleteModal, setShowAssetDeleteModal] = useState<boolean>(false);
  const [assetForceRelease, setAssetForceRelease] = useState<boolean>(false);
  const [deletingAssets, setDeletingAssets] = useState<boolean>(false);
  const [showAssetScheduleModal, setShowAssetScheduleModal] = useState<boolean>(false);
  const [assetScheduleInput, setAssetScheduleInput] = useState<string>('');
  const [assetScheduleReleaseRef, setAssetScheduleReleaseRef] = useState<boolean>(true);
  const [schedulingAssets, setSchedulingAssets] = useState<boolean>(false);

  // Audit Log modal state
  const [selectedJob, setSelectedJob] = useState<MediaCleanupJob | null>(null);
  const [jobLogs, setJobLogs] = useState<MediaCleanupLog[]>([]);
  const [loadingLogs, setLoadingLogs] = useState(false);

  // Loading states
  const [loading, setLoading] = useState(true);
  const [syncingLegacy, setSyncingLegacy] = useState(false);
  const [triggeringCleanup, setTriggeringCleanup] = useState(false);
  const [recovering, setRecovering] = useState(false);
  const [retryingMediaId, setRetryingMediaId] = useState<string | null>(null);

  const fetchStats = useCallback(async () => {
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/stats', {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const body = await res.json();
        if (body?.data) setStats(body.data);
      }
    } catch (err) {
      console.error('Lỗi tải thống kê Media Cleanup:', err);
    }
  }, []);

  const fetchSchedule = useCallback(async () => {
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/schedule', {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const body = await res.json();
        const cfg: MediaCleanupScheduleConfig | undefined = body?.data;
        if (cfg) {
          setScheduleEnabled(Boolean(cfg.enabled));
          setScheduleMode(cfg.scheduleMode || 'SPECIFIC_DATETIME');
          setScheduledRunAtInput(toDatetimeLocalValue(cfg.scheduledRunAt));
          setDayOfMonth(cfg.dayOfMonth || 1);
          setDayOfWeek(cfg.dayOfWeek || 1);
          setTimeOfDay(cfg.timeOfDay || '02:00');
          setUnreferencedTtlHours(cfg.unreferencedUploadTtlHours ?? 24);
          setDeletedMsgTtlDays(cfg.deletedMessageMediaTtlDays ?? 7);
          setClosedRepairTtlDays(cfg.closedRepairMediaTtlDays ?? 180);
          setCleanExpiredWarrantyOrders(Boolean(cfg.cleanExpiredWarrantyOrders));
          setDefaultWarrantyMonths(cfg.defaultWarrantyMonths ?? 6);
          setWarrantyGraceDays(cfg.warrantyGraceDays ?? 30);
          setCleanCancelledOrders(Boolean(cfg.cleanCancelledOrders));
          setCancelledOrderTtlDays(cfg.cancelledOrderTtlDays ?? 30);
          setLastTriggeredAt(cfg.lastTriggeredAt || null);
        }
      }
    } catch (err) {
      console.error('Lỗi tải cấu hình lịch hẹn Media Cleanup:', err);
    }
  }, []);

  const fetchWarrantyOrders = useCallback(
    async (page = ordersPage) => {
      try {
        const params = new URLSearchParams({
          filterType: orderFilterType,
          onlyWithMedia: String(onlyWithMedia),
          sortBy: orderSortBy,
          page: String(page),
          size: '15',
        });
        if (orderSearch.trim()) params.set('search', orderSearch.trim());
        const res = await fetch(`/api/v1/admin/media-cleanup/expired-warranty-orders?${params.toString()}`, {
          headers: getAuthHeaders(),
        });
        if (res.ok) {
          const body = await res.json();
          const data = body?.data;
          if (data) {
            setWarrantyOrders(data.content || []);
            setOrdersTotalPages(Math.max(1, data.totalPages || 1));
            setOrdersTotalElements(data.totalElements || 0);
          }
        }
      } catch (err) {
        console.error('Lỗi tải danh sách đơn hết hạn bảo hành:', err);
      }
    },
    [orderFilterType, onlyWithMedia, orderSortBy, orderSearch, ordersPage]
  );

  const fetchJobs = useCallback(async (page = 0) => {
    try {
      const res = await fetch(`/api/v1/admin/media-cleanup/jobs?page=${page}&size=15`, {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const body = await res.json();
        const pageData = body?.data;
        if (pageData) {
          setJobs(pageData.content || []);
          setJobsTotalPages(Math.max(1, pageData.totalPages || 1));
        }
      }
    } catch (err) {
      console.error('Lỗi tải danh sách Cleanup Jobs:', err);
    }
  }, []);

  const fetchAssets = useCallback(
    async (page = assetsPage) => {
      try {
        const params = new URLSearchParams({
          page: String(page),
          size: '15',
          sortBy: assetSortBy,
          exemptOnly: String(assetExemptOnly),
          scheduledOnly: String(assetScheduledOnly),
        });
        if (assetStatusFilter !== 'ALL') params.set('status', assetStatusFilter);
        if (assetBucketFilter) params.set('bucketName', assetBucketFilter);
        if (assetSearch.trim()) params.set('search', assetSearch.trim());

        const res = await fetch(`/api/v1/admin/media-cleanup/assets?${params.toString()}`, {
          headers: getAuthHeaders(),
        });
        if (res.ok) {
          const body = await res.json();
          const pageData = body?.data;
          if (pageData) {
            setAssets(pageData.content || []);
            setAssetsTotalPages(Math.max(1, pageData.totalPages || 1));
          }
        }
      } catch (err) {
        console.error('Lỗi tải danh sách Media Assets:', err);
      }
    },
    [assetStatusFilter, assetBucketFilter, assetSearch, assetSortBy, assetExemptOnly, assetScheduledOnly, assetsPage]
  );

  const loadAll = useCallback(async () => {
    setLoading(true);
    await Promise.all([
      fetchStats(),
      fetchSchedule(),
      fetchWarrantyOrders(ordersPage),
      fetchJobs(jobsPage),
      fetchAssets(assetsPage),
    ]);
    setLoading(false);
  }, [fetchStats, fetchSchedule, fetchWarrantyOrders, fetchJobs, fetchAssets, ordersPage, jobsPage, assetsPage]);

  useEffect(() => {
    void loadAll();
  }, [loadAll, refreshTrigger]);

  // Selection summaries
  const selectedOrdersSummary = useMemo(() => {
    const selected = warrantyOrders.filter((o) => selectedOrderIds.includes(o.orderId));
    const files = selected.reduce((acc, o) => acc + o.activeMediaCount, 0);
    const bytes = selected.reduce((acc, o) => acc + o.totalMediaBytes, 0);
    const hasNonExpired = selected.some((o) => !o.warrantyExpired);
    return { count: selected.length, files, bytes, hasNonExpired };
  }, [warrantyOrders, selectedOrderIds]);

  const selectedAssetsSummary = useMemo(() => {
    const selected = assets.filter((a) => selectedAssetIds.includes(a.id));
    const bytes = selected.reduce((acc, a) => acc + (a.fileSize || 0), 0);
    return { count: selected.length, bytes };
  }, [assets, selectedAssetIds]);

  const handleSyncLegacy = async () => {
    setSyncingLegacy(true);
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/sync-legacy', {
        method: 'POST',
        headers: getAuthHeaders(),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const s = body.data;
        showToast(
          `Đồng bộ xong: Quét ${s.scannedRepairImages} ảnh đơn, thêm ${s.createdAssets} media mới, ${s.unreferencedObjectsDiscovered} file MinIO chưa gắn tham chiếu (${formatBytes(s.totalTrackedBytes)}).`
        );
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể đồng bộ dữ liệu media cũ.');
      }
    } catch {
      showToast('Lỗi kết nối khi đồng bộ media cũ.');
    } finally {
      setSyncingLegacy(false);
    }
  };

  const handleSaveSchedule = async () => {
    if (scheduleEnabled && scheduleMode === 'SPECIFIC_DATETIME' && !scheduledRunAtInput) {
      showToast('Vui lòng chọn Ngày & Giờ xác định để hẹn chạy Cleanup.');
      return;
    }

    setSavingSchedule(true);
    try {
      const isoTarget =
        scheduledRunAtInput && !Number.isNaN(new Date(scheduledRunAtInput).getTime())
          ? new Date(scheduledRunAtInput).toISOString()
          : null;

      const res = await fetch('/api/v1/admin/media-cleanup/schedule', {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          enabled: scheduleEnabled,
          scheduleMode,
          scheduledRunAt: isoTarget,
          dayOfMonth,
          dayOfWeek,
          timeOfDay,
          unreferencedUploadTtlHours: unreferencedTtlHours,
          deletedMessageMediaTtlDays: deletedMsgTtlDays,
          closedRepairMediaTtlDays: closedRepairTtlDays,
          cleanExpiredWarrantyOrders,
          defaultWarrantyMonths,
          warrantyGraceDays,
          cleanCancelledOrders,
          cancelledOrderTtlDays,
        }),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const cfg: MediaCleanupScheduleConfig = body.data;
        setScheduledRunAtInput(toDatetimeLocalValue(cfg.scheduledRunAt));
        showToast('Đã lưu cấu hình lịch hẹn & chính sách dọn đơn hết bảo hành thành công.');
        await fetchWarrantyOrders(0);
        await fetchStats();
      } else {
        showToast(body?.message || 'Không thể lưu cấu hình lịch hẹn.');
      }
    } catch {
      showToast('Lỗi kết nối khi lưu cấu hình lịch hẹn.');
    } finally {
      setSavingSchedule(false);
    }
  };

  const handleTriggerCleanup = async () => {
    setTriggeringCleanup(true);
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/trigger', {
        method: 'POST',
        headers: getAuthHeaders(),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const job: MediaCleanupJob = body.data;
        showToast(
          `Đã chạy Cleanup (${job.jobCode}): Xóa ${job.deletedCount} tệp (${formatBytes(job.freedBytes)}), Lỗi ${job.failedCount}`
        );
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể chạy Media Cleanup thủ công.');
      }
    } catch {
      showToast('Lỗi kết nối khi kích hoạt Media Cleanup.');
    } finally {
      setTriggeringCleanup(false);
    }
  };

  const handleRecoverStuck = async () => {
    setRecovering(true);
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/recover', {
        method: 'POST',
        headers: getAuthHeaders(),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const { recoveredJobs, recoveredMediaAssets } = body.data;
        showToast(
          `Phục hồi hoàn tất: ${recoveredJobs} job gián đoạn, ${recoveredMediaAssets} bản ghi CLEANUP_IN_PROGRESS.`
        );
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể chạy phục hồi trạng thái treo.');
      }
    } catch {
      showToast('Lỗi kết nối khi chạy phục hồi trạng thái treo.');
    } finally {
      setRecovering(false);
    }
  };

  const handleDeleteSelectedOrders = async () => {
    if (selectedOrderIds.length === 0) return;
    setDeletingOrders(true);
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/expired-warranty-orders/delete-now', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          orderIds: selectedOrderIds,
          allowNonExpired: orderDeleteAllowNonExpired,
          reason: orderDeleteReason.trim() || undefined,
        }),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const d = body.data;
        const skippedNote =
          d.skippedOrderReasons && d.skippedOrderReasons.length > 0
            ? ` | Bỏ qua ${d.skippedOrderReasons.length} đơn (${d.skippedOrderReasons[0]})`
            : '';
        showToast(
          `Đã xóa ${d.deletedFiles} tệp (${formatBytes(d.freedBytes)}) từ ${d.processedOrders}/${d.requestedOrders} đơn.${skippedNote}`
        );
        setShowOrderDeleteModal(false);
        setOrderDeleteReason('');
        setOrderDeleteAllowNonExpired(false);
        setSelectedOrderIds([]);
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể xóa media của các đơn hàng đã chọn.');
      }
    } catch {
      showToast('Lỗi kết nối khi xóa media đơn hàng.');
    } finally {
      setDeletingOrders(false);
    }
  };

  const handleScheduleSelectedOrders = async (clear = false) => {
    if (selectedOrderIds.length === 0) return;
    if (!clear && !orderScheduleInput) {
      showToast('Vui lòng chọn ngày & giờ hẹn xóa cho các đơn hàng.');
      return;
    }
    setSchedulingOrders(true);
    try {
      const isoTarget = clear ? null : new Date(orderScheduleInput).toISOString();
      const res = await fetch('/api/v1/admin/media-cleanup/expired-warranty-orders/schedule', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          orderIds: selectedOrderIds,
          scheduledDeleteAt: isoTarget,
        }),
      });
      const body = await res.json();
      if (res.ok) {
        showToast(body?.message || 'Đã cập nhật lịch xóa cho các đơn hàng đã chọn.');
        setShowOrderScheduleModal(false);
        setSelectedOrderIds([]);
        await fetchWarrantyOrders(ordersPage);
      } else {
        showToast(body?.message || 'Không thể cập nhật lịch xóa.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    } finally {
      setSchedulingOrders(false);
    }
  };

  const handleExemptSelectedOrders = async (exempt: boolean, ids = selectedOrderIds) => {
    if (ids.length === 0) return;
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/expired-warranty-orders/exempt', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ orderIds: ids, exempt }),
      });
      const body = await res.json();
      if (res.ok) {
        showToast(body?.message || (exempt ? 'Đã ghim miễn xóa.' : 'Đã bỏ ghim miễn xóa.'));
        setSelectedOrderIds([]);
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể cập nhật trạng thái miễn xóa.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    }
  };

  const handleDeleteSelectedAssets = async () => {
    if (selectedAssetIds.length === 0) return;
    setDeletingAssets(true);
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/assets/delete-now', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          mediaIds: selectedAssetIds,
          forceReleaseReferences: assetForceRelease,
        }),
      });
      const body = await res.json();
      if (res.ok && body?.data) {
        const d = body.data;
        const skippedNote =
          d.skippedReasons && d.skippedReasons.length > 0 ? ` | Bỏ qua: ${d.skippedReasons[0]}` : '';
        showToast(
          `Đã xóa ${d.deletedCount}/${d.requestedCount} tệp (${formatBytes(d.freedBytes)}).${skippedNote}`
        );
        setShowAssetDeleteModal(false);
        setAssetForceRelease(false);
        setSelectedAssetIds([]);
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể xóa các tệp media đã chọn.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    } finally {
      setDeletingAssets(false);
    }
  };

  const handleScheduleSelectedAssets = async (clear = false) => {
    if (selectedAssetIds.length === 0) return;
    if (!clear && !assetScheduleInput) {
      showToast('Vui lòng chọn ngày & giờ hẹn xóa cho các tệp media.');
      return;
    }
    setSchedulingAssets(true);
    try {
      const isoTarget = clear ? null : new Date(assetScheduleInput).toISOString();
      const res = await fetch('/api/v1/admin/media-cleanup/assets/schedule-delete', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({
          mediaIds: selectedAssetIds,
          scheduledDeleteAt: isoTarget,
          releaseReferences: assetScheduleReleaseRef,
        }),
      });
      const body = await res.json();
      if (res.ok) {
        showToast(body?.message || 'Đã cập nhật lịch xóa cho các tệp đã chọn.');
        setShowAssetScheduleModal(false);
        setSelectedAssetIds([]);
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể cập nhật lịch xóa tệp.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    } finally {
      setSchedulingAssets(false);
    }
  };

  const handleExemptSelectedAssets = async (exempt: boolean, ids = selectedAssetIds) => {
    if (ids.length === 0) return;
    try {
      const res = await fetch('/api/v1/admin/media-cleanup/assets/exempt', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ mediaIds: ids, exempt }),
      });
      const body = await res.json();
      if (res.ok) {
        showToast(body?.message || (exempt ? 'Đã ghim miễn xóa tệp.' : 'Đã bỏ ghim miễn xóa tệp.'));
        setSelectedAssetIds([]);
        await fetchAssets(assetsPage);
      } else {
        showToast(body?.message || 'Không thể cập nhật trạng thái ghim.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    }
  };

  const handleRetryAsset = async (mediaId: string) => {
    setRetryingMediaId(mediaId);
    try {
      const res = await fetch(`/api/v1/admin/media-cleanup/assets/${mediaId}/retry`, {
        method: 'POST',
        headers: getAuthHeaders(),
      });
      const body = await res.json();
      if (res.ok) {
        showToast('Đã đặt lại trạng thái retry cho bản ghi Media.');
        await loadAll();
      } else {
        showToast(body?.message || 'Không thể đặt lại trạng thái retry.');
      }
    } catch {
      showToast('Lỗi kết nối máy chủ.');
    } finally {
      setRetryingMediaId(null);
    }
  };

  const handleOpenJobLogs = async (job: MediaCleanupJob) => {
    setSelectedJob(job);
    setLoadingLogs(true);
    setJobLogs([]);
    try {
      const res = await fetch(`/api/v1/admin/media-cleanup/jobs/${job.id}/logs?page=0&size=100`, {
        headers: getAuthHeaders(),
      });
      if (res.ok) {
        const body = await res.json();
        setJobLogs(body?.data?.content || []);
      } else {
        showToast('Không thể tải nhật ký Audit Log của phiên chạy này.');
      }
    } catch {
      showToast('Lỗi kết nối khi tải Audit Log.');
    } finally {
      setLoadingLogs(false);
    }
  };

  const toggleOrderSelection = (orderId: string) => {
    setSelectedOrderIds((prev) =>
      prev.includes(orderId) ? prev.filter((id) => id !== orderId) : [...prev, orderId]
    );
  };

  const toggleAllOrdersOnPage = () => {
    const pageIds = warrantyOrders.map((o) => o.orderId);
    const allSelected = pageIds.length > 0 && pageIds.every((id) => selectedOrderIds.includes(id));
    if (allSelected) {
      setSelectedOrderIds((prev) => prev.filter((id) => !pageIds.includes(id)));
    } else {
      setSelectedOrderIds((prev) => Array.from(new Set([...prev, ...pageIds])));
    }
  };

  const toggleAssetSelection = (mediaId: string) => {
    setSelectedAssetIds((prev) =>
      prev.includes(mediaId) ? prev.filter((id) => id !== mediaId) : [...prev, mediaId]
    );
  };

  const toggleAllAssetsOnPage = () => {
    const selectableIds = assets.filter((a) => a.status !== 'SOFT_DELETED').map((a) => a.id);
    const allSelected = selectableIds.length > 0 && selectableIds.every((id) => selectedAssetIds.includes(id));
    if (allSelected) {
      setSelectedAssetIds((prev) => prev.filter((id) => !selectableIds.includes(id)));
    } else {
      setSelectedAssetIds((prev) => Array.from(new Set([...prev, ...selectableIds])));
    }
  };

  const renderJobStatusBadge = (status: MediaCleanupJob['status']) => {
    switch (status) {
      case 'COMPLETED':
        return <span className="mc-status-badge completed">COMPLETED</span>;
      case 'RUNNING':
        return <span className="mc-status-badge running">RUNNING</span>;
      case 'PARTIAL_FAILURE':
        return <span className="mc-status-badge partial">PARTIAL_FAILURE</span>;
      case 'INTERRUPTED_RECOVERED':
        return <span className="mc-status-badge recovered">RECOVERED</span>;
      default:
        return <span className="mc-status-badge failed">{status}</span>;
    }
  };

  const renderAssetStatusBadge = (status: MediaAssetItem['status']) => {
    switch (status) {
      case 'ACTIVE':
        return <span className="mc-status-badge active">ACTIVE</span>;
      case 'CLEANUP_IN_PROGRESS':
        return <span className="mc-status-badge in-progress">IN_PROGRESS</span>;
      case 'SOFT_DELETED':
        return <span className="mc-status-badge soft-deleted">SOFT_DELETED</span>;
      default:
        return <span className="mc-status-badge permanent">FAILED_PERMANENT</span>;
    }
  };

  return (
    <div className="mc-container">
      {/* Hero Banner */}
      <div className="mc-hero-banner">
        <div className="mc-hero-left">
          <div className="mc-hero-badge-row">
            <span className={`mc-badge-pill ${scheduleEnabled ? 'enabled' : 'info'}`}>
              <CheckCircle2 size={13} />
              {scheduleEnabled ? 'ĐÃ HẸN GIỜ TỰ ĐỘNG' : 'CHỈ CHẠY KHI ĐẾN MỐC CHỈ ĐỊNH'}
            </span>
            <span className="mc-badge-pill info">
              <Clock size={13} />
              {scheduleEnabled && scheduledRunAtInput
                ? `Mốc chạy tiếp theo: ${formatDateTime(new Date(scheduledRunAtInput).toISOString())}`
                : 'Không chạy liên tục hàng ngày'}
            </span>
            <span className="mc-badge-pill info">
              <Database size={13} />
              ShedLock + SKIP LOCKED (Batch {stats?.batchSize || 100})
            </span>
          </div>
          <h2 className="mc-hero-title">
            <HardDrive size={22} />
            Media Cleanup — Dọn đơn hết bảo hành &amp; Xóa chọn lọc
          </h2>
          <p className="mc-hero-desc">
            Quản lý thu hồi ảnh/video trên MinIO cho <strong>đơn hàng hết hạn bảo hành</strong> hoặc{' '}
            <strong>tệp được tích chọn</strong> (xóa ngay hoặc hẹn lịch). Luôn giữ nguyên dữ liệu đơn hàng, báo giá
            và lịch sử linh kiện.
          </p>
        </div>

        <div className="mc-hero-actions">
          <button
            type="button"
            className="mc-btn mc-btn-emerald"
            onClick={() => void handleSyncLegacy()}
            disabled={syncingLegacy}
            title="Quét ảnh cũ trong MinIO & repair_images đưa vào hệ thống quản lý (không xóa dữ liệu)"
          >
            {syncingLegacy ? <Loader2 size={15} className="spin" /> : <Layers size={15} />}
            Đồng bộ media cũ
          </button>
          <button
            type="button"
            className="mc-btn mc-btn-primary"
            onClick={() => void handleTriggerCleanup()}
            disabled={triggeringCleanup}
          >
            {triggeringCleanup ? <Loader2 size={15} className="spin" /> : <Play size={15} />}
            Chạy Cleanup ngay
          </button>
          <button
            type="button"
            className="mc-btn mc-btn-amber"
            onClick={() => void handleRecoverStuck()}
            disabled={recovering}
            title="Phục hồi các Job RUNNING hoặc bản ghi CLEANUP_IN_PROGRESS bị kẹt sau restart"
          >
            {recovering ? <Loader2 size={15} className="spin" /> : <RotateCcw size={15} />}
            Phục hồi Job treo
          </button>
          <button
            type="button"
            className="mc-btn mc-btn-ghost"
            onClick={() => void loadAll()}
            disabled={loading}
          >
            <RefreshCw size={15} className={loading ? 'spin' : ''} />
            Làm mới
          </button>
        </div>
      </div>

      {/* Schedule & Warranty Policy Config Card */}
      <div className="mc-schedule-card">
        <div className="mc-schedule-header">
          <h3 className="mc-schedule-title">
            <Calendar size={18} color="var(--brand-blue)" />
            Lịch hẹn chạy tự động &amp; Chính sách đơn hết hạn bảo hành
          </h3>
          <div style={{ display: 'flex', alignItems: 'center', gap: 16, flexWrap: 'wrap' }}>
            {lastTriggeredAt && (
              <span style={{ fontSize: 12, color: '#64748b' }}>
                Lần chạy theo lịch gần nhất: <strong>{formatDateTime(lastTriggeredAt)}</strong>
              </span>
            )}
            <label className="mc-toggle-label">
              <input
                type="checkbox"
                checked={scheduleEnabled}
                onChange={(e) => setScheduleEnabled(e.target.checked)}
              />
              Kích hoạt hẹn giờ chạy tự động
            </label>
          </div>
        </div>

        <div className="mc-schedule-grid">
          <div className="mc-field">
            <label>Chế độ hẹn giờ chạy</label>
            <select
              className="mc-select"
              value={scheduleMode}
              onChange={(e) => setScheduleMode(e.target.value as CleanupScheduleMode)}
            >
              <option value="SPECIFIC_DATETIME">
                Chỉ chạy 1 lần vào Ngày &amp; Giờ xác định (Không lặp lại)
              </option>
              <option value="MONTHLY">Định kỳ mỗi tháng 1 lần (Ngày &amp; Giờ cố định)</option>
              <option value="WEEKLY">Định kỳ mỗi tuần 1 lần (Thứ &amp; Giờ cố định)</option>
              <option value="DAILY">Định kỳ mỗi ngày (Giờ cố định)</option>
            </select>
          </div>

          {scheduleMode === 'SPECIFIC_DATETIME' ? (
            <div className="mc-field">
              <label>Thời điểm xác định chạy Cleanup</label>
              <input
                type="datetime-local"
                className="mc-input"
                value={scheduledRunAtInput}
                onChange={(e) => setScheduledRunAtInput(e.target.value)}
              />
            </div>
          ) : (
            <>
              {scheduleMode === 'MONTHLY' && (
                <div className="mc-field">
                  <label>Ngày trong tháng (1 - 28)</label>
                  <input
                    type="number"
                    min={1}
                    max={28}
                    className="mc-input"
                    value={dayOfMonth}
                    onChange={(e) => setDayOfMonth(Number(e.target.value) || 1)}
                  />
                </div>
              )}
              {scheduleMode === 'WEEKLY' && (
                <div className="mc-field">
                  <label>Thứ trong tuần</label>
                  <select
                    className="mc-select"
                    value={dayOfWeek}
                    onChange={(e) => setDayOfWeek(Number(e.target.value))}
                  >
                    <option value={1}>Thứ Hai</option>
                    <option value={2}>Thứ Ba</option>
                    <option value={3}>Thứ Tư</option>
                    <option value={4}>Thứ Năm</option>
                    <option value={5}>Thứ Sáu</option>
                    <option value={6}>Thứ Bảy</option>
                    <option value={7}>Chủ Nhật</option>
                  </select>
                </div>
              )}
              <div className="mc-field">
                <label>Giờ chạy (HH:mm)</label>
                <input
                  type="time"
                  className="mc-input"
                  value={timeOfDay}
                  onChange={(e) => setTimeOfDay(e.target.value)}
                />
              </div>
            </>
          )}

          <div className="mc-field">
            <label>Hạn upload nháp (Giờ)</label>
            <input
              type="number"
              min={1}
              className="mc-input"
              value={unreferencedTtlHours}
              onChange={(e) => setUnreferencedTtlHours(Math.max(1, Number(e.target.value) || 24))}
            />
          </div>

          <div className="mc-field">
            <label>Media tin nhắn đã xóa (Ngày)</label>
            <input
              type="number"
              min={0}
              className="mc-input"
              value={deletedMsgTtlDays}
              onChange={(e) => setDeletedMsgTtlDays(Math.max(0, Number(e.target.value) || 7))}
            />
          </div>
        </div>

        {/* Warranty expiration auto-cleanup rules */}
        <div className="mc-schedule-divider">
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 12 }}>
            <h4 className="mc-schedule-subtitle">
              <ShieldAlert size={16} color="#d97706" />
              Chính sách dọn media cho đơn hàng hết hạn bảo hành
            </h4>
            <div style={{ display: 'flex', gap: 18, flexWrap: 'wrap' }}>
              <label className="mc-toggle-label">
                <input
                  type="checkbox"
                  checked={cleanExpiredWarrantyOrders}
                  onChange={(e) => setCleanExpiredWarrantyOrders(e.target.checked)}
                />
                Tự động dọn đơn hết bảo hành khi đến lịch
              </label>
              <label className="mc-toggle-label">
                <input
                  type="checkbox"
                  checked={cleanCancelledOrders}
                  onChange={(e) => setCleanCancelledOrders(e.target.checked)}
                />
                Bao gồm đơn Đã hủy / Trả máy
              </label>
            </div>
          </div>

          <div className="mc-schedule-grid">
            <div className="mc-field">
              <label>Bảo hành mặc định nếu chưa nhập hạn (Tháng)</label>
              <input
                type="number"
                min={1}
                max={60}
                className="mc-input"
                value={defaultWarrantyMonths}
                onChange={(e) => setDefaultWarrantyMonths(Math.max(1, Number(e.target.value) || 6))}
              />
            </div>

            <div className="mc-field">
              <label>Số ngày ân hạn sau khi hết bảo hành (Ngày)</label>
              <input
                type="number"
                min={0}
                max={3650}
                className="mc-input"
                value={warrantyGraceDays}
                onChange={(e) => setWarrantyGraceDays(Math.max(0, Number(e.target.value) || 0))}
              />
            </div>

            <div className="mc-field">
              <label>Giữ media đơn Hủy / Trả máy (Ngày)</label>
              <input
                type="number"
                min={0}
                max={3650}
                className="mc-input"
                value={cancelledOrderTtlDays}
                onChange={(e) => setCancelledOrderTtlDays(Math.max(0, Number(e.target.value) || 0))}
              />
            </div>

            <div className="mc-field">
              <button
                type="button"
                className="mc-btn mc-btn-primary"
                onClick={() => void handleSaveSchedule()}
                disabled={savingSchedule}
                style={{ justifyContent: 'center', height: 37 }}
              >
                {savingSchedule ? <Loader2 size={15} className="spin" /> : <Save size={15} />}
                Lưu cấu hình lịch &amp; bảo hành
              </button>
            </div>
          </div>
        </div>
      </div>

      {/* KPI Cards */}
      <div className="mc-kpi-grid">
        <div className="mc-kpi-card">
          <div className="mc-kpi-header">
            <span>Đơn hết bảo hành còn media</span>
            <span className="mc-kpi-icon amber">
              <ShieldAlert size={17} />
            </span>
          </div>
          <div className="mc-kpi-value">
            {(stats?.expiredWarrantyOrdersWithMedia ?? 0).toLocaleString('vi-VN')}
          </div>
          <div className="mc-kpi-sub">
            Có thể giải phóng: <strong>{formatBytes(stats?.reclaimableWarrantyBytes || 0)}</strong>
          </div>
        </div>

        <div className="mc-kpi-card">
          <div className="mc-kpi-header">
            <span>Media đang hoạt động</span>
            <span className="mc-kpi-icon blue">
              <Database size={17} />
            </span>
          </div>
          <div className="mc-kpi-value">{stats ? stats.activeMediaCount.toLocaleString('vi-VN') : '0'}</div>
          <div className="mc-kpi-sub">Chờ xóa đến hạn: {stats?.eligibleExpiredCandidates ?? 0}</div>
        </div>

        <div className="mc-kpi-card">
          <div className="mc-kpi-header">
            <span>Đã dọn dẹp (Soft Deleted)</span>
            <span className="mc-kpi-icon emerald">
              <Trash2 size={17} />
            </span>
          </div>
          <div className="mc-kpi-value">
            {stats ? stats.softDeletedMediaCount.toLocaleString('vi-VN') : '0'}
          </div>
          <div className="mc-kpi-sub">Đã xóa MinIO &amp; giữ đối soát DB</div>
        </div>

        <div className="mc-kpi-card">
          <div className="mc-kpi-header">
            <span>Dung lượng S3 đã thu hồi</span>
            <span className="mc-kpi-icon purple">
              <ShieldCheck size={17} />
            </span>
          </div>
          <div className="mc-kpi-value">{formatBytes(stats?.totalFreedBytes || 0)}</div>
          <div className="mc-kpi-sub">
            Lỗi vĩnh viễn: {stats?.permanentlyFailedMediaCount ?? 0} • Đang khóa: {stats?.cleanupInProgressCount ?? 0}
          </div>
        </div>
      </div>

      {/* Main Panel */}
      <div className="mc-panel">
        <div className="mc-panel-header">
          <div className="mc-subtabs">
            <button
              type="button"
              className={`mc-subtab-btn ${activeSubTab === 'orders' ? 'active' : ''}`}
              onClick={() => setActiveSubTab('orders')}
            >
              <ShieldAlert size={15} />
              Đơn hết hạn bảo hành ({ordersTotalElements})
            </button>
            <button
              type="button"
              className={`mc-subtab-btn ${activeSubTab === 'assets' ? 'active' : ''}`}
              onClick={() => setActiveSubTab('assets')}
            >
              <HardDrive size={15} />
              Chọn tệp Media &amp; Retry
            </button>
            <button
              type="button"
              className={`mc-subtab-btn ${activeSubTab === 'jobs' ? 'active' : ''}`}
              onClick={() => setActiveSubTab('jobs')}
            >
              <FileText size={15} />
              Lịch sử Job &amp; Audit Log
            </button>
          </div>

          {activeSubTab === 'orders' && (
            <div className="mc-filter-bar">
              <div className="mc-search-box">
                <Search size={14} />
                <input
                  type="text"
                  className="mc-input"
                  placeholder="Tìm mã đơn, khách hàng, thiết bị..."
                  value={orderSearch}
                  onChange={(e) => {
                    setOrderSearch(e.target.value);
                    setOrdersPage(0);
                  }}
                />
              </div>
              <select
                className="mc-select"
                value={orderFilterType}
                onChange={(e) => {
                  setOrderFilterType(e.target.value);
                  setOrdersPage(0);
                  setSelectedOrderIds([]);
                }}
              >
                <option value="EXPIRED">Đã hết hạn bảo hành</option>
                <option value="EXPIRING_SOON">Sắp hết hạn (≤ 30 ngày)</option>
                <option value="CANCELLED_RETURNED">Đơn Đã hủy / Trả máy</option>
                <option value="SCHEDULED">Đang hẹn lịch xóa</option>
                <option value="EXEMPT">Đang ghim miễn xóa</option>
                <option value="ALL_CLOSED">Tất cả đơn đã đóng</option>
              </select>
              <select
                className="mc-select"
                value={orderSortBy}
                onChange={(e) => {
                  setOrderSortBy(e.target.value);
                  setOrdersPage(0);
                }}
              >
                <option value="warrantyEndDate">Hết hạn lâu nhất</option>
                <option value="totalMediaBytes">Dung lượng lớn nhất</option>
                <option value="deliveredAt">Bàn giao cũ nhất</option>
              </select>
              <label className="mc-toggle-label" style={{ fontSize: 12 }}>
                <input
                  type="checkbox"
                  checked={onlyWithMedia}
                  onChange={(e) => {
                    setOnlyWithMedia(e.target.checked);
                    setOrdersPage(0);
                  }}
                />
                Chỉ hiện đơn còn ảnh/video
              </label>
            </div>
          )}

          {activeSubTab === 'assets' && (
            <div className="mc-filter-bar">
              <div className="mc-search-box">
                <Search size={14} />
                <input
                  type="text"
                  className="mc-input"
                  placeholder="Tìm tên file, object key..."
                  value={assetSearch}
                  onChange={(e) => {
                    setAssetSearch(e.target.value);
                    setAssetsPage(0);
                  }}
                />
              </div>
              <select
                className="mc-select"
                value={assetStatusFilter}
                onChange={(e) => {
                  setAssetStatusFilter(e.target.value as typeof assetStatusFilter);
                  setAssetsPage(0);
                  setSelectedAssetIds([]);
                }}
              >
                <option value="ACTIVE">ACTIVE (Đang lưu trữ)</option>
                <option value="FAILED_PERMANENT">FAILED_PERMANENT (Lỗi)</option>
                <option value="SOFT_DELETED">SOFT_DELETED (Đã xóa S3)</option>
                <option value="CLEANUP_IN_PROGRESS">IN_PROGRESS</option>
                <option value="ALL">Tất cả trạng thái</option>
              </select>
              <select
                className="mc-select"
                value={assetBucketFilter}
                onChange={(e) => {
                  setAssetBucketFilter(e.target.value);
                  setAssetsPage(0);
                }}
              >
                <option value="">Tất cả bucket</option>
                <option value="repair-media">repair-media</option>
                <option value="message-media">message-media</option>
              </select>
              <select
                className="mc-select"
                value={assetSortBy}
                onChange={(e) => {
                  setAssetSortBy(e.target.value);
                  setAssetsPage(0);
                }}
              >
                <option value="fileSize">Dung lượng lớn nhất</option>
                <option value="expiresAt">Sắp đến hạn xóa</option>
                <option value="updatedAt">Cập nhật mới nhất</option>
              </select>
              <label className="mc-toggle-label" style={{ fontSize: 12 }}>
                <input
                  type="checkbox"
                  checked={assetScheduledOnly}
                  onChange={(e) => {
                    setAssetScheduledOnly(e.target.checked);
                    setAssetsPage(0);
                  }}
                />
                Đã hẹn xóa
              </label>
              <label className="mc-toggle-label" style={{ fontSize: 12 }}>
                <input
                  type="checkbox"
                  checked={assetExemptOnly}
                  onChange={(e) => {
                    setAssetExemptOnly(e.target.checked);
                    setAssetsPage(0);
                  }}
                />
                Ghim miễn xóa
              </label>
            </div>
          )}
        </div>

        {/* TAB 1: EXPIRED WARRANTY ORDERS */}
        {activeSubTab === 'orders' && (
          <>
            {selectedOrderIds.length > 0 && (
              <div className="mc-bulk-bar">
                <div className="mc-bulk-info">
                  <span>
                    Đã chọn <strong>{selectedOrdersSummary.count}</strong> đơn hàng ({selectedOrdersSummary.files} tệp •{' '}
                    <strong>{formatBytes(selectedOrdersSummary.bytes)}</strong>)
                  </span>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => setSelectedOrderIds([])}
                  >
                    Bỏ chọn
                  </button>
                </div>
                <div className="mc-bulk-actions">
                  <button
                    type="button"
                    className="mc-btn mc-btn-danger"
                    onClick={() => {
                      setOrderDeleteAllowNonExpired(selectedOrdersSummary.hasNonExpired);
                      setShowOrderDeleteModal(true);
                    }}
                  >
                    <Trash2 size={14} />
                    Xóa media ngay
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => {
                      const tomorrow = new Date(Date.now() + 24 * 3600 * 1000);
                      setOrderScheduleInput(toDatetimeLocalValue(tomorrow.toISOString()));
                      setShowOrderScheduleModal(true);
                    }}
                  >
                    <Calendar size={14} />
                    Đặt / Hủy lịch xóa
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => void handleExemptSelectedOrders(true)}
                  >
                    <Lock size={14} />
                    Ghim miễn xóa
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => void handleExemptSelectedOrders(false)}
                  >
                    <Unlock size={14} />
                    Bỏ ghim
                  </button>
                </div>
              </div>
            )}

            <div className="mc-table-wrap">
              {warrantyOrders.length === 0 ? (
                <div className="mc-empty">
                  <ShieldCheck size={32} />
                  <strong>Không có đơn hàng nào khớp bộ lọc hiện tại</strong>
                  <span>
                    Nếu các đơn cũ có ảnh nhưng chưa hiển thị dung lượng, hãy nhấn{' '}
                    <strong>&ldquo;Đồng bộ media cũ&rdquo;</strong> ở góc trên bên phải.
                  </span>
                </div>
              ) : (
                <table className="mc-table">
                  <thead>
                    <tr>
                      <th style={{ width: 38 }}>
                        <input
                          type="checkbox"
                          className="mc-checkbox"
                          checked={
                            warrantyOrders.length > 0 &&
                            warrantyOrders.every((o) => selectedOrderIds.includes(o.orderId))
                          }
                          onChange={toggleAllOrdersOnPage}
                        />
                      </th>
                      <th>Mã đơn / Thiết bị</th>
                      <th>Khách hàng</th>
                      <th>Bàn giao</th>
                      <th>Hạn bảo hành</th>
                      <th>Ảnh / Dung lượng</th>
                      <th>Trạng thái dọn</th>
                      <th>Thao tác</th>
                    </tr>
                  </thead>
                  <tbody>
                    {warrantyOrders.map((ord) => (
                      <tr key={ord.orderId}>
                        <td>
                          <input
                            type="checkbox"
                            className="mc-checkbox"
                            checked={selectedOrderIds.includes(ord.orderId)}
                            onChange={() => toggleOrderSelection(ord.orderId)}
                          />
                        </td>
                        <td>
                          <div className="mc-mono" style={{ fontWeight: 700 }}>
                            {ord.orderCode}
                          </div>
                          <div style={{ fontSize: 12, color: '#64748b' }}>{ord.deviceName}</div>
                        </td>
                        <td>
                          <div style={{ fontWeight: 600 }}>{ord.customerName}</div>
                          {ord.customerPhone && (
                            <div style={{ fontSize: 11.5, color: '#64748b' }}>{ord.customerPhone}</div>
                          )}
                        </td>
                        <td>
                          <div>{formatDateOnly(ord.deliveredAt || ord.completedAt || ord.receivedAt)}</div>
                          <span className="mc-mono" style={{ fontSize: 11, color: '#64748b' }}>
                            {ord.status}
                          </span>
                        </td>
                        <td>
                          <div style={{ fontWeight: 700, color: ord.warrantyExpired ? '#e11d48' : '#059669' }}>
                            {formatDateOnly(ord.warrantyEndDate)}
                          </div>
                          <div style={{ fontSize: 11.5, color: '#64748b' }}>
                            {formatWarrantySource(ord.warrantySource)}
                          </div>
                          <div style={{ fontSize: 11, color: ord.warrantyExpired ? '#be123c' : '#047857' }}>
                            {ord.warrantyExpired
                              ? `Quá hạn ${ord.daysPastExpiry} ngày`
                              : `Còn ${Math.abs(ord.daysPastExpiry)} ngày`}
                          </div>
                        </td>
                        <td>
                          <div style={{ fontWeight: 700 }}>{ord.activeMediaCount} tệp</div>
                          <div style={{ fontSize: 12, color: '#2563eb', fontWeight: 600 }}>
                            {formatBytes(ord.totalMediaBytes)}
                          </div>
                          {ord.softDeletedMediaCount > 0 && (
                            <div style={{ fontSize: 11, color: '#64748b' }}>
                              Đã dọn: {ord.softDeletedMediaCount} tệp
                            </div>
                          )}
                        </td>
                        <td>
                          <div style={{ display: 'flex', flexDirection: 'column', gap: 4, alignItems: 'flex-start' }}>
                            {ord.mediaCleanupExempt && (
                              <span className="mc-status-badge exempt">
                                <Lock size={11} /> Miễn xóa
                              </span>
                            )}
                            {ord.mediaScheduledDeleteAt && (
                              <span className="mc-status-badge scheduled">
                                <Calendar size={11} /> Hẹn: {formatDateTime(ord.mediaScheduledDeleteAt)}
                              </span>
                            )}
                            {!ord.mediaCleanupExempt && !ord.mediaScheduledDeleteAt && ord.eligibleForAutoCleanup && (
                              <span className="mc-status-badge partial">Đủ điều kiện tự động xóa</span>
                            )}
                            {ord.mediaCleanedAt && (
                              <span className="mc-status-badge soft-deleted">
                                Đã dọn {formatDateOnly(ord.mediaCleanedAt)}
                              </span>
                            )}
                          </div>
                        </td>
                        <td>
                          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                            <button
                              type="button"
                              className="mc-btn mc-btn-outline"
                              onClick={() => setPreviewOrder(ord)}
                            >
                              <Eye size={13} />
                              Xem ảnh ({ord.mediaItems.length})
                            </button>
                            <button
                              type="button"
                              className="mc-btn mc-btn-outline"
                              title={ord.mediaCleanupExempt ? 'Bỏ ghim miễn xóa' : 'Ghim miễn xóa'}
                              onClick={() => void handleExemptSelectedOrders(!ord.mediaCleanupExempt, [ord.orderId])}
                            >
                              {ord.mediaCleanupExempt ? <Unlock size={13} /> : <Lock size={13} />}
                            </button>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>

            <div className="mc-pagination">
              <span>
                Trang {ordersPage + 1} / {ordersTotalPages} ({ordersTotalElements} đơn)
              </span>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={ordersPage <= 0}
                  onClick={() => setOrdersPage((p) => Math.max(0, p - 1))}
                >
                  <ChevronLeft size={14} /> Trước
                </button>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={ordersPage + 1 >= ordersTotalPages}
                  onClick={() => setOrdersPage((p) => p + 1)}
                >
                  Sau <ChevronRight size={14} />
                </button>
              </div>
            </div>
          </>
        )}

        {/* TAB 2: SELECTIVE MEDIA ASSETS */}
        {activeSubTab === 'assets' && (
          <>
            {selectedAssetIds.length > 0 && (
              <div className="mc-bulk-bar">
                <div className="mc-bulk-info">
                  <span>
                    Đã chọn <strong>{selectedAssetsSummary.count}</strong> tệp media (
                    <strong>{formatBytes(selectedAssetsSummary.bytes)}</strong>)
                  </span>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => setSelectedAssetIds([])}
                  >
                    Bỏ chọn
                  </button>
                </div>
                <div className="mc-bulk-actions">
                  <button
                    type="button"
                    className="mc-btn mc-btn-danger"
                    onClick={() => setShowAssetDeleteModal(true)}
                  >
                    <Trash2 size={14} />
                    Xóa ngay đã chọn
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => {
                      const tomorrow = new Date(Date.now() + 24 * 3600 * 1000);
                      setAssetScheduleInput(toDatetimeLocalValue(tomorrow.toISOString()));
                      setShowAssetScheduleModal(true);
                    }}
                  >
                    <Calendar size={14} />
                    Hẹn / Hủy lịch xóa
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => void handleExemptSelectedAssets(true)}
                  >
                    <Lock size={14} />
                    Ghim miễn xóa
                  </button>
                  <button
                    type="button"
                    className="mc-btn mc-btn-outline"
                    onClick={() => void handleExemptSelectedAssets(false)}
                  >
                    <Unlock size={14} />
                    Bỏ ghim
                  </button>
                </div>
              </div>
            )}

            <div className="mc-table-wrap">
              {assets.length === 0 ? (
                <div className="mc-empty">
                  <HardDrive size={32} />
                  <strong>Không có bản ghi Media nào khớp bộ lọc</strong>
                  <span>Hãy thử đổi bộ lọc hoặc nhấn &ldquo;Đồng bộ media cũ&rdquo;.</span>
                </div>
              ) : (
                <table className="mc-table">
                  <thead>
                    <tr>
                      <th style={{ width: 38 }}>
                        <input
                          type="checkbox"
                          className="mc-checkbox"
                          checked={
                            assets.filter((a) => a.status !== 'SOFT_DELETED').length > 0 &&
                            assets
                              .filter((a) => a.status !== 'SOFT_DELETED')
                              .every((a) => selectedAssetIds.includes(a.id))
                          }
                          onChange={toggleAllAssetsOnPage}
                        />
                      </th>
                      <th>Bucket / Object Key</th>
                      <th>Phân hệ</th>
                      <th>Dung lượng</th>
                      <th>Trạng thái</th>
                      <th>Hạn xóa (expires_at)</th>
                      <th>Retry / Lỗi</th>
                      <th>Thao tác</th>
                    </tr>
                  </thead>
                  <tbody>
                    {assets.map((asset) => (
                      <tr key={asset.id}>
                        <td>
                          <input
                            type="checkbox"
                            className="mc-checkbox"
                            disabled={asset.status === 'SOFT_DELETED'}
                            checked={selectedAssetIds.includes(asset.id)}
                            onChange={() => toggleAssetSelection(asset.id)}
                          />
                        </td>
                        <td>
                          <div style={{ fontWeight: 600 }}>{asset.originalFilename || asset.objectKey}</div>
                          <div className="mc-mono" style={{ color: '#64748b', fontSize: 11.5 }}>
                            {asset.bucketName}/{asset.objectKey}
                          </div>
                        </td>
                        <td>
                          <span className="mc-mono">{asset.moduleSource}</span>
                        </td>
                        <td style={{ fontWeight: 700 }}>{formatBytes(asset.fileSize)}</td>
                        <td>
                          <div style={{ display: 'flex', flexDirection: 'column', gap: 4, alignItems: 'flex-start' }}>
                            {renderAssetStatusBadge(asset.status)}
                            {asset.cleanupExempt && (
                              <span className="mc-status-badge exempt">
                                <Lock size={11} /> Miễn xóa
                              </span>
                            )}
                          </div>
                        </td>
                        <td>
                          <div>{formatDateTime(asset.expiresAt)}</div>
                          {asset.scheduledDeleteBy && (
                            <div style={{ fontSize: 11, color: '#0284c7' }}>
                              Hẹn bởi: {asset.scheduledDeleteBy}
                            </div>
                          )}
                          {asset.deletedAt && (
                            <div style={{ fontSize: 11, color: '#64748b' }}>
                              Đã xóa: {formatDateTime(asset.deletedAt)}
                            </div>
                          )}
                        </td>
                        <td>
                          <div style={{ fontWeight: 600 }}>
                            {asset.retryCount} / {asset.maxRetries}
                          </div>
                          {asset.lastErrorCode && (
                            <div style={{ color: '#e11d48', fontSize: 11.5 }}>
                              {asset.lastErrorCode}
                            </div>
                          )}
                        </td>
                        <td>
                          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                            {asset.status === 'ACTIVE' && asset.storageUrl && (
                              <a
                                href={asset.storageUrl}
                                target="_blank"
                                rel="noreferrer"
                                className="mc-btn mc-btn-outline"
                                style={{ textDecoration: 'none' }}
                              >
                                <Eye size={13} />
                              </a>
                            )}
                            {asset.status !== 'SOFT_DELETED' && (
                              <button
                                type="button"
                                className="mc-btn mc-btn-outline"
                                onClick={() => void handleExemptSelectedAssets(!asset.cleanupExempt, [asset.id])}
                                title={asset.cleanupExempt ? 'Bỏ ghim miễn xóa' : 'Ghim miễn xóa'}
                              >
                                {asset.cleanupExempt ? <Unlock size={13} /> : <Lock size={13} />}
                              </button>
                            )}
                            {asset.status === 'FAILED_PERMANENT' && (
                              <button
                                type="button"
                                className="mc-btn mc-btn-outline"
                                disabled={retryingMediaId === asset.id}
                                onClick={() => void handleRetryAsset(asset.id)}
                              >
                                {retryingMediaId === asset.id ? (
                                  <Loader2 size={13} className="spin" />
                                ) : (
                                  <RotateCcw size={13} />
                                )}
                                Retry
                              </button>
                            )}
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>

            <div className="mc-pagination">
              <span>
                Trang {assetsPage + 1} / {assetsTotalPages}
              </span>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={assetsPage <= 0}
                  onClick={() => setAssetsPage((p) => Math.max(0, p - 1))}
                >
                  <ChevronLeft size={14} /> Trước
                </button>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={assetsPage + 1 >= assetsTotalPages}
                  onClick={() => setAssetsPage((p) => p + 1)}
                >
                  Sau <ChevronRight size={14} />
                </button>
              </div>
            </div>
          </>
        )}

        {/* TAB 3: CLEANUP JOBS & AUDIT LOGS */}
        {activeSubTab === 'jobs' && (
          <>
            <div className="mc-table-wrap">
              {jobs.length === 0 ? (
                <div className="mc-empty">
                  <FileText size={32} />
                  <strong>Chưa có phiên chạy Cleanup Job nào</strong>
                  <span>Các phiên xóa tự động theo lịch hoặc xóa chọn lọc sẽ được ghi lại tại đây.</span>
                </div>
              ) : (
                <table className="mc-table">
                  <thead>
                    <tr>
                      <th>Mã Job</th>
                      <th>Nguồn kích hoạt</th>
                      <th>Trạng thái</th>
                      <th>Đã xử lý</th>
                      <th>Đã xóa S3</th>
                      <th>Bỏ qua / Lỗi</th>
                      <th>Dung lượng giải phóng</th>
                      <th>Thời gian bắt đầu</th>
                      <th>Chi tiết Audit</th>
                    </tr>
                  </thead>
                  <tbody>
                    {jobs.map((job) => (
                      <tr key={job.id}>
                        <td className="mc-mono" style={{ fontWeight: 700 }}>
                          {job.jobCode}
                        </td>
                        <td>
                          <span className="mc-mono">{job.triggerType}</span>
                        </td>
                        <td>{renderJobStatusBadge(job.status)}</td>
                        <td>
                          {job.totalBatches} batch ({job.totalProcessed} tệp)
                        </td>
                        <td style={{ color: '#059669', fontWeight: 700 }}>{job.deletedCount}</td>
                        <td>
                          <span style={{ color: '#d97706', fontWeight: 600 }}>{job.skippedCount}</span> /{' '}
                          <span style={{ color: job.failedCount > 0 ? '#e11d48' : '#64748b', fontWeight: 700 }}>
                            {job.failedCount}
                          </span>
                        </td>
                        <td style={{ fontWeight: 700 }}>{formatBytes(job.freedBytes)}</td>
                        <td>{formatDateTime(job.startedAt)}</td>
                        <td>
                          <button
                            type="button"
                            className="mc-btn mc-btn-outline"
                            onClick={() => void handleOpenJobLogs(job)}
                          >
                            <FileText size={13} />
                            Audit Log
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>

            <div className="mc-pagination">
              <span>
                Trang {jobsPage + 1} / {jobsTotalPages}
              </span>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={jobsPage <= 0}
                  onClick={() => setJobsPage((p) => Math.max(0, p - 1))}
                >
                  <ChevronLeft size={14} /> Trước
                </button>
                <button
                  type="button"
                  className="mc-btn mc-btn-outline"
                  disabled={jobsPage + 1 >= jobsTotalPages}
                  onClick={() => setJobsPage((p) => p + 1)}
                >
                  Sau <ChevronRight size={14} />
                </button>
              </div>
            </div>
          </>
        )}
      </div>

      {/* Modal: Preview Order Media */}
      {previewOrder && (
        <div className="mc-modal-backdrop" onClick={() => setPreviewOrder(null)}>
          <div className="mc-modal" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <ImageIcon size={18} />
                Media của đơn {previewOrder.orderCode} — {previewOrder.deviceName}
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setPreviewOrder(null)}
              >
                <X size={15} /> Đóng
              </button>
            </div>
            <div className="mc-modal-body">
              {previewOrder.mediaItems.length === 0 ? (
                <div className="mc-empty">
                  <ImageIcon size={28} />
                  <span>Đơn hàng này không có ảnh/video đính kèm.</span>
                </div>
              ) : (
                <div className="mc-media-grid">
                  {previewOrder.mediaItems.map((m) => (
                    <div key={m.repairImageId} className="mc-media-card">
                      {m.status === 'SOFT_DELETED' ? (
                        <div className="mc-media-thumb">
                          <span>Đã xóa khỏi S3</span>
                        </div>
                      ) : m.mediaType === 'IMAGE' ? (
                        <a href={m.imageUrl} target="_blank" rel="noreferrer">
                          <img src={m.imageUrl} alt={m.caption || m.repairImageId} className="mc-media-thumb" />
                        </a>
                      ) : (
                        <a
                          href={m.imageUrl}
                          target="_blank"
                          rel="noreferrer"
                          className="mc-media-thumb"
                          style={{ textDecoration: 'none' }}
                        >
                          <span>{m.mediaType} (Mở xem)</span>
                        </a>
                      )}
                      <div className="mc-media-meta">
                        <strong>{m.caption || m.mediaType}</strong>
                        <span>
                          {formatBytes(m.fileSize)} • {m.status}
                        </span>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Modal: Confirm Delete Selected Orders Media */}
      {showOrderDeleteModal && (
        <div className="mc-modal-backdrop" onClick={() => setShowOrderDeleteModal(false)}>
          <div className="mc-modal mc-modal-sm" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <Trash2 size={18} color="#e11d48" />
                Xác nhận xóa media của {selectedOrdersSummary.count} đơn hàng
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowOrderDeleteModal(false)}
              >
                <X size={15} />
              </button>
            </div>
            <div className="mc-modal-content-pad">
              <div className="mc-warning-box">
                <AlertTriangle size={18} style={{ flexShrink: 0, marginTop: 2 }} />
                <div>
                  Hành động này sẽ <strong>xóa vĩnh viễn {selectedOrdersSummary.files} tệp ảnh/video</strong> (
                  <strong>{formatBytes(selectedOrdersSummary.bytes)}</strong>) trên MinIO. Toàn bộ thông tin đơn hàng,
                  báo giá, linh kiện và lịch sử khách hàng vẫn được <strong>giữ nguyên</strong>.
                </div>
              </div>

              {selectedOrdersSummary.hasNonExpired && (
                <label className="mc-toggle-label">
                  <input
                    type="checkbox"
                    checked={orderDeleteAllowNonExpired}
                    onChange={(e) => setOrderDeleteAllowNonExpired(e.target.checked)}
                  />
                  Cho phép xóa cả các đơn trong danh sách chọn chưa hết hạn bảo hành
                </label>
              )}

              <div className="mc-field">
                <label>Ghi chú / Lý do xóa (lưu vào Audit Log)</label>
                <input
                  type="text"
                  className="mc-input"
                  placeholder="VD: Dọn dẹp định kỳ đơn hết bảo hành quý 4"
                  value={orderDeleteReason}
                  onChange={(e) => setOrderDeleteReason(e.target.value)}
                />
              </div>
            </div>
            <div className="mc-modal-footer">
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowOrderDeleteModal(false)}
              >
                Hủy
              </button>
              <button
                type="button"
                className="mc-btn mc-btn-danger"
                disabled={deletingOrders}
                onClick={() => void handleDeleteSelectedOrders()}
              >
                {deletingOrders ? <Loader2 size={14} className="spin" /> : <Trash2 size={14} />}
                Xác nhận xóa ngay
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal: Schedule Selected Orders */}
      {showOrderScheduleModal && (
        <div className="mc-modal-backdrop" onClick={() => setShowOrderScheduleModal(false)}>
          <div className="mc-modal mc-modal-sm" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <Calendar size={18} />
                Hẹn lịch xóa cho {selectedOrdersSummary.count} đơn hàng
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowOrderScheduleModal(false)}
              >
                <X size={15} />
              </button>
            </div>
            <div className="mc-modal-content-pad">
              <p style={{ margin: 0, fontSize: 13, color: '#64748b' }}>
                Các đơn được hẹn lịch sẽ tự động được dọn media ở phiên Cleanup kế tiếp sau mốc thời gian đã chọn.
              </p>
              <div className="mc-field">
                <label>Ngày &amp; Giờ bắt đầu đủ điều kiện xóa</label>
                <input
                  type="datetime-local"
                  className="mc-input"
                  value={orderScheduleInput}
                  onChange={(e) => setOrderScheduleInput(e.target.value)}
                />
              </div>
            </div>
            <div className="mc-modal-footer">
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                disabled={schedulingOrders}
                onClick={() => void handleScheduleSelectedOrders(true)}
              >
                Hủy lịch xóa của các đơn này
              </button>
              <button
                type="button"
                className="mc-btn mc-btn-primary"
                disabled={schedulingOrders}
                onClick={() => void handleScheduleSelectedOrders(false)}
              >
                {schedulingOrders ? <Loader2 size={14} className="spin" /> : <Save size={14} />}
                Lưu lịch xóa
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal: Confirm Delete Selected Assets */}
      {showAssetDeleteModal && (
        <div className="mc-modal-backdrop" onClick={() => setShowAssetDeleteModal(false)}>
          <div className="mc-modal mc-modal-sm" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <Trash2 size={18} color="#e11d48" />
                Xác nhận xóa {selectedAssetsSummary.count} tệp Media
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowAssetDeleteModal(false)}
              >
                <X size={15} />
              </button>
            </div>
            <div className="mc-modal-content-pad">
              <div className="mc-warning-box">
                <AlertTriangle size={18} style={{ flexShrink: 0, marginTop: 2 }} />
                <div>
                  Bạn sắp xóa vĩnh viễn <strong>{selectedAssetsSummary.count} tệp</strong> (
                  <strong>{formatBytes(selectedAssetsSummary.bytes)}</strong>) khỏi MinIO. Tệp đang ghim miễn xóa sẽ
                  tự động được bỏ qua.
                </div>
              </div>
              <label className="mc-toggle-label">
                <input
                  type="checkbox"
                  checked={assetForceRelease}
                  onChange={(e) => setAssetForceRelease(e.target.checked)}
                />
                Cho phép giải phóng tham chiếu nếu tệp vẫn đang gắn với đơn sửa chữa / tin nhắn
              </label>
            </div>
            <div className="mc-modal-footer">
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowAssetDeleteModal(false)}
              >
                Hủy
              </button>
              <button
                type="button"
                className="mc-btn mc-btn-danger"
                disabled={deletingAssets}
                onClick={() => void handleDeleteSelectedAssets()}
              >
                {deletingAssets ? <Loader2 size={14} className="spin" /> : <Trash2 size={14} />}
                Xóa ngay
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal: Schedule Selected Assets */}
      {showAssetScheduleModal && (
        <div className="mc-modal-backdrop" onClick={() => setShowAssetScheduleModal(false)}>
          <div className="mc-modal mc-modal-sm" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <Calendar size={18} />
                Hẹn lịch xóa cho {selectedAssetsSummary.count} tệp Media
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setShowAssetScheduleModal(false)}
              >
                <X size={15} />
              </button>
            </div>
            <div className="mc-modal-content-pad">
              <div className="mc-field">
                <label>Ngày &amp; Giờ hết hạn (expires_at)</label>
                <input
                  type="datetime-local"
                  className="mc-input"
                  value={assetScheduleInput}
                  onChange={(e) => setAssetScheduleInput(e.target.value)}
                />
              </div>
              <label className="mc-toggle-label">
                <input
                  type="checkbox"
                  checked={assetScheduleReleaseRef}
                  onChange={(e) => setAssetScheduleReleaseRef(e.target.checked)}
                />
                Tự động giải phóng tham chiếu để Cleanup Engine có thể xóa khi đến hạn
              </label>
            </div>
            <div className="mc-modal-footer">
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                disabled={schedulingAssets}
                onClick={() => void handleScheduleSelectedAssets(true)}
              >
                Hủy hẹn xóa
              </button>
              <button
                type="button"
                className="mc-btn mc-btn-primary"
                disabled={schedulingAssets}
                onClick={() => void handleScheduleSelectedAssets(false)}
              >
                {schedulingAssets ? <Loader2 size={14} className="spin" /> : <Save size={14} />}
                Lưu lịch xóa
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Audit Log Modal */}
      {selectedJob && (
        <div className="mc-modal-backdrop" onClick={() => setSelectedJob(null)}>
          <div className="mc-modal" onClick={(e) => e.stopPropagation()}>
            <div className="mc-modal-header">
              <h3 className="mc-modal-title">
                <FileText size={18} />
                Nhật ký Audit Log — Phiên {selectedJob.jobCode}
              </h3>
              <button
                type="button"
                className="mc-btn mc-btn-outline"
                onClick={() => setSelectedJob(null)}
              >
                <X size={15} /> Đóng
              </button>
            </div>
            <div className="mc-modal-body">
              {loadingLogs ? (
                <div className="mc-empty">
                  <Loader2 size={28} className="spin" />
                  <span>Đang tải nhật ký Audit Log...</span>
                </div>
              ) : jobLogs.length === 0 ? (
                <div className="mc-empty">
                  <AlertTriangle size={28} />
                  <span>Không có bản ghi Audit Log nào trong phiên chạy này.</span>
                </div>
              ) : (
                <table className="mc-table">
                  <thead>
                    <tr>
                      <th>Thời gian</th>
                      <th>Bucket / Object Key</th>
                      <th>Hành động</th>
                      <th>Kết quả</th>
                      <th>Lần thử</th>
                      <th>Thời gian S3</th>
                      <th>Chi tiết lỗi</th>
                    </tr>
                  </thead>
                  <tbody>
                    {jobLogs.map((logItem) => (
                      <tr key={logItem.id}>
                        <td>{formatDateTime(logItem.createdAt)}</td>
                        <td className="mc-mono">
                          {logItem.bucketName}/{logItem.objectKey}
                        </td>
                        <td className="mc-mono">{logItem.action}</td>
                        <td>
                          <span
                            className={`mc-status-badge ${
                              logItem.outcome === 'SUCCESS'
                                ? 'success'
                                : logItem.outcome === 'SKIPPED'
                                ? 'skipped'
                                : 'failed'
                            }`}
                          >
                            {logItem.outcome}
                          </span>
                        </td>
                        <td>#{logItem.attemptNumber}</td>
                        <td>{logItem.durationMs} ms</td>
                        <td style={{ color: '#e11d48', fontSize: 12 }}>
                          {logItem.errorCode
                            ? `${logItem.errorCode}: ${logItem.errorMessage || ''}`
                            : logItem.errorMessage || '—'}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
