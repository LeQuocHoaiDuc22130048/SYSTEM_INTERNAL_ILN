import React, { useState, useRef, useMemo } from 'react';
import {
  X,
  UserPlus,
  Eye,
  EyeOff,
  Dices,
  Check,
  CheckCircle2,
  Copy,
  AlertCircle,
  ShieldCheck,
} from '@/components/icons';
import { getJsonAuthHeaders } from '../utils/auth';
import { INTERNAL_ROLE_LABELS, getRoleLabel } from '../utils/permissions';
import {
  getCreatableSystemRoles,
  generateStrongSystemPassword,
  validateCreateSystemAccountInput,
  formatSystemAccountCredentialsMessage,
  type CreatedSystemAccountSummary,
} from '../utils/systemAccountUtils';
import { useDialogA11y } from '../hooks/useMotion';
import './CreateSystemAccountModal.css';

interface CreateSystemAccountModalProps {
  actorRole?: string;
  onClose: () => void;
  onSuccess: () => void;
  showToast: (msg: string) => void;
}

export const CreateSystemAccountModal: React.FC<CreateSystemAccountModalProps> = ({
  actorRole,
  onClose,
  onSuccess,
  showToast,
}) => {
  const dialogRef = useRef<HTMLDivElement>(null);
  useDialogA11y(true, onClose, dialogRef);

  const allowedRoles = useMemo(() => getCreatableSystemRoles(actorRole), [actorRole]);
  const defaultRole = allowedRoles.includes('EMPLOYEE') ? 'EMPLOYEE' : (allowedRoles[0] ?? 'EMPLOYEE');

  const [fullName, setFullName] = useState('');
  const [username, setUsername] = useState('');
  const [role, setRole] = useState(defaultRole);
  const [department, setDepartment] = useState('');
  const [employeeCode, setEmployeeCode] = useState('');
  const [phone, setPhone] = useState('');
  const [address, setAddress] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);

  const [loading, setLoading] = useState(false);
  const [formErrors, setFormErrors] = useState<Record<string, string>>({});
  const [serverError, setServerError] = useState<string | null>(null);

  const [createdResult, setCreatedResult] = useState<{
    account: CreatedSystemAccountSummary;
    plainPassword: string;
    roleLabel: string;
    shareMessage: string;
  } | null>(null);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const handleGeneratePassword = () => {
    const generated = generateStrongSystemPassword(10);
    setPassword(generated);
    setConfirmPassword(generated);
    setShowPassword(true);
    setFormErrors((prev) => {
      const next = { ...prev };
      delete next.password;
      delete next.confirmPassword;
      return next;
    });
  };

  const handleCopy = (text: string, key: string, label: string) => {
    navigator.clipboard.writeText(text);
    setCopiedKey(key);
    showToast(`Đã sao chép ${label}`);
    setTimeout(() => {
      setCopiedKey((current) => (current === key ? null : current));
    }, 2000);
  };

  const resetFormForAnother = () => {
    setFullName('');
    setUsername('');
    setRole(defaultRole);
    setDepartment('');
    setEmployeeCode('');
    setPhone('');
    setAddress('');
    setPassword('');
    setConfirmPassword('');
    setShowPassword(false);
    setFormErrors({});
    setServerError(null);
    setCreatedResult(null);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (loading) return;

    setServerError(null);
    const errors = validateCreateSystemAccountInput(
      {
        fullName,
        username,
        role,
        password,
        confirmPassword,
        department,
        phone,
        address,
        employeeCode,
      },
      actorRole,
    );

    if (Object.keys(errors).length > 0) {
      setFormErrors(errors);
      return;
    }

    setFormErrors({});
    setLoading(true);
    try {
      const payload = {
        username: username.trim(),
        password,
        fullName: fullName.trim(),
        role,
        department: department.trim() || null,
        phone: phone.trim() || null,
        address: address.trim() || null,
        employeeCode: employeeCode.trim() || null,
      };

      const res = await fetch('/api/v1/auth/users', {
        method: 'POST',
        headers: getJsonAuthHeaders(),
        body: JSON.stringify(payload),
      });

      const body = await res.json().catch(() => null);
      if (!res.ok) {
        if (body?.errors && typeof body.errors === 'object') {
          if (Array.isArray(body.errors)) {
            const fieldErrs: Record<string, string> = {};
            body.errors.forEach((item: { field?: string; message?: string }) => {
              if (item.field && item.message) {
                fieldErrs[item.field] = item.message;
              }
            });
            if (Object.keys(fieldErrs).length > 0) {
              setFormErrors(fieldErrs);
            }
          }
        }
        throw new Error(body?.message || `Lỗi ${res.status}: Không thể tạo tài khoản hệ thống`);
      }

      const created: CreatedSystemAccountSummary = body?.data ?? {
        username: payload.username,
        fullName: payload.fullName,
        employeeCode: payload.employeeCode ?? undefined,
        department: payload.department ?? undefined,
        role: payload.role,
      };
      const roleLabel = getRoleLabel(created.role ?? payload.role);
      const shareMessage = formatSystemAccountCredentialsMessage(created, password, roleLabel);

      setCreatedResult({
        account: created,
        plainPassword: password,
        roleLabel,
        shareMessage,
      });

      showToast(`Đã tạo tài khoản hệ thống cho ${created.fullName}`);
      onSuccess();
    } catch (err: any) {
      setServerError(err?.message || 'Đã có lỗi xảy ra khi tạo tài khoản');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="create-sys-acc-backdrop" onClick={onClose}>
      <div
        ref={dialogRef}
        className="create-sys-acc-modal"
        role="dialog"
        aria-modal="true"
        aria-label="Tạo tài khoản hệ thống"
        tabIndex={-1}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div className="create-sys-acc-header">
          <div className="create-sys-acc-header-title">
            <div className={`create-sys-acc-header-icon ${createdResult ? 'success' : ''}`}>
              {createdResult ? <CheckCircle2 size={20} /> : <UserPlus size={20} />}
            </div>
            <div>
              <h3>{createdResult ? 'Tạo tài khoản thành công' : 'Tạo tài khoản hệ thống'}</h3>
              <p>
                {createdResult
                  ? 'Tài khoản nhân sự đã được kích hoạt ngay và sẵn sàng đăng nhập'
                  : 'Cấp tài khoản nội bộ cho nhân viên thuộc công ty (kích hoạt ngay)'}
              </p>
            </div>
          </div>
          <button
            type="button"
            className="create-sys-acc-close-btn"
            onClick={onClose}
            title="Đóng"
          >
            <X size={18} />
          </button>
        </div>

        {/* Body */}
        {createdResult ? (
          <div className="create-sys-acc-success-body">
            <div className="create-sys-acc-summary-card">
              <div className="create-sys-acc-summary-row">
                <span className="summary-label">Họ và tên</span>
                <span className="summary-value">{createdResult.account.fullName}</span>
              </div>
              {createdResult.account.employeeCode && (
                <div className="create-sys-acc-summary-row">
                  <span className="summary-label">Mã nhân viên</span>
                  <span className="summary-value mono">{createdResult.account.employeeCode}</span>
                </div>
              )}
              <div className="create-sys-acc-summary-row">
                <span className="summary-label">Vai trò</span>
                <span className="summary-value badge">
                  <ShieldCheck size={13} />
                  {createdResult.roleLabel}
                </span>
              </div>
              {createdResult.account.department && (
                <div className="create-sys-acc-summary-row">
                  <span className="summary-label">Phòng ban</span>
                  <span className="summary-value">{createdResult.account.department}</span>
                </div>
              )}
              <div className="create-sys-acc-summary-row highlight">
                <span className="summary-label">Tên đăng nhập</span>
                <div className="summary-copy-group">
                  <span className="summary-value mono">{createdResult.account.username}</span>
                  <button
                    type="button"
                    className="create-sys-acc-copy-mini"
                    onClick={() =>
                      handleCopy(createdResult.account.username, 'username', 'tên đăng nhập')
                    }
                    title="Sao chép tên đăng nhập"
                  >
                    {copiedKey === 'username' ? <Check size={13} /> : <Copy size={13} />}
                  </button>
                </div>
              </div>
              <div className="create-sys-acc-summary-row highlight">
                <span className="summary-label">Mật khẩu ban đầu</span>
                <div className="summary-copy-group">
                  <span className="summary-value mono pwd">{createdResult.plainPassword}</span>
                  <button
                    type="button"
                    className="create-sys-acc-copy-mini"
                    onClick={() =>
                      handleCopy(createdResult.plainPassword, 'password', 'mật khẩu')
                    }
                    title="Sao chép mật khẩu"
                  >
                    {copiedKey === 'password' ? <Check size={13} /> : <Copy size={13} />}
                  </button>
                </div>
              </div>
            </div>

            <div className="create-sys-acc-share-box">
              <label htmlFor="sys-acc-share-msg">Nội dung bàn giao cho nhân viên</label>
              <textarea
                id="sys-acc-share-msg"
                rows={5}
                readOnly
                value={createdResult.shareMessage}
              />
            </div>

            <div className="create-sys-acc-actions">
              <button
                type="button"
                className="create-sys-acc-btn-secondary"
                onClick={() =>
                  handleCopy(createdResult.shareMessage, 'all', 'thông tin bàn giao tài khoản')
                }
              >
                {copiedKey === 'all' ? <Check size={15} /> : <Copy size={15} />}
                <span>{copiedKey === 'all' ? 'Đã sao chép!' : 'Sao chép thông tin'}</span>
              </button>
              <button
                type="button"
                className="create-sys-acc-btn-cancel"
                onClick={resetFormForAnother}
              >
                Tạo tài khoản khác
              </button>
              <button
                type="button"
                className="create-sys-acc-btn-submit"
                onClick={onClose}
              >
                Hoàn tất
              </button>
            </div>
          </div>
        ) : (
          <form onSubmit={handleSubmit} className="create-sys-acc-form">
            {serverError && (
              <div className="create-sys-acc-error-alert" role="alert">
                <AlertCircle size={16} />
                <span>{serverError}</span>
              </div>
            )}

            <div className="create-sys-acc-grid">
              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-fullname">
                  Họ và tên <span className="req">*</span>
                </label>
                <input
                  id="sys-acc-fullname"
                  type="text"
                  value={fullName}
                  onChange={(e) => setFullName(e.target.value)}
                  placeholder="VD: Nguyễn Văn A"
                  disabled={loading}
                  className={formErrors.fullName ? 'is-error' : ''}
                />
                {formErrors.fullName && (
                  <span className="create-sys-acc-field-error">{formErrors.fullName}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-username">
                  Tên đăng nhập <span className="req">*</span>
                </label>
                <input
                  id="sys-acc-username"
                  type="text"
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                  placeholder="VD: nv.nguyenvana"
                  autoComplete="off"
                  disabled={loading}
                  className={formErrors.username ? 'is-error' : ''}
                />
                {formErrors.username && (
                  <span className="create-sys-acc-field-error">{formErrors.username}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-role">
                  Vai trò hệ thống <span className="req">*</span>
                </label>
                <select
                  id="sys-acc-role"
                  value={role}
                  onChange={(e) => setRole(e.target.value)}
                  disabled={loading}
                  className={formErrors.role ? 'is-error' : ''}
                >
                  {allowedRoles.map((roleKey) => (
                    <option key={roleKey} value={roleKey}>
                      {INTERNAL_ROLE_LABELS[roleKey] ?? roleKey}
                    </option>
                  ))}
                </select>
                {formErrors.role && (
                  <span className="create-sys-acc-field-error">{formErrors.role}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-department">Phòng ban</label>
                <input
                  id="sys-acc-department"
                  type="text"
                  value={department}
                  onChange={(e) => setDepartment(e.target.value)}
                  placeholder="VD: Kỹ thuật, Kho, Kế toán..."
                  disabled={loading}
                />
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-empcode">Mã nhân viên</label>
                <input
                  id="sys-acc-empcode"
                  type="text"
                  value={employeeCode}
                  onChange={(e) => setEmployeeCode(e.target.value)}
                  placeholder="Để trống để tự động sinh"
                  disabled={loading}
                  className={formErrors.employeeCode ? 'is-error' : ''}
                />
                {formErrors.employeeCode && (
                  <span className="create-sys-acc-field-error">{formErrors.employeeCode}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-phone">Số điện thoại</label>
                <input
                  id="sys-acc-phone"
                  type="tel"
                  value={phone}
                  onChange={(e) => setPhone(e.target.value)}
                  placeholder="VD: 0912345678"
                  disabled={loading}
                  className={formErrors.phone ? 'is-error' : ''}
                />
                {formErrors.phone && (
                  <span className="create-sys-acc-field-error">{formErrors.phone}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <div className="create-sys-acc-label-row">
                  <label htmlFor="sys-acc-password">
                    Mật khẩu <span className="req">*</span>
                  </label>
                  <button
                    type="button"
                    className="create-sys-acc-random-btn"
                    onClick={handleGeneratePassword}
                    disabled={loading}
                  >
                    <Dices size={13} />
                    <span>Tạo ngẫu nhiên</span>
                  </button>
                </div>
                <div className="create-sys-acc-input-wrap">
                  <input
                    id="sys-acc-password"
                    type={showPassword ? 'text' : 'password'}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Tối thiểu 8 ký tự..."
                    autoComplete="new-password"
                    disabled={loading}
                    className={formErrors.password ? 'is-error' : ''}
                  />
                  <button
                    type="button"
                    className="create-sys-acc-eye-btn"
                    onClick={() => setShowPassword((prev) => !prev)}
                    title={showPassword ? 'Ẩn mật khẩu' : 'Hiện mật khẩu'}
                  >
                    {showPassword ? <EyeOff size={16} /> : <Eye size={16} />}
                  </button>
                </div>
                {formErrors.password && (
                  <span className="create-sys-acc-field-error">{formErrors.password}</span>
                )}
              </div>

              <div className="create-sys-acc-field">
                <label htmlFor="sys-acc-confirm-password">
                  Xác nhận mật khẩu <span className="req">*</span>
                </label>
                <input
                  id="sys-acc-confirm-password"
                  type={showPassword ? 'text' : 'password'}
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  placeholder="Nhập lại mật khẩu..."
                  autoComplete="new-password"
                  disabled={loading}
                  className={formErrors.confirmPassword ? 'is-error' : ''}
                />
                {formErrors.confirmPassword && (
                  <span className="create-sys-acc-field-error">{formErrors.confirmPassword}</span>
                )}
              </div>
            </div>

            <div className="create-sys-acc-field">
              <label htmlFor="sys-acc-address">Địa chỉ</label>
              <input
                id="sys-acc-address"
                type="text"
                value={address}
                onChange={(e) => setAddress(e.target.value)}
                placeholder="Địa chỉ liên hệ (không bắt buộc)"
                disabled={loading}
              />
            </div>

            <div className="create-sys-acc-note">
              <span className="note-dot">•</span>
              <span>
                Mật khẩu yêu cầu tối thiểu 8 ký tự gồm chữ hoa (A-Z), chữ thường (a-z) và chữ số (0-9).
                Tài khoản nội bộ sẽ được kích hoạt ngay với quyền mặc định theo vai trò đã chọn.
              </span>
            </div>

            <div className="create-sys-acc-actions">
              <button
                type="button"
                className="create-sys-acc-btn-cancel"
                onClick={onClose}
                disabled={loading}
              >
                Hủy bỏ
              </button>
              <button
                type="submit"
                className="create-sys-acc-btn-submit"
                disabled={loading}
                id="create-sys-acc-submit-btn"
              >
                {loading ? (
                  <>
                    <div className="create-sys-acc-spinner" />
                    <span>Đang tạo...</span>
                  </>
                ) : (
                  <>
                    <UserPlus size={15} />
                    <span>Tạo tài khoản</span>
                  </>
                )}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  );
};
