import type { UserInfo } from '../mockData';

export interface RepairMedia {
  id: string;
  imageUrl: string;
  mediaType: 'IMAGE' | 'VIDEO' | 'DOCUMENT' | string;
  caption?: string;
  uploadedAt?: string;
  timelineId?: string | null;
  workflowStepId?: string | null;
}

export interface RepairDevice {
  id?: string;
  deviceName: string;
  deviceType?: string;
  serialNumber?: string;
  underWarranty: boolean;
  warrantyExpiry?: string;
  description?: string;
  status?: string;
  assignedTo?: {
    id: string;
    fullName: string;
  };
}

export interface RepairOrder {
  id: string;
  orderCode: string;
  deviceName: string;
  customerId?: string | null;
  customerName: string;
  customerPhone?: string;
  serialNumber?: string;
  status: string;
  workflowStepId?: string | null;
  workflowStepKey?: string | null;
  workflowStepName?: string | null;
  workflowStepColor?: string | null;
  workflowStepType?: 'MAIN' | 'TERMINAL' | string | null;
  confirmationStatus?: string | null;
  createdAt: string;
  updatedAt?: string;
  description?: string;
  notes?: string;
  images: RepairMedia[];
  devices: RepairDevice[];
  assignees: { id: string; fullName: string }[];
}

export interface Employee {
  id: string;
  username: string;
  fullName: string;
  role: string;
  employeeCode?: string;
}

export interface TimelineEvent {
  id: string;
  status?: string;
  action?: string;
  note?: string;
  changedByName?: string;
  changedAt?: string;
  createdAt?: string;
  workflowStepId?: string | null;
  workflowStepKey?: string | null;
  workflowStepName?: string | null;
  statusCode?: string | null;
  media?: RepairMedia[];
  performedBy?: {
    id: string;
    fullName: string;
    employeeCode?: string;
    avatarUrl?: string;
  };
}


export interface RepairOrderStats {
  totalOrders: number;
  pendingOrders: number;
  checkingOrders: number;
  inProgressOrders: number;
  completedOrders: number;
  deliveredOrders: number;
  cancelledOrders: number;
  returnedOrders: number;
  byStatus: Record<string, number>;
}

export interface OrdersTabProps {
  showToast: (msg: string) => void;
  currentUser?: UserInfo | null;
}

/**
 * Trả về true chỉ khi đơn đang ở bước kiểm tra/sửa chữa và có trạng thái
 * confirmationStatus === 'PENDING_CUSTOMER' rõ ràng từ backend.
 */
export function isOrderAwaitingCustomerConfirmation(order: {
  status?: string | null;
  confirmationStatus?: string | null;
}): boolean {
  const status = (order.status || '').trim().toUpperCase();
  if (
    !status ||
    status === 'PENDING' ||
    status === 'WAITING_FOR_CHECK' ||
    status === 'COMPLETED' ||
    status === 'DELIVERED' ||
    status === 'CANCELLED' ||
    status === 'RETURNED'
  ) {
    return false;
  }
  const confirmationStatus = (order.confirmationStatus || '').trim().toUpperCase();
  return confirmationStatus === 'PENDING_CUSTOMER';
}
