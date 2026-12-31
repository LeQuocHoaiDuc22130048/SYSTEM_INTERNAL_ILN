import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  Copy,
  MinusCircle,
  RotateCcw,
  Save,
  Search,
  Shield,
  Users,
  X,
  XCircle,
} from '@/components/icons';
import { AccessibleDialog } from './AccessibleDialog';
import { getAuthHeaders, getJsonAuthHeaders } from '../utils/auth';
import {
  getRoleLabel,
  PERMISSION_LABELS,
  PERMISSION_MODULE_LABELS,
  ROLE_COLORS,
} from '../utils/permissions';
import './PermissionModal.css';

export type BulkPermissionMode = 'OVERRIDE' | 'COPY_FROM_USER' | 'RESET_ALL';

export interface PermissionCatalogItem {
  code: string;
  name: string;
  module: string;
  description?: string;
}

export interface BulkTargetUser {
  id: string;
  username: string;
  fullName: string;
  role: string;
}

interface BulkPermissionModalProps {
  selectedUsers: BulkTargetUser[];
  allCandidateSources: BulkTargetUser[];
  catalog: PermissionCatalogItem[];
  initialMode?: BulkPermissionMode;
  canUpdate: boolean;
  canReset: boolean;
  onClose: () => void;
  onSuccess: () => void;
  showToast: (msg: string) => void;
}

type BulkOverrideChoice = 'unchanged' | 'grant' | 'deny' | 'inherited';

interface SourcePermissionPreviewItem {
  code: string;
  name: string;
  module: string;
  effectiveGranted: boolean;
}

// eslint-disable-next-line react-refresh/only-export-components
export function buildBulkOverridePayload(
  choices: Record<string, BulkOverrideChoice>,
): Record<string, boolean | null> {
  const payload: Record<string, boolean | null> = {};
  for (const [code, choice] of Object.entries(choices)) {
    if (choice === 'grant') payload[code] = true;
    else if (choice === 'deny') payload[code] = false;
    else if (choice === 'inherited') payload[code] = null;
  }
  return payload;
}

const GROUP_ACTIONS: ReadonlyArray<{
  state: BulkOverrideChoice;
  label: string;
  cls: string;
}> = [
  { state: 'unchanged', label: 'Giữ nguyên', cls: 'unchanged' },
  { state: 'grant', label: 'Cấp nhóm', cls: 'grant' },
  { state: 'deny', label: 'Thu hồi nhóm', cls: 'deny' },
  { state: 'inherited', label: 'Mặc định Role', cls: 'inherited' },
];

export const BulkPermissionModal: React.FC<BulkPermissionModalProps> = ({
  selectedUsers,
  allCandidateSources,
  catalog,
  initialMode = 'OVERRIDE',
  canUpdate,
  canReset,
  onClose,
  onSuccess,
  showToast,
}) => {
  const defaultMode: BulkPermissionMode =
    initialMode === 'RESET_ALL' && canReset
      ? 'RESET_ALL'
      : canUpdate
        ? initialMode
        : 'RESET_ALL';

  const [mode, setMode] = useState<BulkPermissionMode>(defaultMode);
  const [searchTerm, setSearchTerm] = useState('');
  const [choices, setChoices] = useState<Record<string, BulkOverrideChoice>>({});
  const [sourceUserId, setSourceUserId] = useState<string>('');
  const [sourcePreview, setSourcePreview] = useState<SourcePermissionPreviewItem[]>([]);
  const [loadingPreview, setLoadingPreview] = useState(false);
  const [saving, setSaving] = useState(false);

  const selectedIdSet = useMemo(() => new Set(selectedUsers.map(u => u.id)), [selectedUsers]);

  // Ưu tiên liệt kê tài khoản không nằm trong danh sách đích lên đầu khi chọn mẫu
  const sortedSources = useMemo(() => {
    return [...allCandidateSources]
      .filter(u => u.role?.toUpperCase() !== 'CUSTOMER')
      .sort((a, b) => {
        const aSelected = selectedIdSet.has(a.id) ? 1 : 0;
        const bSelected = selectedIdSet.has(b.id) ? 1 : 0;
        if (aSelected !== bSelected) return aSelected - bSelected;
        return (a.fullName || a.username).localeCompare(b.fullName || b.username, 'vi');
      });
  }, [allCandidateSources, selectedIdSet]);

  useEffect(() => {
    if (mode !== 'COPY_FROM_USER' || !sourceUserId) {
      setSourcePreview([]);
      return;
    }
    let cancelled = false;
    setLoadingPreview(true);
    fetch(`/api/v1/auth/users/${sourceUserId}/permissions`, {
      headers: getAuthHeaders(),
    })
      .then(async res => {
        if (!res.ok) throw new Error(`Lỗi ${res.status}`);
        const json = await res.json();
        if (!cancelled) {
          setSourcePreview(Array.isArray(json?.data) ? json.data : []);
        }
      })
      .catch(err => {
        if (!cancelled) {
          setSourcePreview([]);
          showToast(`Không tải được quyền của tài khoản mẫu: ${err.message}`);
        }
      })
      .finally(() => {
        if (!cancelled) setLoadingPreview(false);
      });
    return () => {
      cancelled = true;
    };
  }, [mode, sourceUserId, showToast]);

  const filteredCatalog = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    if (!q) return catalog;
    return catalog.filter(item => {
      const label = (PERMISSION_LABELS[item.code] ?? item.name ?? '').toLowerCase();
      const moduleLabel = (PERMISSION_MODULE_LABELS[item.module] ?? item.module ?? '').toLowerCase();
      return (
        item.code.toLowerCase().includes(q) ||
        label.includes(q) ||
        (item.description ?? '').toLowerCase().includes(q) ||
        moduleLabel.includes(q)
      );
    });
  }, [catalog, searchTerm]);

  const groupedCatalog = useMemo(() => {
    return filteredCatalog.reduce<Record<string, PermissionCatalogItem[]>>((acc, item) => {
      if (!acc[item.module]) acc[item.module] = [];
      acc[item.module].push(item);
      return acc;
    }, {});
  }, [filteredCatalog]);

  const overridePayload = useMemo(() => buildBulkOverridePayload(choices), [choices]);
  const stagedCount = Object.keys(overridePayload).length;

  const setPermissionChoice = (codes: string[], next: BulkOverrideChoice) => {
    setChoices(prev => {
      const updated = { ...prev };
      codes.forEach(code => {
        if (next === 'unchanged') {
          delete updated[code];
        } else {
          updated[code] = next;
        }
      });
      return updated;
    });
  };

  const sourceGrantedPerms = useMemo(
    () => sourcePreview.filter(p => p.effectiveGranted),
    [sourcePreview],
  );

  const canSubmit = useMemo(() => {
    if (saving || selectedUsers.length === 0) return false;
    if (mode === 'OVERRIDE') return canUpdate && stagedCount > 0;
    if (mode === 'COPY_FROM_USER') return canUpdate && Boolean(sourceUserId);
    if (mode === 'RESET_ALL') return canReset;
    return false;
  }, [saving, selectedUsers.length, mode, canUpdate, canReset, stagedCount, sourceUserId]);

  const handleApply = async () => {
    if (!canSubmit) return;
    setSaving(true);
    try {
      const body =
        mode === 'OVERRIDE'
          ? {
              userIds: selectedUsers.map(u => u.id),
              mode: 'OVERRIDE',
              overrides: overridePayload,
            }
          : mode === 'COPY_FROM_USER'
            ? {
                userIds: selectedUsers.map(u => u.id),
                mode: 'COPY_FROM_USER',
                sourceUserId,
              }
            : {
                userIds: selectedUsers.map(u => u.id),
                mode: 'RESET_ALL',
              };

      const res = await fetch('/api/v1/auth/users/permissions/bulk', {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify(body),
      });

      const result = await res.json().catch(() => null);
      if (!res.ok) {
        throw new Error(result?.message || `Lỗi ${res.status}`);
      }

      const data = result?.data;
      const updatedCount = data?.updatedCount ?? selectedUsers.length;
      const skippedCount = data?.skippedCount ?? 0;
      const skippedNote = skippedCount > 0 ? ` (bỏ qua ${skippedCount})` : '';

      if (mode === 'OVERRIDE') {
        showToast(`Đã cập nhật ${stagedCount} quyền cho ${updatedCount} tài khoản${skippedNote}`);
      } else if (mode === 'COPY_FROM_USER') {
        const src = sortedSources.find(u => u.id === sourceUserId);
        showToast(`Đã sao chép quyền từ ${src?.fullName || src?.username || 'tài khoản mẫu'} cho ${updatedCount} tài khoản${skippedNote}`);
      } else {
        showToast(`Đã reset quyền về mặc định Role cho ${updatedCount} tài khoản${skippedNote}`);
      }

      onSuccess();
      onClose();
    } catch (e: any) {
      showToast(`Lỗi phân quyền hàng loạt: ${e.message}`);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="perm-modal-overlay" onClick={e => e.target === e.currentTarget && onClose()}>
      <AccessibleDialog
        className="perm-modal bulk-perm-modal"
        onClose={onClose}
        ariaLabel="Phân quyền hàng loạt nhiều tài khoản"
      >
        {/* Header */}
        <div className="perm-modal-header">
          <div
            style={{
              width: 40,
              height: 40,
              borderRadius: 10,
              background: 'rgba(37, 67, 122, 0.12)',
              border: '1px solid rgba(37, 67, 122, 0.28)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <Users size={20} color="#25437a" />
          </div>
          <div className="perm-modal-header-info">
            <p className="perm-modal-title">Phân quyền hàng loạt ({selectedUsers.length} tài khoản)</p>
            <p className="perm-modal-subtitle">
              Áp dụng cùng lúc cho nhiều tài khoản nội bộ — nhanh hơn so với chỉnh từng người
            </p>
          </div>
          <button type="button" className="perm-modal-close" onClick={onClose} id="bulk-perm-close-btn">
            <X size={16} />
          </button>
        </div>

        {/* Selected users pills */}
        <div className="bulk-selected-users-bar">
          {selectedUsers.slice(0, 8).map(u => (
            <span key={u.id} className="bulk-user-pill">
              <span
                className="bulk-user-dot"
                style={{ background: ROLE_COLORS[u.role?.toUpperCase()] ?? '#64748b' }}
              />
              {u.fullName || u.username}
              <small>({getRoleLabel(u.role)})</small>
            </span>
          ))}
          {selectedUsers.length > 8 && (
            <span className="bulk-user-pill more">+{selectedUsers.length - 8} tài khoản khác</span>
          )}
        </div>

        {/* Mode Switcher */}
        <div className="bulk-mode-tabs" role="tablist">
          {canUpdate && (
            <button
              type="button"
              role="tab"
              aria-selected={mode === 'OVERRIDE'}
              className={`bulk-mode-tab ${mode === 'OVERRIDE' ? 'active' : ''}`}
              onClick={() => setMode('OVERRIDE')}
              id="bulk-mode-override"
            >
              <Shield size={14} />
              <span>Cấp / Thu hồi quyền</span>
            </button>
          )}
          {canUpdate && (
            <button
              type="button"
              role="tab"
              aria-selected={mode === 'COPY_FROM_USER'}
              className={`bulk-mode-tab ${mode === 'COPY_FROM_USER' ? 'active' : ''}`}
              onClick={() => setMode('COPY_FROM_USER')}
              id="bulk-mode-copy"
            >
              <Copy size={14} />
              <span>Sao chép từ tài khoản mẫu</span>
            </button>
          )}
          {canReset && (
            <button
              type="button"
              role="tab"
              aria-selected={mode === 'RESET_ALL'}
              className={`bulk-mode-tab ${mode === 'RESET_ALL' ? 'active' : ''}`}
              onClick={() => setMode('RESET_ALL')}
              id="bulk-mode-reset"
            >
              <RotateCcw size={14} />
              <span>Reset về mặc định Role</span>
            </button>
          )}
        </div>

        {/* Body */}
        <div className="perm-modal-body">
          {mode === 'OVERRIDE' && (
            <>
              <div className="bulk-search-row">
                <div className="bulk-search-input-wrap">
                  <Search size={15} style={{ color: '#64748b' }} />
                  <input
                    type="text"
                    placeholder="Tìm nhanh quyền (vd: biến tần, báo giá, dịch vụ, media, terminal...)"
                    value={searchTerm}
                    onChange={e => setSearchTerm(e.target.value)}
                    id="bulk-perm-search"
                  />
                </div>
                {stagedCount > 0 && (
                  <button
                    type="button"
                    className="perm-toggle-btn"
                    onClick={() => setChoices({})}
                  >
                    Xóa lựa chọn ({stagedCount})
                  </button>
                )}
              </div>

              <div className="bulk-hint-banner">
                Chỉ các quyền bạn chọn <strong>Cấp</strong>, <strong>Thu hồi</strong> hoặc{' '}
                <strong>Mặc định Role</strong> mới được cập nhật; các quyền để <strong>Giữ nguyên</strong> sẽ không bị đụng tới.
              </div>

              {Object.entries(groupedCatalog).map(([module, perms]) => (
                <div key={module} className="perm-module-group">
                  <div className="perm-module-header">
                    <span className="perm-module-label">
                      {PERMISSION_MODULE_LABELS[module] ?? module}
                    </span>
                    <span className="perm-module-count">{perms.length} quyền</span>
                    <div className="perm-module-actions">
                      {GROUP_ACTIONS.map(action => {
                        const isAllActive = perms.every(
                          p => (choices[p.code] ?? 'unchanged') === action.state,
                        );
                        return (
                          <button
                            key={action.state}
                            type="button"
                            className={`perm-toggle-btn ${action.cls} ${isAllActive ? 'active' : ''}`}
                            onClick={() =>
                              setPermissionChoice(
                                perms.map(p => p.code),
                                action.state,
                              )
                            }
                            disabled={saving}
                          >
                            {action.label}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  {perms.map(perm => {
                    const current = choices[perm.code] ?? 'unchanged';
                    return (
                      <div key={perm.code} className={`perm-row ${current !== 'unchanged' ? 'bulk-staged' : ''}`}>
                        <div className="perm-row-info">
                          <div className="perm-row-name">
                            {PERMISSION_LABELS[perm.code] ?? perm.name}
                            {current !== 'unchanged' && (
                              <span className="perm-changed-badge">
                                {current === 'grant'
                                  ? 'sẽ cấp'
                                  : current === 'deny'
                                    ? 'sẽ thu hồi'
                                    : 'về mặc định Role'}
                              </span>
                            )}
                          </div>
                          <div className="perm-row-code">{perm.code}</div>
                        </div>
                        <div className="perm-toggle-group">
                          <button
                            type="button"
                            className={`perm-toggle-btn ${current === 'unchanged' ? 'active' : ''}`}
                            onClick={() => setPermissionChoice([perm.code], 'unchanged')}
                            disabled={saving}
                          >
                            <span>Giữ nguyên</span>
                          </button>
                          <button
                            type="button"
                            className={`perm-toggle-btn grant ${current === 'grant' ? 'active' : ''}`}
                            onClick={() => setPermissionChoice([perm.code], 'grant')}
                            disabled={saving}
                          >
                            <CheckCircle2 size={13} />
                            <span>Cấp</span>
                          </button>
                          <button
                            type="button"
                            className={`perm-toggle-btn deny ${current === 'deny' ? 'active' : ''}`}
                            onClick={() => setPermissionChoice([perm.code], 'deny')}
                            disabled={saving}
                          >
                            <XCircle size={13} />
                            <span>Thu hồi</span>
                          </button>
                          <button
                            type="button"
                            className={`perm-toggle-btn inherited ${current === 'inherited' ? 'active' : ''}`}
                            onClick={() => setPermissionChoice([perm.code], 'inherited')}
                            disabled={saving}
                          >
                            <MinusCircle size={13} />
                            <span>Mặc định</span>
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              ))}
            </>
          )}

          {mode === 'COPY_FROM_USER' && (
            <div className="bulk-copy-panel">
              <label className="bulk-copy-label" htmlFor="bulk-copy-source-select">
                Chọn 1 tài khoản đã cấu hình chuẩn để sao chép toàn bộ quyền hiệu lực:
              </label>
              <select
                id="bulk-copy-source-select"
                className="bulk-copy-select"
                value={sourceUserId}
                onChange={e => setSourceUserId(e.target.value)}
                disabled={saving}
              >
                <option value="">-- Chọn tài khoản mẫu --</option>
                {sortedSources.map(u => (
                  <option key={u.id} value={u.id}>
                    {u.fullName || u.username} (@{u.username}) — {getRoleLabel(u.role)}
                  </option>
                ))}
              </select>

              {sourceUserId && (
                <div className="bulk-copy-preview">
                  <div className="bulk-copy-preview-head">
                    <strong>
                      Xem trước quyền đang có hiệu lực ({sourceGrantedPerms.length}/{sourcePreview.length} quyền)
                    </strong>
                    <span>Các tài khoản đích sẽ được đồng bộ đúng bộ quyền này</span>
                  </div>
                  {loadingPreview ? (
                    <div className="perm-modal-loading" style={{ padding: '1.5rem' }}>
                      <div className="perm-modal-spinner" />
                      <span>Đang tải quyền của tài khoản mẫu...</span>
                    </div>
                  ) : (
                    <div className="bulk-copy-chips">
                      {sourceGrantedPerms.map(p => (
                        <span key={p.code} className="perm-chip">
                          {PERMISSION_LABELS[p.code] ?? p.name}
                        </span>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>
          )}

          {mode === 'RESET_ALL' && (
            <div className="bulk-reset-panel">
              <div className="bulk-reset-icon">
                <RotateCcw size={28} color="#dc2626" />
              </div>
              <h4>Reset quyền hàng loạt về mặc định theo Role</h4>
              <p>
                Thao tác này sẽ xóa toàn bộ quyền <strong>cấp thêm (Grant)</strong> và{' '}
                <strong>thu hồi riêng (Deny)</strong> của <strong>{selectedUsers.length} tài khoản</strong> đang chọn.
                Sau khi reset, mỗi tài khoản sẽ kế thừa đúng quyền mặc định theo vai trò hiện tại của họ.
              </p>
            </div>
          )}
        </div>

        {/* Footer */}
        <div className="perm-modal-footer">
          <div className="perm-modal-footer-info">
            {mode === 'OVERRIDE'
              ? stagedCount > 0
                ? <span className="perm-changed-badge">Áp dụng {stagedCount} thay đổi cho {selectedUsers.length} tài khoản</span>
                : <span>Chọn ít nhất 1 quyền để áp dụng hàng loạt</span>
              : mode === 'COPY_FROM_USER'
                ? sourceUserId
                  ? <span className="perm-changed-badge">Sẵn sàng sao chép cho {selectedUsers.length} tài khoản</span>
                  : <span>Chọn tài khoản mẫu để tiếp tục</span>
                : <span className="perm-changed-badge">Reset {selectedUsers.length} tài khoản về mặc định Role</span>}
          </div>
          <div className="perm-footer-btns">
            <button type="button" className="btn-perm-reset" onClick={onClose} disabled={saving}>
              Hủy
            </button>
            <button
              type="button"
              className="btn-perm-save"
              onClick={handleApply}
              disabled={!canSubmit}
              id="bulk-perm-apply-btn"
            >
              <Save size={14} />
              {saving
                ? 'Đang áp dụng...'
                : mode === 'RESET_ALL'
                  ? `Reset ${selectedUsers.length} tài khoản`
                  : mode === 'COPY_FROM_USER'
                    ? `Sao chép cho ${selectedUsers.length} tài khoản`
                    : `Áp dụng cho ${selectedUsers.length} tài khoản`}
            </button>
          </div>
        </div>
      </AccessibleDialog>
    </div>
  );
};
