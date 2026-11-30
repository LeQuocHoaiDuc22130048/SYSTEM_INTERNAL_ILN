export type RepairWorkflowStepType = 'MAIN' | 'TERMINAL';

export type RepairSystemStatus =
  | 'PENDING'
  | 'WAITING_FOR_CHECK'
  | 'CHECKING'
  | 'CHECKED'
  | 'IN_PROGRESS'
  | 'COMPLETED'
  | 'DELIVERED'
  | 'CANCELLED'
  | 'RETURNED';

export interface RepairWorkflowStep {
  id: string;
  stepKey: string;
  name: string;
  description?: string | null;
  stepType: RepairWorkflowStepType;
  mappedStatus: RepairSystemStatus | string;
  displayOrder: number;
  color: string;
  icon: string;
  active: boolean;
  isSystem?: boolean;
  orderCount?: number;
}

export interface SaveRepairWorkflowStepRequest {
  stepKey?: string;
  name: string;
  description?: string;
  stepType: RepairWorkflowStepType;
  mappedStatus: RepairSystemStatus | string;
  displayOrder?: number;
  color?: string;
  icon?: string;
  active?: boolean;
}

export const MAPPED_STATUS_OPTIONS: { value: RepairSystemStatus; label: string; group: RepairWorkflowStepType }[] = [
  { value: 'PENDING', label: 'Chưa kiểm tra (Mới tiếp nhận)', group: 'MAIN' },
  { value: 'CHECKING', label: 'Đang kiểm tra / Chẩn đoán', group: 'MAIN' },
  { value: 'IN_PROGRESS', label: 'Đang sửa chữa', group: 'MAIN' },
  { value: 'COMPLETED', label: 'Hoàn thành sửa chữa', group: 'MAIN' },
  { value: 'DELIVERED', label: 'Có thể hoàn thành / Bàn giao', group: 'MAIN' },
  { value: 'CANCELLED', label: 'Đã hủy đơn', group: 'TERMINAL' },
  { value: 'RETURNED', label: 'Đã trả hàng', group: 'TERMINAL' },
];

export const DEFAULT_WORKFLOW_STEPS: RepairWorkflowStep[] = [
  {
    id: 'a1000000-0000-4000-8000-000000000001',
    stepKey: 'PENDING',
    name: 'Chưa kiểm tra',
    description: 'Thiết bị mới tiếp nhận, đang chờ kỹ thuật viên kiểm tra ban đầu',
    stepType: 'MAIN',
    mappedStatus: 'PENDING',
    displayOrder: 1,
    color: '#F59E0B',
    icon: 'inbox',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000002',
    stepKey: 'CHECKING',
    name: 'Đang kiểm tra',
    description: 'Kỹ thuật viên đang đo kiểm, xác định nguyên nhân hư hỏng',
    stepType: 'MAIN',
    mappedStatus: 'CHECKING',
    displayOrder: 2,
    color: '#3B82F6',
    icon: 'search',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000003',
    stepKey: 'IN_PROGRESS',
    name: 'Đang sửa',
    description: 'Đang thay thế linh kiện và khắc phục lỗi kỹ thuật',
    stepType: 'MAIN',
    mappedStatus: 'IN_PROGRESS',
    displayOrder: 3,
    color: '#8B5CF6',
    icon: 'wrench',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000004',
    stepKey: 'COMPLETED',
    name: 'Hoàn thành',
    description: 'Đã hoàn thành sửa chữa và kiểm thử vận hành thiết bị',
    stepType: 'MAIN',
    mappedStatus: 'COMPLETED',
    displayOrder: 4,
    color: '#10B981',
    icon: 'check-circle',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000005',
    stepKey: 'READY_TO_COMPLETE',
    name: 'Có thể hoàn thành',
    description: 'Thiết bị sẵn sàng hoàn tất và bàn giao cho khách hàng',
    stepType: 'MAIN',
    mappedStatus: 'DELIVERED',
    displayOrder: 5,
    color: '#0D9488',
    icon: 'package-check',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000101',
    stepKey: 'CANCELLED',
    name: 'Đã hủy',
    description: 'Đơn sửa chữa đã hủy xử lý',
    stepType: 'TERMINAL',
    mappedStatus: 'CANCELLED',
    displayOrder: 100,
    color: '#EF4444',
    icon: 'x-circle',
    active: true,
    isSystem: true,
  },
  {
    id: 'a1000000-0000-4000-8000-000000000102',
    stepKey: 'RETURNED',
    name: 'Đã trả hàng',
    description: 'Đã hoàn trả thiết bị cho khách hàng',
    stepType: 'TERMINAL',
    mappedStatus: 'RETURNED',
    displayOrder: 101,
    color: '#EC4899',
    icon: 'rotate-ccw',
    active: true,
    isSystem: true,
  },
];
