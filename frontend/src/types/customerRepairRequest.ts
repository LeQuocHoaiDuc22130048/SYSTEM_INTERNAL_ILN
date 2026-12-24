export type CustomerRepairRequestStatus =
  | 'PENDING'
  | 'APPROVED'
  | 'REJECTED'
  | 'CANCELLED';

export interface CustomerRepairRequest {
  id: string;
  requestCode: string;
  customerId: string;
  customerUserId?: string | null;
  customerName: string;
  customerPhone?: string | null;
  deviceName: string;
  deviceType?: string | null;
  serialNumber?: string | null;
  issueDescription: string;
  images: string[];
  priority: 'NORMAL' | 'URGENT' | string;
  urgent: boolean;
  status: CustomerRepairRequestStatus;
  statusLabel: string;
  reviewedBy?: string | null;
  reviewedByName?: string | null;
  reviewedAt?: string | null;
  reviewNote?: string | null;
  rejectionReason?: string | null;
  linkedOrderId?: string | null;
  linkedOrderCode?: string | null;
  createdAt: string;
  updatedAt?: string;
}

export interface CreateCustomerRepairRequestPayload {
  deviceName: string;
  deviceType?: string;
  serialNumber?: string;
  issueDescription: string;
  priority?: 'NORMAL' | 'URGENT';
  images?: string[];
  contactPhone?: string;
}

export interface ReviewCustomerRepairRequestPayload {
  approved: boolean;
  rejectionReason?: string;
  reviewNote?: string;
  assignedTo?: string | null;
}

export interface CustomerRepairRequestSummary {
  total: number;
  pending: number;
  approved: number;
  rejected: number;
  cancelled: number;
}
