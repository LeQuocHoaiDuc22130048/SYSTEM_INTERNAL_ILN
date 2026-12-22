import { usePermissionCheck } from '../utils/permissionContext';
import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  Search, Shield, ShieldCheck, UserCheck, UserPlus, RefreshCw, ChevronLeft, ChevronRight,
  Users, User, Lock, KeyRound, Key, Copy, RotateCcw, Sliders, X,
} from '@/components/icons';
import { PermissionModal } from './PermissionModal';
import { BulkPermissionModal, type BulkPermissionMode, type BulkTargetUser } from './BulkPermissionModal';
import { RolePermissionMatrixCard, type RolePermissionMatrixData } from './RolePermissionMatrixCard';
import { ResetPasswordModal } from './ResetPasswordModal';
import { CreateSystemAccountModal } from './CreateSystemAccountModal';
import { canCreateSystemAccount } from '../utils/systemAccountUtils';
import type { UserInfo } from '../mockData';
import {
  INTERNAL_ROLE_LABELS, ROLE_LABELS, ROLE_COLORS, PERMISSION_LABELS, ROLE_DEFAULT_PERMISSIONS,
  getRoleLabel, hasPermission,
} from '../utils/permissions';
import { getAuthHeaders, getJsonAuthHeaders } from '../utils/auth';
import './AccountsTab.css';

interface AccountsTabProps {
  showToast: (message: string) => void;
  currentUser: UserInfo | null;
}

interface UserRecord {
  id: string;
  username: string;
  fullName: string;
  role: string;
  status: string;
  department?: string;
  employeeCode?: string;
  phone?: string;
  avatarUrl?: string;
}

interface PageData {
  content: UserRecord[];
  totalElements: number;
  totalPages: number;
  number: number;
  size: number;
}

const STATUS_LABELS: Record<string, string> = {
  ACTIVE: 'Hoạt động',
  PENDING_APPROVAL: 'Chờ duyệt',
  SUSPENDED: 'Đã khóa',
  REGISTERED: 'Đã đăng ký',
  DELETED: 'Đã xóa',
};

const STATUS_CLASS: Record<string, string> = {
  ACTIVE: 'active',
  PENDING_APPROVAL: 'pending',
  SUSPENDED: 'suspended',
  REGISTERED: 'registered',
  DELETED: 'deleted',
};

function avatarColor(role: string): string {
  return ROLE_COLORS[role?.toUpperCase()] ?? '#6b7280';
}

const PAGE_SIZE = 15;

export const AccountsTab: React.FC<AccountsTabProps> = ({ showToast, currentUser }) => {
  const canAction = usePermissionCheck();
  const [activeView, setActiveView] = useState<'accounts' | 'roles'>('accounts');
  const [keyword, setKeyword] = useState('');
  const [roleFilter, setRoleFilter] = useState('');
  const [page, setPage] = useState(0);
  const [pageData, setPageData] = useState<PageData | null>(null);
  const [loading, setLoading] = useState(false);
  const [selectingFiltered, setSelectingFiltered] = useState(false);
  const [updatingId, setUpdatingId] = useState<string | null>(null);

  // Role Matrix & Catalog state (from live DB)
  const [roleMatrix, setRoleMatrix] = useState<RolePermissionMatrixData | null>(null);
  const [loadingMatrix, setLoadingMatrix] = useState(false);

  // Bulk selection state (persists across pages/filters!)
  const [selectedUsersMap, setSelectedUsersMap] = useState<Record<string, BulkTargetUser>>({});
  const [bulkModalMode, setBulkModalMode] = useState<BulkPermissionMode | null>(null);
  const [allSourceUsers, setAllSourceUsers] = useState<BulkTargetUser[]>([]);

  const isSuperAdmin = currentUser?.role?.toUpperCase() === 'SUPER_ADMIN';
  const canCreateAccount = canCreateSystemAccount(currentUser?.role) || canAction('ACCOUNT_CREATE');
  const canManagePermissions = hasPermission(currentUser, 'PERMISSION_VIEW');
  const canUpdatePermissions = canAction('PERMISSION_UPDATE');
  const canResetPermissions = canAction('PERMISSION_RESET');
  const canBulkPermissions = canManagePermissions && (canUpdatePermissions || canResetPermissions);
  const canManageSecurity = hasPermission(currentUser, 'EMPLOYEE_STATUS_UPDATE');

  // Modal state
  const [permModalUser, setPermModalUser] = useState<{ id: string; fullName: string; role: string } | null>(null);
  const [resetPwdUser, setResetPwdUser] = useState<UserRecord | null>(null);
  const [isCreateModalOpen, setIsCreateModalOpen] = useState(false);

  const fetchUsers = useCallback(async (kw: string, role: string, pg: number) => {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        keyword: kw,
        page: String(pg),
        size: String(PAGE_SIZE),
        sort: 'createdAt,desc',
      });
      if (role) {
        params.set('role', role);
      }
      const res = await fetch(`/api/v1/auth/users?${params}`, {
        headers: getAuthHeaders(),
      });
      if (!res.ok) throw new Error(`Lỗi ${res.status}`);
      const result = await res.json();
      if (result?.data) {
        setPageData(result.data);
      }
    } catch (e: any) {
      showToast(`Không thể tải danh sách user: ${e.message}`);
    } finally {
      setLoading(false);
    }
  }, [showToast]);

  const fetchRoleMatrix = useCallback(async () => {
    if (!canManagePermissions) return;
    setLoadingMatrix(true);
    try {
      const res = await fetch('/api/v1/auth/roles/permissions', {
        headers: getAuthHeaders(),
      });
      if (!res.ok) throw new Error(`Lỗi ${res.status}`);
      const result = await res.json();
      if (result?.data) {
        setRoleMatrix(result.data);
      }
    } catch (e: any) {
      showToast(`Không thể tải ma trận quyền theo vai trò: ${e.message}`);
    } finally {
      setLoadingMatrix(false);
    }
  }, [canManagePermissions, showToast]);

  const fetchAllCandidateSources = useCallback(async () => {
    if (!canBulkPermissions) return;
    try {
      const res = await fetch('/api/v1/auth/users?page=0&size=200&sort=fullName,asc', {
        headers: getAuthHeaders(),
      });
      if (!res.ok) return;
      const result = await res.json();
      const list: UserRecord[] = result?.data?.content ?? [];
      setAllSourceUsers(
        list.map(u => ({
          id: u.id,
          username: u.username,
          fullName: u.fullName || u.username,
          role: u.role,
        })),
      );
    } catch {
      // Ignore background fetch error; modal falls back to currently loaded page users
    }
  }, [canBulkPermissions]);

  useEffect(() => {
    fetchRoleMatrix();
  }, [fetchRoleMatrix]);

  useEffect(() => {
    const timer = setTimeout(() => {
      setPage(0);
      fetchUsers(keyword, roleFilter, 0);
    }, 250);
    return () => clearTimeout(timer);
  }, [keyword, roleFilter, fetchUsers]);

  useEffect(() => {
    fetchUsers(keyword, roleFilter, page);
  }, [page]); // eslint-disable-line

  const isBulkSelectable = useCallback(
    (user: UserRecord): boolean => {
      const roleKey = user.role?.toUpperCase();
      if (user.username === currentUser?.username) return false;
      if (roleKey === 'SUPER_ADMIN' || roleKey === 'CUSTOMER') return false;
      return true;
    },
    [currentUser?.username],
  );

  const displayUsers = pageData?.content ?? [];

  const selectablePageUsers = useMemo(
    () => displayUsers.filter(isBulkSelectable),
    [displayUsers, isBulkSelectable],
  );

  const selectedUsers = useMemo(
    () => Object.values(selectedUsersMap),
    [selectedUsersMap],
  );

  const isAllPageSelected =
    selectablePageUsers.length > 0 &&
    selectablePageUsers.every(u => Boolean(selectedUsersMap[u.id]));

  const toggleSelectUser = (user: UserRecord) => {
    if (!isBulkSelectable(user)) return;
    setSelectedUsersMap(prev => {
      const next = { ...prev };
      if (next[user.id]) {
        delete next[user.id];
      } else {
        next[user.id] = {
          id: user.id,
          username: user.username,
          fullName: user.fullName || user.username,
          role: user.role,
        };
      }
      return next;
    });
  };

  const toggleSelectPage = () => {
    if (selectablePageUsers.length === 0) return;
    setSelectedUsersMap(prev => {
      const next = { ...prev };
      if (isAllPageSelected) {
        selectablePageUsers.forEach(u => {
          delete next[u.id];
        });
      } else {
        selectablePageUsers.forEach(u => {
          next[u.id] = {
            id: u.id,
            username: u.username,
            fullName: u.fullName || u.username,
            role: u.role,
          };
        });
      }
      return next;
    });
  };

  const handleSelectAllMatchingFilter = async () => {
    setSelectingFiltered(true);
    try {
      const params = new URLSearchParams({
        keyword,
        page: '0',
        size: '200',
        sort: 'createdAt,desc',
      });
      if (roleFilter) {
        params.set('role', roleFilter);
      }
      const res = await fetch(`/api/v1/auth/users?${params}`, {
        headers: getAuthHeaders(),
      });
      if (!res.ok) throw new Error(`Lỗi ${res.status}`);
      const result = await res.json();
      const matched: UserRecord[] = result?.data?.content ?? [];
      const eligible = matched.filter(isBulkSelectable);
      if (eligible.length === 0) {
        showToast('Không có tài khoản hợp lệ nào trong bộ lọc hiện tại để chọn');
        return;
      }
      setSelectedUsersMap(prev => {
        const next = { ...prev };
        eligible.forEach(u => {
          next[u.id] = {
            id: u.id,
            username: u.username,
            fullName: u.fullName || u.username,
            role: u.role,
          };
        });
        return next;
      });
      const roleDesc = roleFilter ? ` vai trò ${getRoleLabel(roleFilter)}` : '';
      showToast(`Đã chọn ${eligible.length} tài khoản${roleDesc}`);
    } catch (e: any) {
      showToast(`Không thể chọn hàng loạt: ${e.message}`);
    } finally {
      setSelectingFiltered(false);
    }
  };

  const openBulkModal = (mode: BulkPermissionMode) => {
    if (selectedUsers.length === 0) {
      showToast('Vui lòng tích chọn ít nhất 1 tài khoản trước');
      return;
    }
    if (!roleMatrix) {
      fetchRoleMatrix();
    }
    if (allSourceUsers.length === 0) {
      fetchAllCandidateSources();
    }
    setBulkModalMode(mode);
  };

  const handleUpdateRole = async (userId: string, newRole: string) => {
    if (!isSuperAdmin) return;
    setUpdatingId(userId);
    try {
      const res = await fetch(`/api/v1/auth/users/${userId}/role`, {
        method: 'PATCH',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ role: newRole }),
      });
      if (!res.ok) {
        const err = await res.json();
        throw new Error(err.message || `Lỗi ${res.status}`);
      }
      showToast(`Đã đổi quyền thành ${getRoleLabel(newRole)}`);
      fetchUsers(keyword, roleFilter, page);
      fetchRoleMatrix();
    } catch (e: any) {
      showToast(`Lỗi đổi quyền: ${e.message}`);
    } finally {
      setUpdatingId(null);
    }
  };

  const handleToggleStatus = async (user: UserRecord) => {
    const action = user.status === 'ACTIVE' ? 'SUSPEND' : 'ACTIVATE';
    const label = action === 'SUSPEND' ? 'khóa' : 'kích hoạt';
    setUpdatingId(user.id);
    try {
      const res = await fetch(`/api/v1/auth/users/${user.id}/status`, {
        method: 'PATCH',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ action }),
      });
      if (!res.ok) {
        const err = await res.json();
        throw new Error(err.message || `Lỗi ${res.status}`);
      }
      showToast(`Đã ${label} tài khoản ${user.fullName}`);
      fetchUsers(keyword, roleFilter, page);
    } catch (e: any) {
      showToast(`Lỗi: ${e.message}`);
    } finally {
      setUpdatingId(null);
    }
  };

  // Dynamic role permissions from DB matrix (fallback to static map before loaded)
  const liveRolePermsMap = useMemo(() => {
    const map: Record<string, string[]> = {};
    if (roleMatrix) {
      roleMatrix.roles.forEach(r => {
        map[r.code] = r.permissionCodes;
      });
    }
    return map;
  }, [roleMatrix]);

  // Count stats (ưu tiên số liệu tổng từ DB matrix thay vì chỉ trang hiện tại)
  const totalUsers = pageData?.totalElements ?? 0;
  const roleStats: Record<string, number> = useMemo(() => {
    const stats: Record<string, number> = {};
    if (roleMatrix) {
      roleMatrix.roles.forEach(r => {
        stats[r.code] = r.userCount;
      });
      return stats;
    }
    displayUsers.forEach(u => {
      stats[u.role] = (stats[u.role] ?? 0) + 1;
    });
    return stats;
  }, [roleMatrix, displayUsers]);

  const catalogForBulk = useMemo(() => {
    if (roleMatrix?.permissions?.length) {
      return roleMatrix.permissions;
    }
    return Object.entries(PERMISSION_LABELS).map(([code, name]) => ({
      code,
      name,
      module: 'SYSTEM',
      description: name,
    }));
  }, [roleMatrix]);

  const candidateSources = useMemo(() => {
    if (allSourceUsers.length > 0) return allSourceUsers;
    return displayUsers.map(u => ({
      id: u.id,
      username: u.username,
      fullName: u.fullName || u.username,
      role: u.role,
    }));
  }, [allSourceUsers, displayUsers]);

  return (
    <div className="accounts-tab">
      {/* View Switcher */}
      {canManagePermissions && (
        <div className="accounts-view-switcher" role="tablist" aria-label="Chế độ quản lý phân quyền">
          <button
            type="button"
            role="tab"
            aria-selected={activeView === 'accounts'}
            className={`accounts-view-tab ${activeView === 'accounts' ? 'active' : ''}`}
            onClick={() => setActiveView('accounts')}
            id="accounts-view-tab-list"
          >
            <Users size={15} />
            <span>Tài khoản &amp; Phân quyền hàng loạt</span>
            {selectedUsers.length > 0 && (
              <span className="accounts-view-badge">{selectedUsers.length} đã chọn</span>
            )}
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeView === 'roles'}
            className={`accounts-view-tab ${activeView === 'roles' ? 'active' : ''}`}
            onClick={() => setActiveView('roles')}
            id="accounts-view-tab-roles"
          >
            <ShieldCheck size={15} />
            <span>Quyền mặc định theo Vai trò</span>
            {isSuperAdmin && (
              <span className="accounts-view-badge secondary">Sửa nhanh theo nhóm</span>
            )}
          </button>
        </div>
      )}

      {activeView === 'roles' && canManagePermissions ? (
        <RolePermissionMatrixCard
          matrix={roleMatrix}
          loading={loadingMatrix}
          isSuperAdmin={isSuperAdmin}
          onMatrixUpdated={updated => setRoleMatrix(updated)}
          showToast={showToast}
        />
      ) : (
        <>
          {/* Header */}
          <div className="accounts-header">
            <div className="accounts-search-box">
              <Search size={16} style={{ color: 'var(--text-muted, #6b7280)', flexShrink: 0 }} />
              <input
                type="text"
                placeholder="Tìm theo tên, tài khoản hoặc mã nhân viên..."
                value={keyword}
                onChange={e => setKeyword(e.target.value)}
                id="accounts-search-input"
              />
            </div>
            <select
              className="accounts-filter-select"
              value={roleFilter}
              onChange={e => setRoleFilter(e.target.value)}
              id="accounts-role-filter"
            >
              <option value="">Tất cả Role</option>
              {Object.entries(INTERNAL_ROLE_LABELS).map(([key, label]) => (
                <option key={key} value={key}>{label}</option>
              ))}
            </select>
            {canBulkPermissions && (
              <button
                type="button"
                className="accounts-select-filter-btn"
                onClick={handleSelectAllMatchingFilter}
                disabled={selectingFiltered || loading}
                title="Chọn tất cả tài khoản khớp bộ lọc / Role đang chọn để phân quyền hàng loạt"
                id="accounts-select-filtered-btn"
              >
                <Users size={14} />
                <span>
                  {selectingFiltered
                    ? 'Đang chọn...'
                    : roleFilter
                      ? `Chọn tất cả ${getRoleLabel(roleFilter)}`
                      : 'Chọn tất cả theo bộ lọc'}
                </span>
              </button>
            )}
            <button
              className="btn-icon-sm"
              onClick={() => {
                fetchUsers(keyword, roleFilter, page);
                fetchRoleMatrix();
              }}
              title="Làm mới danh sách"
              id="accounts-refresh-btn"
            >
              <RefreshCw size={15} />
            </button>
            {canCreateAccount && (
              <button
                type="button"
                className="accounts-create-btn"
                onClick={() => setIsCreateModalOpen(true)}
                id="accounts-create-btn"
              >
                <UserPlus size={15} />
                <span>Tạo tài khoản</span>
              </button>
            )}
          </div>

          {/* Stats */}
          <div className="accounts-stats-row">
            <button
              type="button"
              className={`accounts-stat-card clickable ${roleFilter === '' ? 'active-filter' : ''}`}
              onClick={() => setRoleFilter('')}
            >
              <span className="stat-value">{totalUsers}</span>
              <span className="stat-label">Tổng tài khoản</span>
            </button>
            {['SUPER_ADMIN', 'ADMIN', 'MANAGER', 'TECHNICIAN', 'WAREHOUSE', 'EMPLOYEE'].map(role => (
              <button
                type="button"
                key={role}
                className={`accounts-stat-card clickable ${roleFilter === role ? 'active-filter' : ''}`}
                style={{ borderLeftColor: ROLE_COLORS[role], borderLeftWidth: 3 }}
                onClick={() => setRoleFilter(prev => (prev === role ? '' : role))}
                title={`Lọc nhanh theo vai trò ${ROLE_LABELS[role]}`}
              >
                <span className="stat-value" style={{ color: ROLE_COLORS[role] }}>
                  {roleStats[role] ?? '—'}
                </span>
                <span className="stat-label">{ROLE_LABELS[role]}</span>
              </button>
            ))}
          </div>

          {/* Bulk Action Bar */}
          {canBulkPermissions && selectedUsers.length > 0 && (
            <div className="accounts-bulk-bar" id="accounts-bulk-bar">
              <div className="accounts-bulk-bar-left">
                <span className="accounts-bulk-count">
                  Đã chọn <strong>{selectedUsers.length}</strong> tài khoản
                </span>
                <button
                  type="button"
                  className="accounts-bulk-clear-btn"
                  onClick={() => setSelectedUsersMap({})}
                  id="accounts-bulk-clear-btn"
                >
                  <X size={13} />
                  Bỏ chọn
                </button>
              </div>
              <div className="accounts-bulk-bar-actions">
                {canUpdatePermissions && (
                  <button
                    type="button"
                    className="accounts-bulk-btn primary"
                    onClick={() => openBulkModal('OVERRIDE')}
                    id="accounts-bulk-override-btn"
                  >
                    <Sliders size={14} />
                    <span>Phân quyền hàng loạt</span>
                  </button>
                )}
                {canUpdatePermissions && (
                  <button
                    type="button"
                    className="accounts-bulk-btn secondary"
                    onClick={() => openBulkModal('COPY_FROM_USER')}
                    id="accounts-bulk-copy-btn"
                  >
                    <Copy size={14} />
                    <span>Sao chép từ mẫu</span>
                  </button>
                )}
                {canResetPermissions && (
                  <button
                    type="button"
                    className="accounts-bulk-btn danger"
                    onClick={() => openBulkModal('RESET_ALL')}
                    id="accounts-bulk-reset-btn"
                  >
                    <RotateCcw size={14} />
                    <span>Reset mặc định Role</span>
                  </button>
                )}
              </div>
            </div>
          )}

          {/* Table */}
          <div className="accounts-table-wrapper">
            <table className="accounts-table">
              <thead>
                <tr>
                  {canBulkPermissions && (
                    <th className="accounts-checkbox-col">
                      <input
                        type="checkbox"
                        checked={isAllPageSelected}
                        onChange={toggleSelectPage}
                        disabled={selectablePageUsers.length === 0}
                        title="Chọn tất cả tài khoản hợp lệ trên trang này"
                        aria-label="Chọn tất cả tài khoản trên trang này"
                        id="accounts-select-all-page"
                      />
                    </th>
                  )}
                  <th>Người dùng</th>
                  <th>Phòng ban</th>
                  <th>Role</th>
                  <th>Trạng thái</th>
                  <th>Permissions mặc định Role</th>
                  <th>Hành động</th>
                </tr>
              </thead>
              <tbody>
                {loading ? (
                  <tr>
                    <td colSpan={canBulkPermissions ? 7 : 6}>
                      <div className="accounts-loading">
                        <div className="accounts-spinner" />
                        <span>Đang tải danh sách...</span>
                      </div>
                    </td>
                  </tr>
                ) : displayUsers.length === 0 ? (
                  <tr>
                    <td colSpan={canBulkPermissions ? 7 : 6}>
                      <div className="accounts-empty">
                        <Users size={40} style={{ opacity: 0.3, marginBottom: '0.75rem' }} />
                        <p>Không tìm thấy tài khoản nào</p>
                      </div>
                    </td>
                  </tr>
                ) : (
                  displayUsers.map(user => {
                    const isMe = user.username === currentUser?.username;
                    const isBusy = updatingId === user.id;
                    const roleKey = user.role?.toUpperCase();
                    const perms = liveRolePermsMap[roleKey] ?? ROLE_DEFAULT_PERMISSIONS[roleKey] ?? [];
                    const showPerms = perms.slice(0, 4);
                    const extraCount = perms.length - showPerms.length;
                    const selectable = isBulkSelectable(user);
                    const isSelected = Boolean(selectedUsersMap[user.id]);

                    return (
                      <tr key={user.id} className={isSelected ? 'row-selected' : undefined}>
                        {canBulkPermissions && (
                          <td className="accounts-checkbox-col">
                            <input
                              type="checkbox"
                              checked={isSelected}
                              disabled={!selectable}
                              onChange={() => toggleSelectUser(user)}
                              title={
                                selectable
                                  ? `Chọn ${user.fullName || user.username} để phân quyền hàng loạt`
                                  : isMe
                                    ? 'Không thể tự phân quyền bản thân'
                                    : 'Tài khoản này không áp dụng phân quyền hàng loạt'
                              }
                              aria-label={`Chọn ${user.fullName || user.username}`}
                              id={`accounts-select-${user.id}`}
                            />
                          </td>
                        )}
                        {/* User */}
                        <td>
                          <div className="user-cell">
                            <div
                              className="user-avatar-sm"
                              style={{ background: avatarColor(user.role) }}
                            >
                              {user.avatarUrl ? (
                                <img
                                  src={user.avatarUrl}
                                  alt={user.fullName || user.username}
                                  className="user-avatar-img-sm"
                                  onError={(e) => {
                                    e.currentTarget.style.display = 'none';
                                  }}
                                />
                              ) : null}
                              <span>{(user.fullName || user.username).charAt(0).toUpperCase()}</span>
                            </div>
                            <div className="user-cell-info">
                              <span className="user-cell-name" title={user.fullName}>
                                {user.fullName || user.username}
                                {isMe && (
                                  <span style={{ fontSize: '0.7rem', color: 'var(--color-primary, #25437a)', marginLeft: 6 }}>(bạn)</span>
                                )}
                              </span>
                              <span className="user-cell-username">@{user.username}</span>
                            </div>
                          </div>
                        </td>

                        {/* Department */}
                        <td>
                          <span className="dept-text">{user.department || '—'}</span>
                        </td>

                        {/* Role */}
                        <td>
                          <span
                            className="role-badge"
                            style={{
                              color: ROLE_COLORS[roleKey] ?? '#64748b',
                              borderColor: `${ROLE_COLORS[roleKey] ?? '#64748b'}40`,
                              background: `${ROLE_COLORS[roleKey] ?? '#64748b'}15`,
                            }}
                          >
                            <Shield size={11} />
                            {getRoleLabel(user.role)}
                          </span>
                        </td>

                        {/* Status */}
                        <td>
                          <span className={`status-badge ${STATUS_CLASS[user.status] ?? ''}`}>
                            {STATUS_LABELS[user.status] ?? user.status}
                          </span>
                        </td>

                        {/* Permissions */}
                        <td>
                          <div className="permissions-mini" title="Quyền mặc định theo vai trò; xem quyền hiệu lực trong Phân quyền chi tiết">
                            {showPerms.map(p => (
                              <span key={p} className="perm-chip" title={PERMISSION_LABELS[p] ?? p}>
                                {PERMISSION_LABELS[p]?.replace('Quản lý ', '').replace('Xem ', '') ?? p}
                              </span>
                            ))}
                            {extraCount > 0 && (
                              <span className="perm-chip-more">+{extraCount} khác</span>
                            )}
                          </div>
                        </td>

                        {/* Actions */}
                        <td>
                          <div className="accounts-actions">
                            {/* Đổi role — chỉ SUPER_ADMIN, không áp dụng cho tài khoản CUSTOMER */}
                            {isSuperAdmin && !isMe && roleKey !== 'CUSTOMER' && (
                              <select
                                className="accounts-role-select"
                                value={user.role}
                                disabled={isBusy}
                                onChange={e => handleUpdateRole(user.id, e.target.value)}
                                id={`role-select-${user.id}`}
                                title="Thay đổi role"
                              >
                                {Object.entries(INTERNAL_ROLE_LABELS).map(([key, label]) => (
                                  <option key={key} value={key}>{label}</option>
                                ))}
                              </select>
                            )}

                            {/* Đổi mật khẩu nhân viên — chỉ SUPER_ADMIN */}
                            {isSuperAdmin && !isMe && (
                              <button
                                className="btn-icon-sm"
                                onClick={() => setResetPwdUser(user)}
                                disabled={isBusy}
                                title="Đổi mật khẩu nhân viên"
                                id={`btn-reset-pwd-${user.id}`}
                                style={{ color: '#d97706' }}
                              >
                                <Key size={14} />
                              </button>
                            )}

                            {/* Phân quyền chi tiết — ADMIN+, không áp dụng cho tài khoản CUSTOMER */}
                            {canManagePermissions && !isMe && roleKey !== 'CUSTOMER' && (
                              canAction('PERMISSION_VIEW') && (
                                <button
                                  className="btn-icon-sm"
                                  onClick={() => setPermModalUser({ id: user.id, fullName: user.fullName || user.username, role: user.role })}
                                  disabled={isBusy}
                                  title="Phân quyền chi tiết"
                                  id={`btn-perms-${user.id}`}
                                  style={{ color: 'var(--color-primary, #25437a)' }}
                                >
                                  <KeyRound size={14} />
                                </button>
                              )
                            )}

                            {/* Suspend / Activate — ADMIN+ */}
                            {canManageSecurity && !isMe && user.role !== 'SUPER_ADMIN' && user.status !== 'PENDING_APPROVAL' && (
                              user.status === 'ACTIVE' ? (
                                canAction('EMPLOYEE_STATUS_UPDATE') && (
                                  <button
                                    className="btn-icon-sm danger"
                                    onClick={() => handleToggleStatus(user)}
                                    disabled={isBusy}
                                    title="Khóa tài khoản"
                                    id={`btn-suspend-${user.id}`}
                                  >
                                    <Lock size={14} />
                                  </button>
                                )
                              ) : user.status === 'SUSPENDED' ? (
                                canAction('EMPLOYEE_STATUS_UPDATE') && (
                                  <button
                                    className="btn-icon-sm success"
                                    onClick={() => handleToggleStatus(user)}
                                    disabled={isBusy}
                                    title="Kích hoạt tài khoản"
                                    id={`btn-activate-${user.id}`}
                                  >
                                    <UserCheck size={14} />
                                  </button>
                                )
                              ) : null
                            )}

                            {/* Self icon */}
                            {isMe && (
                              <span title="Tài khoản của bạn" style={{ color: 'var(--color-primary, #25437a)', opacity: 0.8 }}>
                                <User size={15} />
                              </span>
                            )}
                          </div>
                        </td>
                      </tr>
                    );
                  })
                )}
              </tbody>
            </table>

            {/* Pagination */}
            {pageData && pageData.totalPages > 1 && (
              <div className="accounts-pagination">
                <span className="accounts-pagination-info">
                  Hiển thị {pageData.number * pageData.size + 1}–{Math.min((pageData.number + 1) * pageData.size, pageData.totalElements)} / {pageData.totalElements} tài khoản
                </span>
                <div className="accounts-pagination-btns">
                  <button
                    className="accounts-page-btn"
                    onClick={() => setPage(p => p - 1)}
                    disabled={pageData.number === 0}
                    id="accounts-prev-page"
                  >
                    <ChevronLeft size={14} />
                  </button>
                  {Array.from({ length: pageData.totalPages }, (_, i) => i)
                    .filter(i => Math.abs(i - pageData.number) <= 2)
                    .map(i => (
                      <button
                        key={i}
                        className={`accounts-page-btn ${i === pageData.number ? 'active-page' : ''}`}
                        onClick={() => setPage(i)}
                        id={`accounts-page-${i}`}
                      >
                        {i + 1}
                      </button>
                    ))}
                  <button
                    className="accounts-page-btn"
                    onClick={() => setPage(p => p + 1)}
                    disabled={pageData.number >= pageData.totalPages - 1}
                    id="accounts-next-page"
                  >
                    <ChevronRight size={14} />
                  </button>
                </div>
              </div>
            )}
          </div>
        </>
      )}

      {/* Single User Permission Modal */}
      {permModalUser && (
        <PermissionModal
          userId={permModalUser.id}
          userName={permModalUser.fullName}
          userRole={permModalUser.role}
          onClose={() => setPermModalUser(null)}
          showToast={showToast}
          onOpenResetPassword={isSuperAdmin ? () => {
            const target = displayUsers.find(u => u.id === permModalUser.id);
            if (target) {
              setResetPwdUser(target);
            }
          } : undefined}
        />
      )}

      {/* Bulk Permission Modal */}
      {bulkModalMode && (
        <BulkPermissionModal
          selectedUsers={selectedUsers}
          allCandidateSources={candidateSources}
          catalog={catalogForBulk}
          initialMode={bulkModalMode}
          canUpdate={canUpdatePermissions}
          canReset={canResetPermissions}
          onClose={() => setBulkModalMode(null)}
          onSuccess={() => {
            setSelectedUsersMap({});
            fetchUsers(keyword, roleFilter, page);
          }}
          showToast={showToast}
        />
      )}

      {/* Reset Password Modal — SUPER_ADMIN */}
      {resetPwdUser && (
        <ResetPasswordModal
          user={resetPwdUser}
          onClose={() => setResetPwdUser(null)}
          onSuccess={() => fetchUsers(keyword, roleFilter, page)}
          showToast={showToast}
        />
      )}

      {/* Create System Account Modal — SUPER_ADMIN / ADMIN / ACCOUNT_CREATE */}
      {isCreateModalOpen && (
        <CreateSystemAccountModal
          actorRole={currentUser?.role}
          onClose={() => setIsCreateModalOpen(false)}
          onSuccess={() => {
            setPage(0);
            fetchUsers(keyword, roleFilter, 0);
            fetchRoleMatrix();
          }}
          showToast={showToast}
        />
      )}
    </div>
  );
};
