import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  Bell,
  ClipboardList,
  Edit2,
  Plus,
  RefreshCw,
  RotateCcw,
  Search,
  Send,
  SlidersHorizontal,
  Trash2,
  Users,
  X,
} from '@/components/icons';
import {
  createSystemAnnouncement,
  deleteSystemAnnouncement,
  deleteSystemNotificationItem,
  fetchAllSystemNotifications,
  fetchNotificationTemplates,
  fetchSystemAnnouncements,
  resendSystemAnnouncement,
  resetNotificationTemplate,
  updateNotificationTemplate,
  updateSystemAnnouncement,
  updateSystemNotificationItem,
  type AdminNotificationItem,
  type NotificationTemplateItem,
  type SystemAnnouncementAudience,
  type SystemAnnouncementItem,
} from '../utils/notificationAdminApi';
import './NotificationManagementTab.css';

interface NotificationManagementTabProps {
  showToast: (message: string) => void;
  refreshTrigger?: number;
}

const AUDIENCE_LABELS: Record<SystemAnnouncementAudience, string> = {
  ALL: 'Toàn hệ thống',
  CUSTOMERS: 'Khách hàng',
  STAFF: 'Nhân viên nội bộ',
  ROLES: 'Theo vai trò cụ thể',
};

const ROLE_OPTIONS: Array<{ value: string; label: string }> = [
  { value: 'SUPER_ADMIN', label: 'Super Admin' },
  { value: 'ADMIN', label: 'Quản trị viên' },
  { value: 'MANAGER', label: 'Quản lý' },
  { value: 'TECHNICIAN', label: 'Kỹ thuật viên' },
  { value: 'WAREHOUSE', label: 'Thủ kho' },
  { value: 'EMPLOYEE', label: 'Nhân viên' },
  { value: 'CUSTOMER', label: 'Khách hàng' },
];

const TEMPLATE_CATEGORIES: Array<{ key: string; label: string }> = [
  { key: 'ALL', label: 'Tất cả' },
  { key: 'CUSTOMER', label: 'Khách hàng & Báo giá' },
  { key: 'REPAIR', label: 'Đơn sửa chữa' },
  { key: 'WAREHOUSE', label: 'Kho & Linh kiện' },
  { key: 'ATTENDANCE', label: 'Chấm công' },
  { key: 'SYSTEM', label: 'Hệ thống & Tài khoản' },
];

function formatDateTime(iso: string | null): string {
  if (!iso) return '—';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleString('vi-VN', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

function renderSamplePreview(template: string, sampleTitle: string, sampleBody: string): string {
  return template
    .replaceAll('{{title}}', sampleTitle)
    .replaceAll('{{body}}', sampleBody)
    .replaceAll('{{refId}}', 'RO-2026-001')
    .replaceAll('{{refType}}', 'REPAIR_ORDER');
}

export const NotificationManagementTab: React.FC<NotificationManagementTabProps> = ({
  showToast,
  refreshTrigger = 0,
}) => {
  const [subTab, setSubTab] = useState<'templates' | 'all' | 'announcements'>('templates');

  // All system notifications state
  const [allNotifs, setAllNotifs] = useState<AdminNotificationItem[]>([]);
  const [allNotifsTotal, setAllNotifsTotal] = useState(0);
  const [allNotifsPage, setAllNotifsPage] = useState(0);
  const [allNotifsTotalPages, setAllNotifsTotalPages] = useState(0);
  const [loadingAllNotifs, setLoadingAllNotifs] = useState(false);
  const [allSearch, setAllSearch] = useState('');
  const [allTypeFilter, setAllTypeFilter] = useState('ALL');
  const [allReadFilter, setAllReadFilter] = useState<'ALL' | 'UNREAD' | 'READ'>('ALL');
  const [editingNotifItem, setEditingNotifItem] = useState<AdminNotificationItem | null>(null);
  const [editItemTitle, setEditItemTitle] = useState('');
  const [editItemBody, setEditItemBody] = useState('');
  const [savingNotifItem, setSavingNotifItem] = useState(false);

  // Announcements state
  const [announcements, setAnnouncements] = useState<SystemAnnouncementItem[]>([]);
  const [loadingAnnouncements, setLoadingAnnouncements] = useState(false);
  const [announcementSearch, setAnnouncementSearch] = useState('');
  const [audienceFilter, setAudienceFilter] = useState('ALL_FILTER');
  const [statusFilter, setStatusFilter] = useState('ALL');

  // Create / Edit announcement modal state
  const [editingAnnouncement, setEditingAnnouncement] = useState<SystemAnnouncementItem | null>(null);
  const [isAnnouncementModalOpen, setIsAnnouncementModalOpen] = useState(false);
  const [formTitle, setFormTitle] = useState('');
  const [formBody, setFormBody] = useState('');
  const [formAudience, setFormAudience] = useState<SystemAnnouncementAudience>('ALL');
  const [formRoles, setFormRoles] = useState<string[]>([]);
  const [formPushEnabled, setFormPushEnabled] = useState(true);
  const [savingAnnouncement, setSavingAnnouncement] = useState(false);
  const [busyAnnouncementId, setBusyAnnouncementId] = useState<string | null>(null);

  // Templates state
  const [templates, setTemplates] = useState<NotificationTemplateItem[]>([]);
  const [loadingTemplates, setLoadingTemplates] = useState(false);
  const [templateSearch, setTemplateSearch] = useState('');
  const [templateCategory, setTemplateCategory] = useState('ALL');
  const [editingTemplate, setEditingTemplate] = useState<NotificationTemplateItem | null>(null);
  const [tplDisplayName, setTplDisplayName] = useState('');
  const [tplDescription, setTplDescription] = useState('');
  const [tplTitle, setTplTitle] = useState('');
  const [tplBody, setTplBody] = useState('');
  const [tplEnabled, setTplEnabled] = useState(true);
  const [tplPushEnabled, setTplPushEnabled] = useState(true);
  const [savingTemplate, setSavingTemplate] = useState(false);

  const loadAllNotifications = useCallback(
    async (pageOverride?: number) => {
      setLoadingAllNotifs(true);
      try {
        const targetPage = pageOverride ?? allNotifsPage;
        const data = await fetchAllSystemNotifications({
          keyword: allSearch,
          type: allTypeFilter,
          isRead: allReadFilter === 'ALL' ? null : allReadFilter === 'READ',
          page: targetPage,
          size: 25,
        });
        setAllNotifs(Array.isArray(data?.content) ? data.content : []);
        setAllNotifsTotal(data?.totalElements ?? 0);
        setAllNotifsTotalPages(data?.totalPages ?? 0);
      } catch (err) {
        showToast(err instanceof Error ? err.message : 'Lỗi tải danh sách thông báo hệ thống');
      } finally {
        setLoadingAllNotifs(false);
      }
    },
    [allNotifsPage, allReadFilter, allSearch, allTypeFilter, showToast]
  );

  const loadAnnouncements = useCallback(async () => {
    setLoadingAnnouncements(true);
    try {
      const data = await fetchSystemAnnouncements();
      setAnnouncements(Array.isArray(data) ? data : []);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Lỗi tải danh sách thông báo chung');
    } finally {
      setLoadingAnnouncements(false);
    }
  }, [showToast]);

  const loadTemplates = useCallback(async () => {
    setLoadingTemplates(true);
    try {
      const data = await fetchNotificationTemplates();
      setTemplates(Array.isArray(data) ? data : []);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Lỗi tải cấu hình mẫu thông báo');
    } finally {
      setLoadingTemplates(false);
    }
  }, [showToast]);

  useEffect(() => {
    void loadTemplates();
    void loadAnnouncements();
  }, [loadTemplates, loadAnnouncements, refreshTrigger]);

  useEffect(() => {
    void loadAllNotifications();
  }, [loadAllNotifications, refreshTrigger]);

  const filteredAnnouncements = useMemo(() => {
    const kw = announcementSearch.trim().toLowerCase();
    return announcements.filter(item => {
      if (kw && !item.title.toLowerCase().includes(kw) && !item.body.toLowerCase().includes(kw)) {
        return false;
      }
      if (audienceFilter !== 'ALL_FILTER' && item.audience !== audienceFilter) {
        return false;
      }
      if (statusFilter !== 'ALL' && item.status !== statusFilter) {
        return false;
      }
      return true;
    });
  }, [announcements, announcementSearch, audienceFilter, statusFilter]);

  const filteredTemplates = useMemo(() => {
    const kw = templateSearch.trim().toLowerCase();
    return templates.filter(t => {
      if (templateCategory !== 'ALL' && t.category !== templateCategory) {
        return false;
      }
      if (
        kw &&
        !t.displayName.toLowerCase().includes(kw) &&
        !t.type.toLowerCase().includes(kw) &&
        !t.sampleTitle.toLowerCase().includes(kw) &&
        !t.sampleBody.toLowerCase().includes(kw) &&
        !(t.description ?? '').toLowerCase().includes(kw)
      ) {
        return false;
      }
      return true;
    });
  }, [templates, templateCategory, templateSearch]);

  const stats = useMemo(() => {
    const sent = announcements.filter(a => a.status === 'SENT');
    const customizedTemplates = templates.filter(t => t.customized).length;
    const enabledTemplates = templates.filter(t => t.enabled).length;
    return {
      totalTemplates: templates.length,
      enabledTemplates,
      customizedTemplates,
      allNotificationsTotal: allNotifsTotal,
      sentAnnouncements: sent.length,
    };
  }, [announcements, templates, allNotifsTotal]);

  // All notifications item handlers
  const openEditNotifItem = (item: AdminNotificationItem) => {
    setEditingNotifItem(item);
    setEditItemTitle(item.title);
    setEditItemBody(item.body);
  };

  const handleSaveNotifItem = async () => {
    if (!editingNotifItem) return;
    if (!editItemTitle.trim() || !editItemBody.trim()) {
      showToast('Tiêu đề và nội dung thông báo không được để trống');
      return;
    }
    setSavingNotifItem(true);
    try {
      const updated = await updateSystemNotificationItem(editingNotifItem.id, {
        title: editItemTitle.trim(),
        body: editItemBody.trim(),
      });
      setAllNotifs(prev => prev.map(n => (n.id === updated.id ? updated : n)));
      setEditingNotifItem(null);
      showToast('Đã cập nhật nội dung thông báo');
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể cập nhật thông báo');
    } finally {
      setSavingNotifItem(false);
    }
  };

  const handleDeleteNotifItem = async (item: AdminNotificationItem) => {
    if (!window.confirm(`Xóa thông báo "${item.title}" của ${item.recipientName}?`)) {
      return;
    }
    try {
      await deleteSystemNotificationItem(item.id);
      showToast('Đã xóa thông báo khỏi hệ thống');
      await loadAllNotifications();
      await loadTemplates();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể xóa thông báo');
    }
  };

  // Broadcast announcement handlers
  const openCreateAnnouncement = () => {
    setEditingAnnouncement(null);
    setFormTitle('');
    setFormBody('');
    setFormAudience('ALL');
    setFormRoles([]);
    setFormPushEnabled(true);
    setIsAnnouncementModalOpen(true);
  };

  const openEditAnnouncement = (item: SystemAnnouncementItem) => {
    setEditingAnnouncement(item);
    setFormTitle(item.title);
    setFormBody(item.body);
    setFormAudience(item.audience);
    setFormRoles(item.targetRoles ?? []);
    setFormPushEnabled(item.pushEnabled);
    setIsAnnouncementModalOpen(true);
  };

  const toggleRoleSelection = (role: string) => {
    setFormRoles(prev => (prev.includes(role) ? prev.filter(r => r !== role) : [...prev, role]));
  };

  const handleSaveAnnouncement = async (sendNow: boolean) => {
    if (!formTitle.trim()) {
      showToast('Vui lòng nhập tiêu đề thông báo');
      return;
    }
    if (!formBody.trim()) {
      showToast('Vui lòng nhập nội dung thông báo');
      return;
    }
    if (formAudience === 'ROLES' && formRoles.length === 0) {
      showToast('Vui lòng chọn ít nhất một vai trò nhận thông báo');
      return;
    }

    setSavingAnnouncement(true);
    try {
      const payload = {
        title: formTitle.trim(),
        body: formBody.trim(),
        audience: formAudience,
        targetRoles: formAudience === 'ROLES' ? formRoles : [],
        pushEnabled: formPushEnabled,
        sendNow,
      };
      if (editingAnnouncement) {
        await updateSystemAnnouncement(editingAnnouncement.id, payload);
        showToast(
          editingAnnouncement.status === 'SENT'
            ? 'Đã cập nhật & đồng bộ nội dung thông báo tới tất cả người nhận'
            : sendNow
              ? 'Đã cập nhật và gửi thông báo hệ thống'
              : 'Đã lưu chỉnh sửa bản nháp'
        );
      } else {
        await createSystemAnnouncement(payload);
        showToast(sendNow ? 'Đã phát hành thông báo hệ thống thành công' : 'Đã lưu bản nháp thông báo');
      }
      setIsAnnouncementModalOpen(false);
      await loadAnnouncements();
      await loadAllNotifications(0);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể lưu thông báo hệ thống');
    } finally {
      setSavingAnnouncement(false);
    }
  };

  const handleResendAnnouncement = async (item: SystemAnnouncementItem) => {
    if (!window.confirm(`Gửi lại thông báo "${item.title}" tới nhóm "${AUDIENCE_LABELS[item.audience]}"?`)) {
      return;
    }
    setBusyAnnouncementId(item.id);
    try {
      const updated = await resendSystemAnnouncement(item.id);
      showToast(`Đã gửi lại thông báo tới ${updated.sentCount} người nhận`);
      await loadAnnouncements();
      await loadAllNotifications(0);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể gửi lại thông báo');
    } finally {
      setBusyAnnouncementId(null);
    }
  };

  const handleDeleteAnnouncement = async (item: SystemAnnouncementItem) => {
    if (
      !window.confirm(
        `Thu hồi và xóa thông báo "${item.title}"? Thông báo này cũng sẽ bị ẩn khỏi hộp thư của người nhận.`
      )
    ) {
      return;
    }
    setBusyAnnouncementId(item.id);
    try {
      await deleteSystemAnnouncement(item.id);
      showToast('Đã thu hồi và xóa thông báo hệ thống');
      await loadAnnouncements();
      await loadAllNotifications();
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể xóa thông báo');
    } finally {
      setBusyAnnouncementId(null);
    }
  };

  // Template handlers
  const openEditTemplate = (tpl: NotificationTemplateItem) => {
    setEditingTemplate(tpl);
    setTplDisplayName(tpl.displayName);
    setTplDescription(tpl.description ?? '');
    setTplTitle(tpl.titleTemplate);
    setTplBody(tpl.bodyTemplate);
    setTplEnabled(tpl.enabled);
    setTplPushEnabled(tpl.pushEnabled);
  };

  const handleQuickToggleTemplate = async (
    tpl: NotificationTemplateItem,
    patch: { enabled?: boolean; pushEnabled?: boolean }
  ) => {
    try {
      const updated = await updateNotificationTemplate(tpl.type, {
        displayName: tpl.displayName,
        description: tpl.description ?? '',
        titleTemplate: tpl.titleTemplate,
        bodyTemplate: tpl.bodyTemplate,
        enabled: patch.enabled ?? tpl.enabled,
        pushEnabled: patch.pushEnabled ?? tpl.pushEnabled,
      });
      setTemplates(prev => prev.map(item => (item.type === tpl.type ? updated : item)));
      showToast(`Đã cập nhật cấu hình "${tpl.displayName}"`);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể cập nhật trạng thái thông báo');
    }
  };

  const handleSaveTemplate = async () => {
    if (!editingTemplate) return;
    if (!tplTitle.trim() || !tplBody.trim()) {
      showToast('Mẫu tiêu đề và mẫu nội dung không được để trống');
      return;
    }
    setSavingTemplate(true);
    try {
      const updated = await updateNotificationTemplate(editingTemplate.type, {
        displayName: tplDisplayName.trim() || editingTemplate.displayName,
        description: tplDescription.trim(),
        titleTemplate: tplTitle.trim(),
        bodyTemplate: tplBody.trim(),
        enabled: tplEnabled,
        pushEnabled: tplPushEnabled,
      });
      setTemplates(prev => prev.map(item => (item.type === updated.type ? updated : item)));
      setEditingTemplate(null);
      showToast('Đã lưu mẫu thông báo tự động');
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể lưu mẫu thông báo');
    } finally {
      setSavingTemplate(false);
    }
  };

  const handleResetTemplate = async (tpl: NotificationTemplateItem) => {
    try {
      const reset = await resetNotificationTemplate(tpl.type);
      setTemplates(prev => prev.map(item => (item.type === reset.type ? reset : item)));
      if (editingTemplate?.type === reset.type) {
        setTplTitle(reset.titleTemplate);
        setTplBody(reset.bodyTemplate);
        setTplEnabled(reset.enabled);
        setTplPushEnabled(reset.pushEnabled);
      }
      showToast(`Đã khôi phục mẫu mặc định cho "${tpl.displayName}"`);
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Không thể khôi phục mặc định');
    }
  };

  return (
    <div className="notif-mgmt-page">
      <div className="notif-mgmt-header-card">
        <div className="notif-mgmt-title-block">
          <h2>
            <Bell size={20} />
            Quản lý toàn bộ thông báo hệ thống
          </h2>
          <p>
            Quản lý tất cả {templates.length} mẫu thông báo cũ &amp; mới của hệ thống, xem/chỉnh sửa toàn bộ thông báo đã gửi và phát hành thông báo chung.
          </p>
        </div>

        <div className="notif-mgmt-tabs" role="tablist">
          <button
            type="button"
            role="tab"
            aria-selected={subTab === 'templates'}
            className={`notif-mgmt-tab-btn ${subTab === 'templates' ? 'active' : ''}`}
            onClick={() => setSubTab('templates')}
          >
            <SlidersHorizontal size={15} />
            Mẫu thông báo ({templates.length})
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={subTab === 'all'}
            className={`notif-mgmt-tab-btn ${subTab === 'all' ? 'active' : ''}`}
            onClick={() => setSubTab('all')}
          >
            <ClipboardList size={15} />
            Toàn bộ thông báo ({allNotifsTotal})
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={subTab === 'announcements'}
            className={`notif-mgmt-tab-btn ${subTab === 'announcements' ? 'active' : ''}`}
            onClick={() => setSubTab('announcements')}
          >
            <Send size={15} />
            Thông báo chung ({announcements.length})
          </button>
        </div>
      </div>

      <div className="notif-mgmt-stats-grid">
        <div className="notif-stat-card">
          <span className="notif-stat-label">Mẫu thông báo đang bật</span>
          <span className="notif-stat-value">
            {stats.enabledTemplates}/{stats.totalTemplates}
          </span>
        </div>
        <div className="notif-stat-card">
          <span className="notif-stat-label">Mẫu đã chỉnh sửa</span>
          <span className="notif-stat-value">{stats.customizedTemplates}</span>
        </div>
        <div className="notif-stat-card">
          <span className="notif-stat-label">Tổng thông báo đã phát sinh</span>
          <span className="notif-stat-value">{stats.allNotificationsTotal}</span>
        </div>
        <div className="notif-stat-card">
          <span className="notif-stat-label">Thông báo chung đã phát hành</span>
          <span className="notif-stat-value">{stats.sentAnnouncements}</span>
        </div>
      </div>

      {/* TAB 1: ALL LEGACY & CURRENT NOTIFICATION TEMPLATES */}
      {subTab === 'templates' && (
        <>
          <div className="notif-toolbar">
            <div className="notif-toolbar-filters">
              <div className="notif-search-box">
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Tìm kiếm tên mẫu, nội dung cũ, mã sự kiện..."
                  value={templateSearch}
                  onChange={e => setTemplateSearch(e.target.value)}
                />
              </div>
              <div className="notif-category-pills">
                {TEMPLATE_CATEGORIES.map(cat => (
                  <button
                    key={cat.key}
                    type="button"
                    className={`notif-pill ${templateCategory === cat.key ? 'active' : ''}`}
                    onClick={() => setTemplateCategory(cat.key)}
                  >
                    {cat.label}
                  </button>
                ))}
              </div>
            </div>
            <button
              type="button"
              className="notif-btn notif-btn-secondary"
              onClick={() => void loadTemplates()}
              disabled={loadingTemplates}
            >
              <RefreshCw size={15} />
              Tải lại
            </button>
          </div>

          {loadingTemplates && templates.length === 0 ? (
            <div className="notif-empty-state">Đang tải danh sách mẫu thông báo hệ thống...</div>
          ) : (
            <div className="notif-template-grid">
              {filteredTemplates.map(tpl => {
                const renderedTitle = renderSamplePreview(
                  tpl.titleTemplate,
                  tpl.sampleTitle,
                  tpl.sampleBody
                );
                const renderedBody = renderSamplePreview(
                  tpl.bodyTemplate,
                  tpl.sampleTitle,
                  tpl.sampleBody
                );
                return (
                  <div
                    key={tpl.type}
                    className={`notif-template-card ${!tpl.enabled ? 'disabled' : ''}`}
                  >
                    <div className="notif-card-top">
                      <div className="notif-card-heading">
                        <h3 className="notif-card-title">{tpl.displayName}</h3>
                        <span className="notif-template-code">{tpl.type}</span>
                      </div>
                      <div className="notif-card-badges">
                        <span className="notif-badge notif-badge-muted">
                          Đã phát {tpl.totalSentCount}
                        </span>
                        {tpl.customized && (
                          <span className="notif-badge notif-badge-custom">Đã tùy chỉnh</span>
                        )}
                      </div>
                    </div>

                    {tpl.description && <p className="notif-card-body">{tpl.description}</p>}

                    <div className="notif-template-preview-box">
                      <div>
                        <strong>Tiêu đề đang gửi:</strong> {renderedTitle}
                      </div>
                      <div>
                        <strong>Nội dung đang gửi:</strong> {renderedBody}
                      </div>
                      {tpl.customized && (
                        <div style={{ marginTop: 4, opacity: 0.75, fontSize: 11 }}>
                          <strong>Mẫu cấu hình:</strong> {tpl.titleTemplate} | {tpl.bodyTemplate}
                        </div>
                      )}
                    </div>

                    <div className="notif-card-footer">
                      <div className="notif-template-toggles">
                        <label className="notif-toggle-label">
                          <input
                            type="checkbox"
                            checked={tpl.enabled}
                            onChange={e =>
                              void handleQuickToggleTemplate(tpl, { enabled: e.target.checked })
                            }
                          />
                          Bật gửi
                        </label>
                        <label className="notif-toggle-label">
                          <input
                            type="checkbox"
                            checked={tpl.pushEnabled}
                            disabled={!tpl.enabled}
                            onChange={e =>
                              void handleQuickToggleTemplate(tpl, { pushEnabled: e.target.checked })
                            }
                          />
                          Push FCM
                        </label>
                      </div>
                      <div className="notif-card-actions">
                        {tpl.customized && (
                          <button
                            type="button"
                            className="notif-btn notif-btn-secondary notif-btn-sm"
                            onClick={() => void handleResetTemplate(tpl)}
                            title="Khôi phục mẫu mặc định"
                          >
                            <RotateCcw size={13} />
                          </button>
                        )}
                        <button
                          type="button"
                          className="notif-btn notif-btn-primary notif-btn-sm"
                          onClick={() => openEditTemplate(tpl)}
                        >
                          <Edit2 size={13} />
                          Chỉnh sửa mẫu
                        </button>
                      </div>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </>
      )}

      {/* TAB 2: ALL SYSTEM NOTIFICATIONS HISTORY (SEARCH, FILTER, EDIT, DELETE) */}
      {subTab === 'all' && (
        <>
          <div className="notif-toolbar">
            <div className="notif-toolbar-filters">
              <div className="notif-search-box">
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Tìm kiếm tiêu đề, nội dung, mã đơn/tham chiếu..."
                  value={allSearch}
                  onChange={e => {
                    setAllSearch(e.target.value);
                    setAllNotifsPage(0);
                  }}
                />
              </div>
              <select
                className="notif-select"
                value={allTypeFilter}
                onChange={e => {
                  setAllTypeFilter(e.target.value);
                  setAllNotifsPage(0);
                }}
              >
                <option value="ALL">Tất cả loại thông báo</option>
                <option value="SYSTEM_ANNOUNCEMENT">Thông báo chung hệ thống</option>
                {templates.map(t => (
                  <option key={t.type} value={t.type}>
                    {t.displayName}
                  </option>
                ))}
              </select>
              <select
                className="notif-select"
                value={allReadFilter}
                onChange={e => {
                  setAllReadFilter(e.target.value as 'ALL' | 'UNREAD' | 'READ');
                  setAllNotifsPage(0);
                }}
              >
                <option value="ALL">Mọi trạng thái đọc</option>
                <option value="UNREAD">Chưa đọc</option>
                <option value="READ">Đã đọc</option>
              </select>
            </div>
            <button
              type="button"
              className="notif-btn notif-btn-secondary"
              onClick={() => void loadAllNotifications()}
              disabled={loadingAllNotifs}
            >
              <RefreshCw size={15} />
              Làm mới
            </button>
          </div>

          {loadingAllNotifs && allNotifs.length === 0 ? (
            <div className="notif-empty-state">Đang tải toàn bộ thông báo hệ thống...</div>
          ) : allNotifs.length === 0 ? (
            <div className="notif-empty-state">Không tìm thấy thông báo nào phù hợp với bộ lọc.</div>
          ) : (
            <>
              <div className="notif-list">
                {allNotifs.map(item => (
                  <div key={item.id} className="notif-card">
                    <div className="notif-card-top">
                      <div className="notif-card-heading">
                        <h3 className="notif-card-title">{item.title}</h3>
                        <div className="notif-card-badges">
                          <span className="notif-badge notif-badge-audience">
                            {item.typeDisplayName}
                          </span>
                          <span className="notif-badge notif-badge-muted">
                            <Users size={11} />
                            {item.recipientName}
                            {item.recipientRole ? ` (${item.recipientRole})` : ''}
                          </span>
                          <span
                            className={`notif-badge ${
                              item.isRead ? 'notif-badge-sent' : 'notif-badge-draft'
                            }`}
                          >
                            {item.isRead ? 'Đã đọc' : 'Chưa đọc'}
                          </span>
                        </div>
                      </div>
                      <div className="notif-card-actions">
                        <button
                          type="button"
                          className="notif-btn notif-btn-secondary notif-btn-sm"
                          onClick={() => openEditNotifItem(item)}
                        >
                          <Edit2 size={13} />
                          Chỉnh sửa
                        </button>
                        <button
                          type="button"
                          className="notif-btn notif-btn-danger notif-btn-sm"
                          onClick={() => void handleDeleteNotifItem(item)}
                        >
                          <Trash2 size={13} />
                          Xóa
                        </button>
                      </div>
                    </div>

                    <p className="notif-card-body">{item.body}</p>

                    <div className="notif-card-footer">
                      <span>
                        Mã sự kiện: <code>{item.type}</code>
                        {item.refType ? ` • Tham chiếu: ${item.refType}` : ''}
                      </span>
                      <span>Phát lúc: {formatDateTime(item.createdAt)}</span>
                    </div>
                  </div>
                ))}
              </div>

              {allNotifsTotalPages > 1 && (
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    gap: 12,
                    marginTop: 4,
                  }}
                >
                  <button
                    type="button"
                    className="notif-btn notif-btn-secondary notif-btn-sm"
                    disabled={allNotifsPage <= 0 || loadingAllNotifs}
                    onClick={() => setAllNotifsPage(p => Math.max(0, p - 1))}
                  >
                    Trang trước
                  </button>
                  <span style={{ fontSize: 13, fontWeight: 600 }}>
                    Trang {allNotifsPage + 1} / {allNotifsTotalPages} ({allNotifsTotal} thông báo)
                  </span>
                  <button
                    type="button"
                    className="notif-btn notif-btn-secondary notif-btn-sm"
                    disabled={allNotifsPage + 1 >= allNotifsTotalPages || loadingAllNotifs}
                    onClick={() => setAllNotifsPage(p => p + 1)}
                  >
                    Trang sau
                  </button>
                </div>
              )}
            </>
          )}
        </>
      )}

      {/* TAB 3: BROADCAST SYSTEM ANNOUNCEMENTS */}
      {subTab === 'announcements' && (
        <>
          <div className="notif-toolbar">
            <div className="notif-toolbar-filters">
              <div className="notif-search-box">
                <Search size={15} />
                <input
                  type="text"
                  placeholder="Tìm kiếm tiêu đề, nội dung thông báo chung..."
                  value={announcementSearch}
                  onChange={e => setAnnouncementSearch(e.target.value)}
                />
              </div>
              <select
                className="notif-select"
                value={audienceFilter}
                onChange={e => setAudienceFilter(e.target.value)}
              >
                <option value="ALL_FILTER">Mọi đối tượng</option>
                <option value="ALL">Toàn hệ thống</option>
                <option value="CUSTOMERS">Khách hàng</option>
                <option value="STAFF">Nhân viên nội bộ</option>
                <option value="ROLES">Theo vai trò</option>
              </select>
              <select
                className="notif-select"
                value={statusFilter}
                onChange={e => setStatusFilter(e.target.value)}
              >
                <option value="ALL">Mọi trạng thái</option>
                <option value="SENT">Đã phát hành</option>
                <option value="DRAFT">Bản nháp</option>
              </select>
            </div>
            <div style={{ display: 'flex', gap: 8 }}>
              <button
                type="button"
                className="notif-btn notif-btn-secondary"
                onClick={() => void loadAnnouncements()}
                disabled={loadingAnnouncements}
              >
                <RefreshCw size={15} />
                Làm mới
              </button>
              <button
                type="button"
                className="notif-btn notif-btn-primary"
                onClick={openCreateAnnouncement}
              >
                <Plus size={15} />
                Tạo thông báo mới
              </button>
            </div>
          </div>

          {loadingAnnouncements && announcements.length === 0 ? (
            <div className="notif-empty-state">Đang tải danh sách thông báo chung...</div>
          ) : filteredAnnouncements.length === 0 ? (
            <div className="notif-empty-state">
              <p style={{ margin: '0 0 10px 0', fontWeight: 700 }}>Chưa có thông báo chung nào</p>
              <p style={{ margin: '0 0 16px 0', fontSize: 13 }}>
                Tạo thông báo để gửi trực tiếp tới ứng dụng Khách hàng, Nhân viên hoặc toàn hệ thống.
              </p>
              <button type="button" className="notif-btn notif-btn-primary" onClick={openCreateAnnouncement}>
                <Plus size={15} />
                Tạo thông báo đầu tiên
              </button>
            </div>
          ) : (
            <div className="notif-list">
              {filteredAnnouncements.map(item => (
                <div key={item.id} className="notif-card">
                  <div className="notif-card-top">
                    <div className="notif-card-heading">
                      <h3 className="notif-card-title">{item.title}</h3>
                      <div className="notif-card-badges">
                        <span
                          className={`notif-badge ${
                            item.status === 'SENT' ? 'notif-badge-sent' : 'notif-badge-draft'
                          }`}
                        >
                          {item.status === 'SENT' ? 'Đã phát hành' : 'Bản nháp'}
                        </span>
                        <span className="notif-badge notif-badge-audience">
                          <Users size={11} />
                          {AUDIENCE_LABELS[item.audience] || item.audience}
                          {item.audience === 'ROLES' && item.targetRoles.length > 0
                            ? `: ${item.targetRoles.join(', ')}`
                            : ''}
                        </span>
                        <span className="notif-badge notif-badge-muted">
                          {item.pushEnabled ? 'Có Push FCM' : 'Chỉ trong ứng dụng'}
                        </span>
                        {item.status === 'SENT' && (
                          <span className="notif-badge notif-badge-muted">
                            Đã đọc {item.readCount}/{item.deliveredCount}
                          </span>
                        )}
                      </div>
                    </div>

                    <div className="notif-card-actions">
                      <button
                        type="button"
                        className="notif-btn notif-btn-secondary notif-btn-sm"
                        onClick={() => openEditAnnouncement(item)}
                        disabled={busyAnnouncementId === item.id}
                      >
                        <Edit2 size={13} />
                        Chỉnh sửa
                      </button>
                      <button
                        type="button"
                        className="notif-btn notif-btn-secondary notif-btn-sm"
                        onClick={() => void handleResendAnnouncement(item)}
                        disabled={busyAnnouncementId === item.id}
                      >
                        <Send size={13} />
                        {item.status === 'SENT' ? 'Gửi lại' : 'Phát hành'}
                      </button>
                      <button
                        type="button"
                        className="notif-btn notif-btn-danger notif-btn-sm"
                        onClick={() => void handleDeleteAnnouncement(item)}
                        disabled={busyAnnouncementId === item.id}
                      >
                        <Trash2 size={13} />
                        Thu hồi
                      </button>
                    </div>
                  </div>

                  <p className="notif-card-body">{item.body}</p>

                  <div className="notif-card-footer">
                    <span>
                      Tạo bởi <strong>{item.createdByName || 'Quản trị viên'}</strong> •{' '}
                      {formatDateTime(item.createdAt)}
                    </span>
                    <span>
                      {item.sentAt
                        ? `Gửi gần nhất: ${formatDateTime(item.sentAt)}`
                        : 'Chưa phát hành'}
                      {item.updatedByName ? ` • Sửa bởi ${item.updatedByName}` : ''}
                    </span>
                  </div>
                </div>
              ))}
            </div>
          )}
        </>
      )}

      {/* Modal chỉnh sửa một thông báo bất kỳ trong hệ thống */}
      {editingNotifItem && (
        <div
          className="notif-modal-backdrop"
          onClick={() => !savingNotifItem && setEditingNotifItem(null)}
        >
          <div className="notif-modal" onClick={e => e.stopPropagation()}>
            <div className="notif-modal-header">
              <h3>Chỉnh sửa thông báo đã gửi</h3>
              <button
                type="button"
                className="notif-modal-close"
                onClick={() => !savingNotifItem && setEditingNotifItem(null)}
              >
                <X size={18} />
              </button>
            </div>
            <div className="notif-modal-body">
              <div className="notif-info-banner">
                <strong>Người nhận:</strong> {editingNotifItem.recipientName}{' '}
                {editingNotifItem.recipientRole ? `(${editingNotifItem.recipientRole})` : ''} •{' '}
                <strong>Loại:</strong> {editingNotifItem.typeDisplayName}
              </div>
              <div className="notif-field">
                <label>Tiêu đề thông báo *</label>
                <input
                  type="text"
                  maxLength={200}
                  value={editItemTitle}
                  onChange={e => setEditItemTitle(e.target.value)}
                />
              </div>
              <div className="notif-field">
                <label>Nội dung thông báo *</label>
                <textarea
                  maxLength={4000}
                  value={editItemBody}
                  onChange={e => setEditItemBody(e.target.value)}
                />
              </div>
            </div>
            <div className="notif-modal-footer">
              <button
                type="button"
                className="notif-btn notif-btn-secondary"
                disabled={savingNotifItem}
                onClick={() => setEditingNotifItem(null)}
              >
                Hủy
              </button>
              <button
                type="button"
                className="notif-btn notif-btn-primary"
                disabled={savingNotifItem}
                onClick={() => void handleSaveNotifItem()}
              >
                {savingNotifItem ? 'Đang lưu...' : 'Lưu chỉnh sửa'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal tạo / chỉnh sửa thông báo chung */}
      {isAnnouncementModalOpen && (
        <div
          className="notif-modal-backdrop"
          onClick={() => !savingAnnouncement && setIsAnnouncementModalOpen(false)}
        >
          <div className="notif-modal" onClick={e => e.stopPropagation()}>
            <div className="notif-modal-header">
              <h3>
                {editingAnnouncement ? 'Chỉnh sửa thông báo chung' : 'Tạo thông báo chung mới'}
              </h3>
              <button
                type="button"
                className="notif-modal-close"
                onClick={() => !savingAnnouncement && setIsAnnouncementModalOpen(false)}
              >
                <X size={18} />
              </button>
            </div>
            <div className="notif-modal-body">
              {editingAnnouncement?.status === 'SENT' && (
                <div className="notif-info-banner">
                  Thông báo này đã được phát hành. Khi lưu chỉnh sửa, hệ thống sẽ{' '}
                  <strong>tự động cập nhật tiêu đề &amp; nội dung mới</strong> trong hộp thông báo của tất cả người nhận trên Web và App Mobile.
                </div>
              )}

              <div className="notif-field">
                <label>Tiêu đề thông báo *</label>
                <input
                  type="text"
                  maxLength={200}
                  placeholder="VD: Thông báo lịch bảo trì hệ thống / Lịch nghỉ lễ..."
                  value={formTitle}
                  onChange={e => setFormTitle(e.target.value)}
                />
              </div>

              <div className="notif-field">
                <label>Nội dung chi tiết *</label>
                <textarea
                  maxLength={4000}
                  placeholder="Nhập nội dung thông báo gửi tới khách hàng hoặc nhân viên..."
                  value={formBody}
                  onChange={e => setFormBody(e.target.value)}
                />
              </div>

              <div className="notif-field">
                <label>Đối tượng nhận thông báo</label>
                <select
                  value={formAudience}
                  onChange={e => setFormAudience(e.target.value as SystemAnnouncementAudience)}
                >
                  <option value="ALL">Toàn hệ thống (Nhân viên &amp; Khách hàng)</option>
                  <option value="CUSTOMERS">Tất cả Khách hàng</option>
                  <option value="STAFF">Tất cả Nhân viên nội bộ</option>
                  <option value="ROLES">Chọn theo vai trò cụ thể</option>
                </select>
              </div>

              {formAudience === 'ROLES' && (
                <div className="notif-field">
                  <label>Chọn vai trò nhận *</label>
                  <div className="notif-role-grid">
                    {ROLE_OPTIONS.map(r => (
                      <label key={r.value} className="notif-role-chip">
                        <input
                          type="checkbox"
                          checked={formRoles.includes(r.value)}
                          onChange={() => toggleRoleSelection(r.value)}
                        />
                        {r.label}
                      </label>
                    ))}
                  </div>
                </div>
              )}

              <label className="notif-toggle-label">
                <input
                  type="checkbox"
                  checked={formPushEnabled}
                  onChange={e => setFormPushEnabled(e.target.checked)}
                />
                Gửi kèm thông báo đẩy (Push FCM) tới điện thoại người nhận
              </label>
            </div>
            <div className="notif-modal-footer">
              <button
                type="button"
                className="notif-btn notif-btn-secondary"
                disabled={savingAnnouncement}
                onClick={() => setIsAnnouncementModalOpen(false)}
              >
                Hủy
              </button>
              {editingAnnouncement?.status === 'SENT' ? (
                <button
                  type="button"
                  className="notif-btn notif-btn-primary"
                  disabled={savingAnnouncement}
                  onClick={() => void handleSaveAnnouncement(false)}
                >
                  <Edit2 size={14} />
                  {savingAnnouncement ? 'Đang lưu...' : 'Lưu & đồng bộ nội dung'}
                </button>
              ) : (
                <>
                  <button
                    type="button"
                    className="notif-btn notif-btn-secondary"
                    disabled={savingAnnouncement}
                    onClick={() => void handleSaveAnnouncement(false)}
                  >
                    Lưu nháp
                  </button>
                  <button
                    type="button"
                    className="notif-btn notif-btn-primary"
                    disabled={savingAnnouncement}
                    onClick={() => void handleSaveAnnouncement(true)}
                  >
                    <Send size={14} />
                    {savingAnnouncement ? 'Đang gửi...' : 'Phát hành ngay'}
                  </button>
                </>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Modal chỉnh sửa mẫu thông báo tự động */}
      {editingTemplate && (
        <div
          className="notif-modal-backdrop"
          onClick={() => !savingTemplate && setEditingTemplate(null)}
        >
          <div className="notif-modal" onClick={e => e.stopPropagation()}>
            <div className="notif-modal-header">
              <h3>Chỉnh sửa mẫu thông báo hệ thống</h3>
              <button
                type="button"
                className="notif-modal-close"
                onClick={() => !savingTemplate && setEditingTemplate(null)}
              >
                <X size={18} />
              </button>
            </div>
            <div className="notif-modal-body">
              <div className="notif-info-banner">
                <strong>Mã sự kiện:</strong> <code>{editingTemplate.type}</code>
                <br />
                <strong>Nội dung gốc mặc định:</strong> {editingTemplate.sampleTitle} —{' '}
                {editingTemplate.sampleBody}
              </div>

              <div className="notif-field">
                <label>Tên hiển thị</label>
                <input
                  type="text"
                  maxLength={150}
                  value={tplDisplayName}
                  onChange={e => setTplDisplayName(e.target.value)}
                />
              </div>

              <div className="notif-field">
                <label>Mô tả</label>
                <input
                  type="text"
                  maxLength={500}
                  value={tplDescription}
                  onChange={e => setTplDescription(e.target.value)}
                />
              </div>

              <div className="notif-field">
                <label>Biến hỗ trợ (nhấn để chèn vào nội dung)</label>
                <div className="notif-var-chips">
                  {['{{title}}', '{{body}}', '{{refId}}', '{{refType}}'].map(token => (
                    <button
                      key={token}
                      type="button"
                      className="notif-var-chip"
                      onClick={() => setTplBody(prev => `${prev}${prev ? ' ' : ''}${token}`)}
                    >
                      {token}
                    </button>
                  ))}
                </div>
              </div>

              <div className="notif-field">
                <label>Mẫu tiêu đề *</label>
                <input
                  type="text"
                  maxLength={200}
                  value={tplTitle}
                  onChange={e => setTplTitle(e.target.value)}
                />
              </div>

              <div className="notif-field">
                <label>Mẫu nội dung *</label>
                <textarea
                  maxLength={2000}
                  value={tplBody}
                  onChange={e => setTplBody(e.target.value)}
                />
              </div>

              <div className="notif-template-toggles">
                <label className="notif-toggle-label">
                  <input
                    type="checkbox"
                    checked={tplEnabled}
                    onChange={e => setTplEnabled(e.target.checked)}
                  />
                  Cho phép gửi loại thông báo này
                </label>
                <label className="notif-toggle-label">
                  <input
                    type="checkbox"
                    checked={tplPushEnabled}
                    disabled={!tplEnabled}
                    onChange={e => setTplPushEnabled(e.target.checked)}
                  />
                  Gửi kèm Push FCM
                </label>
              </div>

              <div className="notif-template-preview-box">
                <strong style={{ fontSize: 11.5, textTransform: 'uppercase' }}>
                  Xem trước thực tế sau khi áp dụng:
                </strong>
                <div>
                  <strong>Tiêu đề:</strong>{' '}
                  {renderSamplePreview(
                    tplTitle,
                    editingTemplate.sampleTitle,
                    editingTemplate.sampleBody
                  )}
                </div>
                <div>
                  <strong>Nội dung:</strong>{' '}
                  {renderSamplePreview(
                    tplBody,
                    editingTemplate.sampleTitle,
                    editingTemplate.sampleBody
                  )}
                </div>
              </div>
            </div>
            <div className="notif-modal-footer">
              <button
                type="button"
                className="notif-btn notif-btn-secondary"
                disabled={savingTemplate}
                onClick={() => void handleResetTemplate(editingTemplate)}
              >
                <RotateCcw size={14} />
                Khôi phục mặc định
              </button>
              <button
                type="button"
                className="notif-btn notif-btn-secondary"
                disabled={savingTemplate}
                onClick={() => setEditingTemplate(null)}
              >
                Hủy
              </button>
              <button
                type="button"
                className="notif-btn notif-btn-primary"
                disabled={savingTemplate}
                onClick={() => void handleSaveTemplate()}
              >
                {savingTemplate ? 'Đang lưu...' : 'Lưu mẫu thông báo'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
