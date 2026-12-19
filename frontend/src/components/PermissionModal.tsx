import { usePermissionCheck } from '../utils/permissionContext';
import React, { useState, useEffect, useCallback } from 'react';
import { X, Shield, RotateCcw, Save, CheckCircle2, XCircle, MinusCircle, Key } from '@/components/icons';
import { PERMISSION_LABELS } from '../utils/permissions';
import { getAuthHeaders, getJsonAuthHeaders } from '../utils/auth';
import { AccessibleDialog } from './AccessibleDialog';
import './PermissionModal.css';

// ── Types ─────────────────────────────────────────────────────────────────

interface PermissionDetail {
  code: string;
  name: string;
  module: string;
  description: string;
  fromRole: boolean;
  overrideGranted?: boolean | null;  // thiếu/null = kế thừa, true = grant, false = deny
  effectiveGranted: boolean;
}

interface PermissionModalProps {
  userId: string;
  userName: string;
  userRole: string;
  onClose: () => void;
  showToast: (msg: string) => void;
  onOpenResetPassword?: () => void;
}

// ── Module display names ───────────────────────────────────────────────────

const MODULE_LABELS: Record<string, string> = {
  CUSTOMER: '👥 Khách hàng',
  DEVICE: '📱 Thiết bị',
  BANNER: '🖼️ Banner',
  UPDATE: '📦 Phát hành ứng dụng',
  DASHBOARD:    '📊 Dashboard',
  REPAIR:       '🔧 Sửa chữa',
  INVENTORY:    '📦 Kho hàng',
  MESSAGING:    '💬 Tin nhắn',
  NOTIFICATION: '🔔 Thông báo',
  ATTENDANCE:   '📅 Chấm công',
  EMPLOYEE:     '👥 Nhân viên',
  AUTH:         '🔐 Tài khoản',
  PROFILE:      '👤 Hồ sơ',
};

// Trạng thái override: 'inherited' | 'grant' | 'deny'
type OverrideState = 'inherited' | 'grant' | 'deny';

const MODULE_ACTIONS = [
  { state: 'inherited', label: 'Kế thừa tất cả', Icon: MinusCircle },
  { state: 'grant', label: 'Cấp tất cả', Icon: CheckCircle2 },
  { state: 'deny', label: 'Thu hồi tất cả', Icon: XCircle },
] as const;

// ── Helpers ───────────────────────────────────────────────────────────────

function overrideToState(overrideGranted: boolean | null | undefined): OverrideState {
  if (overrideGranted == null) return 'inherited';
  return overrideGranted ? 'grant' : 'deny';
}

function stateToOverride(state: OverrideState): boolean | null {
  if (state === 'inherited') return null;
  return state === 'grant';
}

// ── Component ─────────────────────────────────────────────────────────────

export const PermissionModal: React.FC<PermissionModalProps> = ({
  userId, userName, userRole, onClose, showToast, onOpenResetPassword,
}) => {
  const canAction = usePermissionCheck();
  const protectedRole = userRole.toUpperCase() === 'SUPER_ADMIN';
  const [permissions, setPermissions] = useState<PermissionDetail[]>([]);
  const [overrides, setOverrides] = useState<Record<string, OverrideState>>({});
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [hasChanges, setHasChanges] = useState(false);

  // ── Load permissions ──────────────────────────────────────────────────

  const loadPermissions = useCallback(async () => {
    setLoading(true);
    try {
      const res = await fetch(`/api/v1/auth/users/${userId}/permissions`, {
        headers: getAuthHeaders(),
      });
      if (!res.ok) throw new Error(`Lỗi ${res.status}`);
      const result = await res.json();
      const data: PermissionDetail[] = result.data ?? [];
      setPermissions(data);
      // Init overrides từ server
      const init: Record<string, OverrideState> = {};
      data.forEach(p => {
        init[p.code] = overrideToState(p.overrideGranted);
      });
      setOverrides(init);
      setHasChanges(false);
    } catch (e: any) {
      showToast(`Không tải được quyền: ${e.message}`);
    } finally {
      setLoading(false);
    }
  }, [userId, showToast]);

  useEffect(() => {
    loadPermissions();
  }, [loadPermissions]);

  // ── Handle toggle ─────────────────────────────────────────────────────

  const handleToggle = (codes: string[], newState: OverrideState) => {
    setOverrides(prev => {
      const updated = { ...prev };
      codes.forEach(code => { updated[code] = newState; });
      setHasChanges(Object.entries(updated).some(([c, s]) => {
        const orig = overrideToState(permissions.find(p => p.code === c)?.overrideGranted ?? null);
        return s !== orig;
      }));
      return updated;
    });
  };

  // ── Save ──────────────────────────────────────────────────────────────

  const handleSave = async () => {
    setSaving(true);
    try {
      // Chỉ gửi các permissions thực sự thay đổi
      const changedOverrides: Record<string, boolean | null> = {};
      permissions.forEach(perm => {
        const original = overrideToState(perm.overrideGranted);
        const current = overrides[perm.code] ?? 'inherited';
        if (current !== original) {
          changedOverrides[perm.code] = stateToOverride(current);
        }
      });

      const res = await fetch(`/api/v1/auth/users/${userId}/permissions`, {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ overrides: changedOverrides }),
      });

      if (!res.ok) {
        const err = await res.json();
        throw new Error(err.message || `Lỗi ${res.status}`);
      }

      const result = await res.json();
      const updated: PermissionDetail[] = result.data ?? [];
      setPermissions(updated);
      const updatedOverrides: Record<string, OverrideState> = {};
      updated.forEach(p => {
        updatedOverrides[p.code] = overrideToState(p.overrideGranted);
      });
      setOverrides(updatedOverrides);
      setHasChanges(false);

      const grantCount = Object.values(changedOverrides).filter(v => v === true).length;
      const denyCount = Object.values(changedOverrides).filter(v => v === false).length;
      const resetCount = Object.values(changedOverrides).filter(v => v === null).length;
      showToast(`Đã cập nhật quyền cho ${userName} (${grantCount} thêm, ${denyCount} thu hồi, ${resetCount} reset)`);
    } catch (e: any) {
      showToast(`Lỗi lưu quyền: ${e.message}`);
    } finally {
      setSaving(false);
    }
  };

  // ── Reset all overrides ───────────────────────────────────────────────

  const handleResetAll = async () => {
    setSaving(true);
    try {
      const res = await fetch(`/api/v1/auth/users/${userId}/permissions`, {
        method: 'PUT',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify({ overrides: {} }),  // Map rỗng = reset tất cả
      });
      if (!res.ok) throw new Error(`Lỗi ${res.status}`);
      showToast(`Đã reset tất cả quyền override của ${userName}`);
      await loadPermissions();
    } catch (e: any) {
      showToast(`Lỗi reset quyền: ${e.message}`);
    } finally {
      setSaving(false);
    }
  };

  // ── Group by module ───────────────────────────────────────────────────

  const grouped = permissions.reduce<Record<string, PermissionDetail[]>>((acc, p) => {
    if (!acc[p.module]) acc[p.module] = [];
    acc[p.module].push(p);
    return acc;
  }, {});

  // Đếm thay đổi
  const changedCount = permissions.filter(p => {
    const original = overrideToState(p.overrideGranted);
    return (overrides[p.code] ?? 'inherited') !== original;
  }).length;

  // Đếm override đang active
  const activeGrantCount = Object.values(overrides).filter(s => s === 'grant').length;
  const activeDenyCount = Object.values(overrides).filter(s => s === 'deny').length;

  return (
    <div className="perm-modal-overlay" onClick={e => e.target === e.currentTarget && onClose()}>
      <AccessibleDialog
        className="perm-modal"
        onClose={onClose}
        ariaLabel={`Phân quyền: ${userName}`}
      >

        {/* Header */}
        <div className="perm-modal-header">
          <div style={{
            width: 40, height: 40, borderRadius: 10,
            background: 'rgba(99,102,241,0.15)',
            border: '1px solid rgba(99,102,241,0.3)',
            display: 'flex', alignItems: 'center', justifyContent: 'center',
            flexShrink: 0,
          }}>
            <Shield size={20} color="#818cf8" />
          </div>
          <div className="perm-modal-header-info">
            <p className="perm-modal-title">Phân quyền: {userName}</p>
            <p className="perm-modal-subtitle">
              Role: {userRole} &nbsp;·&nbsp; {activeGrantCount} quyền cấp thêm &nbsp;·&nbsp; {activeDenyCount} quyền thu hồi
            </p>
          </div>
          {onOpenResetPassword && (
            <button
              type="button"
              className="perm-modal-reset-pwd-btn"
              onClick={onOpenResetPassword}
              title="Đổi mật khẩu cho nhân viên này"
            >
              <Key size={14} />
              <span>Đổi mật khẩu</span>
            </button>
          )}
          <button className="perm-modal-close" onClick={onClose} id="perm-modal-close-btn">
            <X size={16} />
          </button>
        </div>

        {/* Legend */}
        <div className="perm-legend">
          <div className="perm-legend-item">
            <div className="perm-legend-dot inherited" />
            <span>Mặc định (theo role)</span>
          </div>
          <div className="perm-legend-item">
            <div className="perm-legend-dot granted" />
            <span>Cấp thêm (Grant)</span>
          </div>
          <div className="perm-legend-item">
            <div className="perm-legend-dot denied" />
            <span>Thu hồi / Chặn (Deny)</span>
          </div>
        </div>

        {/* Body */}
        <div className="perm-modal-body">
          {loading ? (
            <div className="perm-modal-loading">
              <div className="perm-modal-spinner" />
              <span>Đang tải danh sách quyền...</span>
            </div>
          ) : (
            Object.entries(grouped).map(([module, perms]) => (
              <div key={module} className="perm-module-group">
                <div className="perm-module-header">
                  <span className="perm-module-label">
                    {MODULE_LABELS[module] ?? module}
                  </span>
                  <span className="perm-module-count">{perms.length} quyền</span>
                  {canAction('PERMISSION_UPDATE') && !protectedRole && (
                    <div className="perm-module-actions" role="group" aria-label={`Áp dụng cho nhóm ${MODULE_LABELS[module] ?? module}`}>
                      {MODULE_ACTIONS.map(({ state, label, Icon }) => {
                        const active = perms.every(perm => (overrides[perm.code] ?? 'inherited') === state);
                        return (
                          <button
                            key={state}
                            type="button"
                            className={`perm-toggle-btn ${state} ${active ? 'active' : ''}`}
                            id={`perm-module-${state}-${module}`}
                            aria-pressed={active}
                            onClick={() => handleToggle(perms.map(perm => perm.code), state)}
                            disabled={saving || loading}
                          >
                            <Icon size={14} />
                            {label}
                          </button>
                        );
                      })}
                    </div>
                  )}
                </div>

                {perms.map(perm => {
                  const currentState = overrides[perm.code] ?? 'inherited';

                  // Tính effective theo local state
                  let localEffective: boolean;
                  if (currentState === 'grant') localEffective = true;
                  else if (currentState === 'deny') localEffective = false;
                  else localEffective = perm.fromRole;

                  const isChanged = currentState !== overrideToState(perm.overrideGranted);

                  return (
                    <div key={perm.code} className="perm-row">
                      {/* Effective indicator */}
                      <div className={`perm-effective ${localEffective ? 'yes' : 'no'}`}>
                        {localEffective ? '✓' : '—'}
                      </div>

                      {/* Info */}
                      <div className="perm-row-info">
                        <div className="perm-row-name">
                          {PERMISSION_LABELS[perm.code] ?? perm.name}
                          <span className={`perm-status-pill ${localEffective ? 'allowed' : 'blocked'}`}>
                            {localEffective ? 'Được phép' : 'Bị chặn'}
                          </span>
                          <span className="perm-role-hint">
                            Role: {perm.fromRole ? 'Có' : 'Không'}
                          </span>
                          {isChanged && (
                            <span className="perm-changed-badge">thay đổi</span>
                          )}
                        </div>
                        <div className="perm-row-code">{perm.code}</div>
                        {perm.description && (
                          <div className="perm-row-desc">{perm.description}</div>
                        )}
                      </div>

                      {/* Toggle buttons */}
                      <div className="perm-toggle-group">
                        {/* Kế thừa từ role */}
                        {(canAction('PERMISSION_UPDATE') && !protectedRole) && (<button
                          type="button"
                          className={`perm-toggle-btn inherited ${currentState === 'inherited' ? 'active' : ''}`}
                          onClick={() => handleToggle([perm.code], 'inherited')}
                          title={`Kế thừa mặc định từ role (${perm.fromRole ? 'có quyền' : 'không có quyền'})`}
                          id={`perm-inherit-${perm.code}`}
                          disabled={saving || protectedRole}
                        >
                          <MinusCircle size={13} />
                          <span>Mặc định</span>
                        </button>) }

                        {/* Grant */}
                        {(canAction('PERMISSION_UPDATE') && !protectedRole) && (<button
                          type="button"
                          className={`perm-toggle-btn grant ${currentState === 'grant' ? 'active' : ''}`}
                          onClick={() => handleToggle([perm.code], 'grant')}
                          title="Cấp thêm quyền này (ghi đè role)"
                          id={`perm-grant-${perm.code}`}
                          disabled={saving || protectedRole}
                        >
                          <CheckCircle2 size={13} />
                          <span>Cấp</span>
                        </button>) }

                        {/* Deny */}
                        {(canAction('PERMISSION_UPDATE') && !protectedRole) && (<button
                          type="button"
                          className={`perm-toggle-btn deny ${currentState === 'deny' ? 'active' : ''}`}
                          onClick={() => handleToggle([perm.code], 'deny')}
                          title="Thu hồi / chặn quyền này (ghi đè role)"
                          id={`perm-deny-${perm.code}`}
                          disabled={saving || protectedRole}
                        >
                          <XCircle size={13} />
                          <span>Thu hồi</span>
                        </button>) }
                      </div>
                    </div>
                  );
                })}
              </div>
            ))
          )}
        </div>

        {/* Footer */}
        <div className="perm-modal-footer">
          <div className="perm-modal-footer-info">
            {hasChanges
              ? <span className="perm-changed-badge">⚠ {changedCount} thay đổi chưa lưu</span>
              : <span>{protectedRole ? 'SUPER_ADMIN luôn có toàn bộ quyền hệ thống' : 'Không có thay đổi'}</span>
            }
          </div>
          <div className="perm-footer-btns">
            {(canAction('PERMISSION_RESET') && !protectedRole) && (<button
              className="btn-perm-reset"
              onClick={handleResetAll}
              disabled={saving || loading || protectedRole}
              title="Reset tất cả về mặc định role"
              id="perm-reset-all-btn"
            >
              <RotateCcw size={13} style={{ marginRight: 4 }} />
              Reset tất cả
            </button>) }
            {(canAction('PERMISSION_UPDATE') && !protectedRole) && (<button
              className="btn-perm-save"
              onClick={handleSave}
              disabled={saving || loading || !hasChanges || protectedRole}
              id="perm-save-btn"
            >
              <Save size={14} />
              {saving ? 'Đang lưu...' : 'Lưu quyền'}
            </button>) }
          </div>
        </div>
      </AccessibleDialog>
    </div>
  );
};
