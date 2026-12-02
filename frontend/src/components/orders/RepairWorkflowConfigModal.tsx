import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  X,
  Plus,
  Edit2,
  Trash2,
  ArrowUp,
  ArrowDown,
  CheckCircle2,
  Settings2,
  Eye,
  EyeOff,
  Save,
  RotateCcw,
  AlertTriangle,
} from '@/components/icons';
import {
  MAPPED_STATUS_OPTIONS,
  type RepairWorkflowStep,
  type RepairWorkflowStepType,
  type SaveRepairWorkflowStepRequest,
} from '../../types/workflow';
import {
  getRepairWorkflowSteps,
  createRepairWorkflowStep,
  updateRepairWorkflowStep,
  reorderRepairWorkflowSteps,
  deleteRepairWorkflowStep,
} from '../../utils/workflowApi';
import './RepairWorkflowConfigModal.css';

interface RepairWorkflowConfigModalProps {
  isOpen: boolean;
  onClose: () => void;
  onUpdated: (steps: RepairWorkflowStep[]) => void;
  showToast: (msg: string) => void;
}

const COLOR_PRESETS = [
  '#F59E0B',
  '#3B82F6',
  '#8B5CF6',
  '#10B981',
  '#0D9488',
  '#06B6D4',
  '#6366F1',
  '#EC4899',
  '#EF4444',
  '#64748B',
];

const EMPTY_FORM: SaveRepairWorkflowStepRequest = {
  name: '',
  description: '',
  stepType: 'MAIN',
  mappedStatus: 'IN_PROGRESS',
  color: '#3B82F6',
  icon: 'wrench',
  active: true,
};

export const RepairWorkflowConfigModal: React.FC<RepairWorkflowConfigModalProps> = ({
  isOpen,
  onClose,
  onUpdated,
  showToast,
}) => {
  const [steps, setSteps] = useState<RepairWorkflowStep[]>([]);
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [editingStep, setEditingStep] = useState<RepairWorkflowStep | null>(null);
  const [showForm, setShowForm] = useState(false);
  const [form, setForm] = useState<SaveRepairWorkflowStepRequest>(EMPTY_FORM);

  const loadSteps = useCallback(async () => {
    setLoading(true);
    const res = await getRepairWorkflowSteps(true);
    setLoading(false);
    if (res.success && res.data) {
      setSteps(res.data);
    } else {
      showToast(res.message || 'Không thể tải cấu hình quy trình sửa chữa');
    }
  }, [showToast]);

  useEffect(() => {
    if (isOpen) {
      setShowForm(false);
      setEditingStep(null);
      void loadSteps();
    }
  }, [isOpen, loadSteps]);

  const mainSteps = useMemo(
    () =>
      steps
        .filter((s) => s.stepType !== 'TERMINAL')
        .sort((a, b) => a.displayOrder - b.displayOrder),
    [steps]
  );

  const terminalSteps = useMemo(
    () =>
      steps
        .filter((s) => s.stepType === 'TERMINAL')
        .sort((a, b) => a.displayOrder - b.displayOrder),
    [steps]
  );

  const activeMainSteps = useMemo(() => mainSteps.filter((s) => s.active), [mainSteps]);

  const notifyParent = useCallback(
    (nextAll: RepairWorkflowStep[]) => {
      setSteps(nextAll);
      onUpdated(nextAll.filter((s) => s.active));
    },
    [onUpdated]
  );

  const handleOpenCreate = (stepType: RepairWorkflowStepType) => {
    setEditingStep(null);
    setForm({
      ...EMPTY_FORM,
      stepType,
      mappedStatus: stepType === 'TERMINAL' ? 'RETURNED' : 'IN_PROGRESS',
      color: stepType === 'TERMINAL' ? '#EF4444' : '#3B82F6',
      icon: stepType === 'TERMINAL' ? 'x-circle' : 'wrench',
      active: true,
    });
    setShowForm(true);
  };

  const handleOpenEdit = (step: RepairWorkflowStep) => {
    setEditingStep(step);
    setForm({
      stepKey: step.stepKey,
      name: step.name,
      description: step.description || '',
      stepType: step.stepType,
      mappedStatus: step.mappedStatus,
      displayOrder: step.displayOrder,
      color: step.color || '#3B82F6',
      icon: step.icon || 'wrench',
      active: step.active,
    });
    setShowForm(true);
  };

  const handleSaveForm = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!form.name.trim()) {
      showToast('Vui lòng nhập tên bước quy trình');
      return;
    }

    setSaving(true);
    const payload: SaveRepairWorkflowStepRequest = {
      ...form,
      name: form.name.trim(),
      description: form.description?.trim() || '',
    };

    const res = editingStep
      ? await updateRepairWorkflowStep(editingStep.id, payload)
      : await createRepairWorkflowStep(payload);
    setSaving(false);

    if (res.success && res.data) {
      showToast(editingStep ? 'Đã cập nhật bước quy trình!' : 'Đã thêm bước quy trình mới!');
      setShowForm(false);
      setEditingStep(null);
      const reloaded = await getRepairWorkflowSteps(true);
      if (reloaded.success && reloaded.data) {
        notifyParent(reloaded.data);
      }
    } else {
      showToast(res.message || 'Không thể lưu bước quy trình');
    }
  };

  const handleToggleActive = async (step: RepairWorkflowStep) => {
    if (step.active && (step.orderCount ?? 0) > 0) {
      const ok = window.confirm(
        `Bước "${step.name}" đang có ${step.orderCount} đơn hàng. Tạm tắt sẽ ẩn bước này khỏi lựa chọn mới nhưng các đơn cũ vẫn giữ nguyên tên bước. Tiếp tục?`
      );
      if (!ok) return;
    }
    setSaving(true);
    const res = await updateRepairWorkflowStep(step.id, {
      stepKey: step.stepKey,
      name: step.name,
      description: step.description || '',
      stepType: step.stepType,
      mappedStatus: step.mappedStatus,
      displayOrder: step.displayOrder,
      color: step.color,
      icon: step.icon,
      active: !step.active,
    });
    setSaving(false);
    if (res.success) {
      showToast(step.active ? `Đã tạm tắt bước "${step.name}"` : `Đã bật lại bước "${step.name}"`);
      const reloaded = await getRepairWorkflowSteps(true);
      if (reloaded.success && reloaded.data) {
        notifyParent(reloaded.data);
      }
    } else {
      showToast(res.message || 'Không thể đổi trạng thái bước');
    }
  };

  const handleDelete = async (step: RepairWorkflowStep) => {
    const extraWarn =
      (step.orderCount ?? 0) > 0
        ? `\nLưu ý: Hiện có ${step.orderCount} đơn đang ở bước này (các đơn cũ vẫn giữ được lịch sử).`
        : '';
    if (!window.confirm(`Bạn có chắc muốn xóa bước "${step.name}" khỏi quy trình?${extraWarn}`)) {
      return;
    }
    setSaving(true);
    const res = await deleteRepairWorkflowStep(step.id);
    setSaving(false);
    if (res.success) {
      showToast(`Đã xóa bước "${step.name}"`);
      const reloaded = await getRepairWorkflowSteps(true);
      if (reloaded.success && reloaded.data) {
        notifyParent(reloaded.data);
      }
    } else {
      showToast(res.message || 'Không thể xóa bước quy trình');
    }
  };

  const handleMove = async (group: RepairWorkflowStepType, index: number, direction: -1 | 1) => {
    const list = group === 'MAIN' ? [...mainSteps] : [...terminalSteps];
    const targetIdx = index + direction;
    if (targetIdx < 0 || targetIdx >= list.length) return;

    const [moved] = list.splice(index, 1);
    list.splice(targetIdx, 0, moved);

    const combinedIds =
      group === 'MAIN'
        ? [...list.map((s) => s.id), ...terminalSteps.map((s) => s.id)]
        : [...mainSteps.map((s) => s.id), ...list.map((s) => s.id)];

    setSaving(true);
    const res = await reorderRepairWorkflowSteps(combinedIds);
    setSaving(false);
    if (res.success && res.data) {
      notifyParent(res.data);
      showToast('Đã lưu thứ tự quy trình');
    } else {
      showToast(res.message || 'Không thể sắp xếp lại thứ tự');
    }
  };

  const availableMappedOptions = useMemo(
    () => MAPPED_STATUS_OPTIONS.filter((opt) => opt.group === form.stepType),
    [form.stepType]
  );

  if (!isOpen) return null;

  return (
    <div className="orders-modal-overlay wf-config-overlay" role="dialog" aria-modal="true">
      <div className="orders-modal-card wf-config-modal">
        <div className="modal-header wf-config-header">
          <div className="wf-header-title">
            <Settings2 size={18} />
            <div>
              <h3>Cấu hình quy trình sửa chữa</h3>
              <p>Tùy chỉnh các bước tiến độ nhân viên cập nhật và khách hàng theo dõi</p>
            </div>
          </div>
          <button
            type="button"
            className="close-modal-btn"
            onClick={onClose}
            disabled={saving}
            aria-label="Đóng"
          >
            <X size={20} />
          </button>
        </div>

        <div className="wf-config-body">
          {/* Live Customer Stepper Preview */}
          <div className="wf-preview-card">
            <div className="wf-preview-label">
              Xem trước thanh tiến trình hiển thị cho Khách hàng ({activeMainSteps.length} bước chính)
            </div>
            <div className="wf-preview-stepper">
              {activeMainSteps.map((step, idx) => (
                <div key={step.id} className="wf-preview-node">
                  <div className="wf-preview-circle-row">
                    {idx > 0 && <span className="wf-preview-line" />}
                    <span
                      className="wf-preview-circle"
                      style={{ backgroundColor: step.color || '#3B82F6' }}
                    >
                      {idx + 1}
                    </span>
                    {idx < activeMainSteps.length - 1 && <span className="wf-preview-line" />}
                  </div>
                  <span className="wf-preview-name">{step.name}</span>
                </div>
              ))}
              {activeMainSteps.length === 0 && (
                <span className="wf-preview-empty">Chưa có bước chính nào đang bật</span>
              )}
            </div>
          </div>

          {showForm ? (
            <form onSubmit={handleSaveForm} className="wf-step-form">
              <div className="wf-form-header">
                <h4>{editingStep ? `Chỉnh sửa bước: ${editingStep.name}` : 'Thêm bước quy trình mới'}</h4>
                <button
                  type="button"
                  className="wf-btn-ghost"
                  onClick={() => {
                    setShowForm(false);
                    setEditingStep(null);
                  }}
                >
                  <RotateCcw size={14} />
                  Quay lại danh sách
                </button>
              </div>

              <div className="wf-form-grid">
                <div className="form-group">
                  <label>Tên bước quy trình *</label>
                  <input
                    type="text"
                    required
                    maxLength={120}
                    placeholder="VD: Chờ linh kiện, Đang kiểm tra, Hoàn thành..."
                    value={form.name}
                    onChange={(e) => setForm({ ...form, name: e.target.value })}
                  />
                </div>

                <div className="form-group">
                  <label>Loại bước *</label>
                  <select
                    value={form.stepType}
                    onChange={(e) => {
                      const nextType = e.target.value as RepairWorkflowStepType;
                      const firstMapped = MAPPED_STATUS_OPTIONS.find((o) => o.group === nextType);
                      setForm({
                        ...form,
                        stepType: nextType,
                        mappedStatus: firstMapped ? firstMapped.value : form.mappedStatus,
                      });
                    }}
                  >
                    <option value="MAIN">Quy trình chính (Hiển thị trên thanh tiến độ)</option>
                    <option value="TERMINAL">Trạng thái ngoại lệ / Kết thúc (Đã hủy, Đã trả hàng...)</option>
                  </select>
                </div>

                <div className="form-group">
                  <label>Nhóm trạng thái hệ thống *</label>
                  <select
                    value={form.mappedStatus}
                    onChange={(e) => setForm({ ...form, mappedStatus: e.target.value })}
                  >
                    {availableMappedOptions.map((opt) => (
                      <option key={opt.value} value={opt.value}>
                        {opt.label}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="form-group">
                  <label>Màu hiển thị</label>
                  <div className="wf-color-picker-row">
                    {COLOR_PRESETS.map((hex) => (
                      <button
                        key={hex}
                        type="button"
                        className={`wf-color-swatch ${form.color?.toUpperCase() === hex ? 'selected' : ''}`}
                        style={{ backgroundColor: hex }}
                        onClick={() => setForm({ ...form, color: hex })}
                        title={hex}
                      />
                    ))}
                    <input
                      type="color"
                      className="wf-color-native"
                      value={form.color || '#3B82F6'}
                      onChange={(e) => setForm({ ...form, color: e.target.value })}
                    />
                  </div>
                </div>
              </div>

              <div className="form-group">
                <label>Mô tả chi tiết (Hiển thị cho khách hàng)</label>
                <textarea
                  rows={2}
                  placeholder="Giải thích ngắn gọn nội dung công việc ở bước này..."
                  value={form.description || ''}
                  onChange={(e) => setForm({ ...form, description: e.target.value })}
                />
              </div>

              <div className="form-group-checkbox" style={{ marginTop: '6px' }}>
                <input
                  type="checkbox"
                  id="wf-step-active"
                  checked={form.active ?? true}
                  onChange={(e) => setForm({ ...form, active: e.target.checked })}
                />
                <label htmlFor="wf-step-active">Kích hoạt bước này trong quy trình áp dụng</label>
              </div>

              <div className="wf-form-actions">
                <button
                  type="button"
                  className="btn-cancel"
                  disabled={saving}
                  onClick={() => {
                    setShowForm(false);
                    setEditingStep(null);
                  }}
                >
                  Hủy
                </button>
                <button type="submit" className="btn-submit" disabled={saving}>
                  <Save size={14} />
                  {saving ? 'Đang lưu...' : editingStep ? 'Lưu thay đổi' : 'Thêm bước'}
                </button>
              </div>
            </form>
          ) : loading ? (
            <div className="wf-loading">Đang tải cấu hình quy trình sửa chữa...</div>
          ) : (
            <div className="wf-sections">
              {/* MAIN STEPS */}
              <div className="wf-section">
                <div className="wf-section-header">
                  <div>
                    <h4>1. Quy trình sửa chữa chính ({mainSteps.length} bước)</h4>
                    <span>Sắp xếp theo thứ tự thực hiện từ tiếp nhận đến hoàn tất</span>
                  </div>
                  <button
                    type="button"
                    className="wf-btn-add"
                    onClick={() => handleOpenCreate('MAIN')}
                    disabled={saving}
                  >
                    <Plus size={14} />
                    Thêm bước
                  </button>
                </div>

                <div className="wf-step-list">
                  {mainSteps.map((step, idx) => (
                    <div key={step.id} className={`wf-step-row ${!step.active ? 'inactive' : ''}`}>
                      <div className="wf-step-left">
                        <span
                          className="wf-step-index"
                          style={{ backgroundColor: step.color || '#3B82F6' }}
                        >
                          {idx + 1}
                        </span>
                        <div className="wf-step-info">
                          <div className="wf-step-title-row">
                            <span className="wf-step-name">{step.name}</span>
                            <span className="wf-step-mapped-tag">{step.mappedStatus}</span>
                            {!step.active && <span className="wf-step-off-tag">Đang tắt</span>}
                            {(step.orderCount ?? 0) > 0 && (
                              <span className="wf-step-count-tag">{step.orderCount} đơn</span>
                            )}
                          </div>
                          {step.description && (
                            <p className="wf-step-desc">{step.description}</p>
                          )}
                        </div>
                      </div>

                      <div className="wf-step-actions">
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Di chuyển lên"
                          disabled={saving || idx === 0}
                          onClick={() => handleMove('MAIN', idx, -1)}
                        >
                          <ArrowUp size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Di chuyển xuống"
                          disabled={saving || idx === mainSteps.length - 1}
                          onClick={() => handleMove('MAIN', idx, 1)}
                        >
                          <ArrowDown size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title={step.active ? 'Tạm tắt bước này' : 'Bật lại bước này'}
                          disabled={saving}
                          onClick={() => handleToggleActive(step)}
                        >
                          {step.active ? <Eye size={14} /> : <EyeOff size={14} />}
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Chỉnh sửa"
                          disabled={saving}
                          onClick={() => handleOpenEdit(step)}
                        >
                          <Edit2 size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn danger"
                          title="Xóa bước"
                          disabled={saving}
                          onClick={() => handleDelete(step)}
                        >
                          <Trash2 size={14} />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              {/* TERMINAL STEPS */}
              <div className="wf-section">
                <div className="wf-section-header">
                  <div>
                    <h4>2. Trạng thái kết thúc / ngoại lệ ({terminalSteps.length})</h4>
                    <span>Áp dụng cho đơn đã hủy, đã trả hàng hoặc các trạng thái dừng đặc biệt</span>
                  </div>
                  <button
                    type="button"
                    className="wf-btn-add secondary"
                    onClick={() => handleOpenCreate('TERMINAL')}
                    disabled={saving}
                  >
                    <Plus size={14} />
                    Thêm trạng thái
                  </button>
                </div>

                <div className="wf-step-list">
                  {terminalSteps.map((step, idx) => (
                    <div key={step.id} className={`wf-step-row terminal ${!step.active ? 'inactive' : ''}`}>
                      <div className="wf-step-left">
                        <span
                          className="wf-step-dot"
                          style={{ backgroundColor: step.color || '#EF4444' }}
                        />
                        <div className="wf-step-info">
                          <div className="wf-step-title-row">
                            <span className="wf-step-name">{step.name}</span>
                            <span className="wf-step-mapped-tag">{step.mappedStatus}</span>
                            {!step.active && <span className="wf-step-off-tag">Đang tắt</span>}
                            {(step.orderCount ?? 0) > 0 && (
                              <span className="wf-step-count-tag">{step.orderCount} đơn</span>
                            )}
                          </div>
                          {step.description && (
                            <p className="wf-step-desc">{step.description}</p>
                          )}
                        </div>
                      </div>

                      <div className="wf-step-actions">
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Di chuyển lên"
                          disabled={saving || idx === 0}
                          onClick={() => handleMove('TERMINAL', idx, -1)}
                        >
                          <ArrowUp size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Di chuyển xuống"
                          disabled={saving || idx === terminalSteps.length - 1}
                          onClick={() => handleMove('TERMINAL', idx, 1)}
                        >
                          <ArrowDown size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title={step.active ? 'Tạm tắt' : 'Bật lại'}
                          disabled={saving}
                          onClick={() => handleToggleActive(step)}
                        >
                          {step.active ? <Eye size={14} /> : <EyeOff size={14} />}
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn"
                          title="Chỉnh sửa"
                          disabled={saving}
                          onClick={() => handleOpenEdit(step)}
                        >
                          <Edit2 size={14} />
                        </button>
                        <button
                          type="button"
                          className="wf-icon-btn danger"
                          title="Xóa"
                          disabled={saving}
                          onClick={() => handleDelete(step)}
                        >
                          <Trash2 size={14} />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div className="wf-hint-banner">
                <AlertTriangle size={14} />
                <span>
                  Thay đổi quy trình sẽ tự động cập nhật giao diện cập nhật trạng thái của nhân viên và thanh tiến trình theo dõi của khách hàng.
                </span>
              </div>
            </div>
          )}
        </div>

        <div className="modal-actions-footer wf-config-footer">
          <button type="button" className="btn-submit" onClick={onClose}>
            <CheckCircle2 size={15} />
            Hoàn tất
          </button>
        </div>
      </div>
    </div>
  );
};
