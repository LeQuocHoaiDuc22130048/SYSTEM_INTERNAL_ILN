export type ServiceRequestStatus =
  | 'PENDING'
  | 'CONFIRMED'
  | 'IN_PROGRESS'
  | 'COMPLETED'
  | 'REJECTED'
  | 'CANCELLED';

export interface ServiceRequest {
  id: string;
  requestCode: string;
  customerId: string;
  customerUserId?: string | null;
  customerName: string;
  customerPhone?: string | null;
  serviceCatalogId?: string | null;
  serviceCode?: string | null;
  serviceTitle: string;
  equipmentScope?: string | null;
  preferredSchedule?: string | null;
  serviceAddress?: string | null;
  notes: string;
  priority: 'NORMAL' | 'URGENT' | string;
  urgent: boolean;
  status: ServiceRequestStatus;
  statusLabel: string;
  assignedTo?: string | null;
  assignedToName?: string | null;
  handledBy?: string | null;
  handledByName?: string | null;
  handledAt?: string | null;
  adminNote?: string | null;
  rejectionReason?: string | null;
  createdAt: string;
  updatedAt?: string;
}

export interface CreateServiceRequestPayload {
  serviceCatalogId?: string;
  serviceCode?: string;
  serviceTitle?: string;
  equipmentScope?: string;
  preferredSchedule?: string;
  serviceAddress?: string;
  notes: string;
  priority?: 'NORMAL' | 'URGENT';
  contactPhone?: string;
}

export interface UpdateServiceRequestStatusPayload {
  status: ServiceRequestStatus;
  assignedTo?: string | null;
  adminNote?: string;
  rejectionReason?: string;
  preferredSchedule?: string;
}

export interface ServiceRequestSummary {
  total: number;
  pending: number;
  confirmed: number;
  inProgress: number;
  completed: number;
  rejected: number;
  cancelled: number;
  urgentPending: number;
}
