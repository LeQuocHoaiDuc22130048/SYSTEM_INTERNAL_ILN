import React, { useMemo, useState } from 'react';
import { Check, RotateCcw, Save, Search, ShieldCheck, ShieldAlert } from '@/components/icons';
import { getJsonAuthHeaders } from '../utils/auth';
import {
  PERMISSION_LABELS,
  PERMISSION_MODULE_LABELS,
  ROLE_COLORS,
  ROLE_LABELS,
} from '../utils/permissions';
import type { PermissionCatalogItem } from './BulkPermissionModal';

export interface RolePermissionEntry {
  code: string;
  name: string;
  editable: boolean;
  userCount: number;
  permissionCodes: string[];
}

export interface RolePermissionMatrixData {
  permissions: PermissionCatalogItem[];
  roles: RolePermissionEntry[];
}

interface RolePermissionMatrixCardProps {
  matrix: RolePermissionMatrixData | null;
  loading: boolean;
  isSuperAdmin: boolean;
  onMatrixUpdated: (updated: RolePermissionMatrixData) => void;
  showToast: (msg: string) => void;
}

export const RolePermissionMatrixCard: React.FC<RolePermissionMatrixCardProps> = ({
  matrix,
  loading,
  isSuperAdmin,
  onMatrixUpdated,
  showToast,
}) => {
  const [searchTerm, setSearchTerm] = useState('');
  const [draftRolePerms, setDraftRolePerms] = useState<Record<string, Set<string>>>({});
  const [saving, setSaving] = useState(false);

  const roles = matrix?.roles ?? [];
  const permissions = matrix?.permissions ?? [];

  const getEffectiveSet = (role: RolePermissionEntry): Set<string> => {
    if (draftRolePerms[role.code]) {
      return draftRolePerms[role.code];
    }
    return new Set(role.permissionCodes);
  };

  const dirtyRoleCodes = useMemo(() => {
    return roles
      .filter(role => {
        if (!role.editable) return false;
        const draft = draftRolePerms[role.code];
        if (!draft) return false;
        if (draft.size !== role.permissionCodes.length) return true;
        return role.permissionCodes.some(code => !draft.has(code));
      })
      .map(role => role.code);
  }, [roles, draftRolePerms]);

  const filteredPermissions = useMemo(() => {
    const q = searchTerm.trim().toLowerCase();
    if (!q) return permissions;
    return permissions.filter(perm => {
      const label = (PERMISSION_LABELS[perm.code] ?? perm.name ?? '').toLowerCase();
      const modLabel = (PERMISSION_MODULE_LABELS[perm.module] ?? perm.module ?? '').toLowerCase();
      return (
        perm.code.toLowerCase().includes(q) ||
        label.includes(q) ||
        (perm.description ?? '').toLowerCase().includes(q) ||
        modLabel.includes(q)
      );
    });
  }, [permissions, searchTerm]);

  const groupedPermissions = useMemo(() => {
    return filteredPermissions.reduce<Record<string, PermissionCatalogItem[]>>((acc, perm) => {
      if (!acc[perm.module]) acc[perm.module] = [];
      acc[perm.module].push(perm);
      return acc;
    }, {});
  }, [filteredPermissions]);

  const toggleSingle = (role: RolePermissionEntry, permCode: string) => {
    if (!isSuperAdmin || !role.editable || saving) return;
    setDraftRolePerms(prev => {
      const current = new Set(prev[role.code] ?? role.permissionCodes);
      if (current.has(permCode)) current.delete(permCode);
      else current.add(permCode);
      return { ...prev, [role.code]: current };
    });
  };

  const toggleModuleForRole = (role: RolePermissionEntry, modulePerms: PermissionCatalogItem[]) => {
    if (!isSuperAdmin || !role.editable || saving) return;
    setDraftRolePerms(prev => {
      const current = new Set(prev[role.code] ?? role.permissionCodes);
      const allSelected = modulePerms.every(p => current.has(p.code));
      modulePerms.forEach(p => {
        if (allSelected) current.delete(p.code);
        else current.add(p.code);
      });
      return { ...prev, [role.code]: current };
    });
  };

  const handleDiscard = () => {
    setDraftRolePerms({});
  };

  const handleSave = async () => {
    if (!isSuperAdmin || dirtyRoleCodes.length === 0) return;
    setSaving(true);
    try {
      let latestMatrix: RolePermissionMatrixData | null = null;
      for (const roleCode of dirtyRoleCodes) {
        const codes = Array.from(draftRolePerms[roleCode] ?? []);
        const res = await fetch(`/api/v1/auth/roles/${roleCode}/permissions`, {
          method: 'PUT',
          headers: getJsonAuthHeaders(),
          body: JSON.stringify({ permissionCodes: codes }),
        });
        const json = await res.json().catch(() => null);
        if (!res.ok) {
          throw new Error(json?.message || `Lỗi cập nhật vai trò ${roleCode} (${res.status})`);
        }
        if (json?.data) {
          latestMatrix = json.data;
        }
      }
      if (latestMatrix) {
        onMatrixUpdated(latestMatrix);
      }
      setDraftRolePerms({});
      showToast(
        `Đã lưu quyền mặc định cho ${dirtyRoleCodes.length} vai trò (${dirtyRoleCodes
          .map(code => ROLE_LABELS[code] ?? code)
          .join(', ')})`,
      );
    } catch (e: any) {
      showToast(`Lỗi lưu ma trận vai trò: ${e.message}`);
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="accounts-matrix-card">
      <div className="role-matrix-toolbar">
        <div className="role-matrix-title-wrap">
          {isSuperAdmin ? (
            <ShieldCheck size={20} style={{ color: 'var(--color-primary, #25437a)', flexShrink: 0 }} />
          ) : (
            <ShieldAlert size={20} style={{ color: '#d97706', flexShrink: 0 }} />
          )}
          <div>
            <h3 className="role-matrix-title">
              Quyền mặc định theo Vai trò {isSuperAdmin ? '(Chỉnh 1 lần áp dụng cho cả nhóm)' : '(Chỉ xem)'}
            </h3>
            <p className="role-matrix-subtitle">
              {isSuperAdmin
                ? 'Tích trực tiếp từng quyền hoặc bấm tiêu đề nhóm để bật/tắt cả module cho toàn bộ nhân viên thuộc vai trò đó.'
                : 'Chỉ Super Admin mới có quyền chỉnh sửa cấu hình quyền mặc định của vai trò.'}
            </p>
          </div>
        </div>

        <div className="role-matrix-controls">
          <div className="role-matrix-search">
            <Search size={14} style={{ color: '#64748b', flexShrink: 0 }} />
            <input
              type="text"
              placeholder="Lọc quyền theo tên hoặc mã..."
              value={searchTerm}
              onChange={e => setSearchTerm(e.target.value)}
              id="role-matrix-search-input"
            />
          </div>

          {isSuperAdmin && dirtyRoleCodes.length > 0 && (
            <div className="role-matrix-save-bar">
              <span className="perm-changed-badge">
                {dirtyRoleCodes.length} vai trò chưa lưu
              </span>
              <button
                type="button"
                className="btn-perm-reset"
                onClick={handleDiscard}
                disabled={saving}
                id="role-matrix-discard-btn"
              >
                <RotateCcw size={13} style={{ marginRight: 4 }} />
                Hoàn tác
              </button>
              <button
                type="button"
                className="btn-perm-save"
                onClick={handleSave}
                disabled={saving}
                id="role-matrix-save-btn"
              >
                <Save size={14} />
                {saving ? 'Đang lưu...' : 'Lưu quyền mặc định'}
              </button>
            </div>
          )}
        </div>
      </div>

      {loading && !matrix ? (
        <div className="accounts-loading">
          <div className="accounts-spinner" />
          <span>Đang tải ma trận quyền từ hệ thống...</span>
        </div>
      ) : (
        <div className="role-matrix-scroll">
          <table className="accounts-matrix-table interactive-role-matrix">
            <thead>
              <tr>
                <th className="role-matrix-perm-col">Quyền chức năng ({filteredPermissions.length})</th>
                {roles.map(role => {
                  const isDirty = dirtyRoleCodes.includes(role.code);
                  const count = getEffectiveSet(role).size;
                  return (
                    <th key={role.code} style={{ color: ROLE_COLORS[role.code] ?? '#334155' }}>
                      <div className="role-col-head">
                        <span>{ROLE_LABELS[role.code] ?? role.name}</span>
                        <small className="role-col-meta">
                          {role.userCount} TK · {count} quyền
                        </small>
                        {isDirty && <span className="role-col-dirty-dot" title="Có thay đổi chưa lưu" />}
                      </div>
                    </th>
                  );
                })}
              </tr>
            </thead>
            <tbody>
              {Object.entries(groupedPermissions).map(([module, perms]) => (
                <React.Fragment key={module}>
                  <tr className="role-matrix-module-row">
                    <td className="role-matrix-module-cell">
                      <strong>{PERMISSION_MODULE_LABELS[module] ?? module}</strong>
                      <span className="perm-module-count">{perms.length}</span>
                    </td>
                    {roles.map(role => {
                      const set = getEffectiveSet(role);
                      const checkedCount = perms.filter(p => set.has(p.code)).length;
                      const allChecked = checkedCount === perms.length;
                      const someChecked = checkedCount > 0 && !allChecked;
                      const canEdit = isSuperAdmin && role.editable;
                      return (
                        <td key={`${module}-${role.code}`} style={{ textAlign: 'center' }}>
                          {canEdit ? (
                            <button
                              type="button"
                              className={`matrix-group-toggle ${allChecked ? 'all' : someChecked ? 'some' : 'none'}`}
                              onClick={() => toggleModuleForRole(role, perms)}
                              title={`${allChecked ? 'Bỏ chọn' : 'Chọn tất cả'} nhóm ${PERMISSION_MODULE_LABELS[module] ?? module} cho ${ROLE_LABELS[role.code] ?? role.code}`}
                              id={`matrix-group-${module}-${role.code}`}
                            >
                              {checkedCount}/{perms.length}
                            </button>
                          ) : (
                            <span className="matrix-group-readonly">
                              {checkedCount}/{perms.length}
                            </span>
                          )}
                        </td>
                      );
                    })}
                  </tr>

                  {perms.map(perm => (
                    <tr key={perm.code}>
                      <td className="role-matrix-perm-cell">
                        <div className="role-matrix-perm-name">
                          {PERMISSION_LABELS[perm.code] ?? perm.name}
                        </div>
                        <div className="role-matrix-perm-code">{perm.code}</div>
                      </td>
                      {roles.map(role => {
                        const effectiveSet = getEffectiveSet(role);
                        const has = effectiveSet.has(perm.code);
                        const originallyHad = role.permissionCodes.includes(perm.code);
                        const changed = role.editable && has !== originallyHad;
                        const canEdit = isSuperAdmin && role.editable;

                        return (
                          <td key={`${perm.code}-${role.code}`} style={{ textAlign: 'center' }}>
                            {canEdit ? (
                              <button
                                type="button"
                                className={`matrix-cell-btn ${has ? 'checked' : 'unchecked'} ${changed ? 'changed' : ''}`}
                                onClick={() => toggleSingle(role, perm.code)}
                                aria-pressed={has}
                                title={`${ROLE_LABELS[role.code] ?? role.code}: ${has ? 'Đang có quyền' : 'Không có quyền'} (${perm.code})`}
                                id={`matrix-cell-${perm.code}-${role.code}`}
                              >
                                {has ? <Check size={13} /> : '—'}
                              </button>
                            ) : has ? (
                              <span style={{ color: '#10b981', fontSize: '0.95rem', fontWeight: 700 }}>✓</span>
                            ) : (
                              <span style={{ color: '#cbd5e1', fontSize: '0.85rem' }}>—</span>
                            )}
                          </td>
                        );
                      })}
                    </tr>
                  ))}
                </React.Fragment>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
};
