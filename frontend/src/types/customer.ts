import type { RepairWorkflowStep } from './workflow';

export type CustomerType = 'INDIVIDUAL' | 'COMPANY';

export interface Customer {
  id: string;
  customerCode: string;
  customerName: string;
  type: CustomerType;
  phone?: string | null;
  email?: string | null;
  address?: string | null;
  taxCode?: string | null;
  notes?: string | null;
  active: boolean;
  createdAt?: string | null;
  updatedAt?: string | null;
}

export interface CustomerRequest {
  customerName: string;
  type: CustomerType;
  phone?: string | null;
  email?: string | null;
  address?: string | null;
  taxCode?: string | null;
  notes?: string | null;
}

export interface CustomerPageResponse {
  content: Customer[];
  number: number;
  size: number;
  totalElements: number;
  totalPages: number;
  last: boolean;
}

export interface CustomerFilterParams {
  keyword?: string;
  active?: boolean | null;
  type?: CustomerType | '';
  page?: number;
  size?: number;
}

export interface CustomerAccount {
  id: string;
  userId: string;
  customerId: string;
  username: string;
  contactName: string;
  phone?: string | null;
  email?: string | null;
  active: boolean;
  mustChangePassword: boolean;
  createdAt?: string | null;
  googleLinked?: boolean;
  hasPassword?: boolean;
}

export interface CustomerMergeResponse {
  targetCustomer: Customer;
  mergedSourceCustomerId: string;
  movedOrders: number;
  movedAccounts: number;
  movedRepairRequests: number;
  movedFeedbacks: number;
  movedQuotations: number;
  movedInverters: number;
}

export interface CreateCustomerAccountRequest {
  username: string;
  password: string;
  contactName: string;
  phone?: string | null;
  email?: string | null;
  mustChangePassword?: boolean;
}

export interface CustomerAccountCreatedResponse {
  account: CustomerAccount;
  plainPassword: string;
  shareableMessage: string;
}

export interface ResetCustomerPasswordRequest {
  newPassword: string;
}

export interface CustomerDeviceResponse {
  id: string;
  deviceName: string;
  deviceType?: string | null;
  modelName?: string | null;
  model?: string | null;
  serialNumber?: string | null;
  description?: string | null;
  issueDescription?: string | null;
  status: string;
  statusLabel?: string | null;
  friendlyStatus?: string | null;
  underWarranty?: boolean;
  symptom?: string | null;
}

export interface CustomerUpdateResponse {
  id: string;
  title: string;
  content: string;
  message?: string;
  statusAtTime?: string | null;
  statusAtUpdate?: string | null;
  publishedAt: string;
  workflowStepId?: string | null;
  workflowStepKey?: string | null;
  workflowStepName?: string | null;
  workflowStepColor?: string | null;
  media?: CustomerMediaResponse[];
}

export interface CustomerMediaResponse {
  id: string;
  mediaId?: string;
  fileUrl: string;
  mediaUrl?: string;
  caption?: string | null;
  mediaType?: string | null;
  publishedAt: string;
  timelineId?: string | null;
  workflowStepId?: string | null;
}

export interface CustomerOrderResponse {
  id: string;
  orderCode: string;
  orderTitle: string;
  deviceName?: string | null;
  deviceType?: string | null;
  serialNumber?: string | null;
  description?: string | null;
  status: string;
  statusLabel?: string;
  friendlyStatus: string;
  workflowStepId?: string | null;
  workflowStepKey?: string | null;
  workflowStepName?: string | null;
  workflowStepColor?: string | null;
  workflowStepType?: 'MAIN' | 'TERMINAL' | string | null;
  confirmationStatus?: string | null;
  quotationId?: string | null;
  quoteCode?: string | null;
  deviceCount?: number;
  devicesCount: number;
  receivedAt?: string | null;
  receivedDate: string;
  estimatedDone?: string | null;
  expectedDeliveryDate?: string | null;
  completedAt?: string | null;
  deliveredAt?: string | null;
  underWarranty?: boolean;
  updatedAt: string;
}

export interface CustomerOrderDetailResponse {
  id: string;
  orderCode: string;
  orderTitle: string;
  deviceName?: string | null;
  deviceType?: string | null;
  serialNumber?: string | null;
  description?: string | null;
  status: string;
  statusLabel?: string;
  friendlyStatus: string;
  workflowStepId?: string | null;
  workflowStepKey?: string | null;
  workflowStepName?: string | null;
  workflowStepColor?: string | null;
  workflowStepType?: 'MAIN' | 'TERMINAL' | string | null;
  workflowSteps?: RepairWorkflowStep[];
  confirmationStatus?: string | null;
  quotationId?: string | null;
  quoteCode?: string | null;
  receivedAt?: string | null;
  receivedDate: string;
  estimatedDone?: string | null;
  expectedDeliveryDate?: string | null;
  completedAt?: string | null;
  deliveredAt?: string | null;
  underWarranty?: boolean;
  assignedTechnicianName?: string | null;
  assignedTechnicianCode?: string | null;
  receivedByName?: string | null;
  updatedAt?: string;
  devices: CustomerDeviceResponse[];
  updates: CustomerUpdateResponse[];
  media: CustomerMediaResponse[];
}

export interface PortalTrackRequest {
  orderCode: string;
  phone: string;
}

export interface PublicInverterLookupResponse {
  serialNumber: string;
  deviceName?: string | null;
  deviceType?: string | null;
  underWarranty?: boolean;
  warrantyExpiry?: string | null;
  description?: string | null;
  customerName?: string | null;
  latestOrder?: CustomerOrderDetailResponse | null;
  repairHistory: CustomerOrderResponse[];
  totalRepairCount: number;
}

export interface PublishCustomerUpdateRequest {
  deviceId?: string | null;
  title: string;
  content?: string;
  message?: string;
}

export interface PublishCustomerMediaRequest {
  mediaId: string;
  caption?: string | null;
}

export interface CustomerChangePasswordRequest {
  currentPassword: string;
  newPassword: string;
  confirmPassword: string;
}

export interface CustomerAccountProfileResponse {
  userId: string;
  username: string;
  contactName: string;
  phone?: string | null;
  email?: string | null;
  avatarUrl?: string | null;
  customerId: string;
  customerCode: string;
  customerName: string;
  companyAddress?: string | null;
  companyTaxCode?: string | null;
  hasPassword?: boolean;
  googleLinked?: boolean;
  googleEmail?: string | null;
}

export interface CustomerWarrantyDeviceResponse {
  deviceId: string;
  orderId: string;
  orderCode: string;
  warrantyCode: string;
  deviceName: string;
  deviceType?: string | null;
  serialNumber?: string | null;
  description?: string | null;
  status: string;
  statusLabel: string;
  warrantyStartDate?: string | null;
  warrantyExpiry?: string | null;
  daysRemaining?: number | null;
  warrantyMonths?: number | null;
  warrantyPackageLabel?: string | null;
  deliveredAt?: string | null;
  completedAt?: string | null;
  receivedAt?: string | null;
}

export interface UpdateCustomerAccountProfileRequest {
  contactName: string;
  phone?: string;
  email?: string;
}

export interface CreateCustomerFeedbackPortalRequest {
  orderCode?: string;
  deviceModel?: string | null;
  rating: number;
  type: 'SERVICE_QUALITY' | 'WARRANTY_ISSUE' | 'SUGGESTION';
  typeName?: string;
  tags?: string[];
  content: string;
  images?: string[];
  isUrgent?: boolean;
  preferredChannel?: 'IN_APP_CHAT' | 'EMAIL' | 'ZALO' | 'PORTAL';
  contactEmail?: string;
  contactPhone?: string;
}



