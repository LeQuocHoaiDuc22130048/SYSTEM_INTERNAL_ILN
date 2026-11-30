export type QuotationStatus =
  | 'DRAFT'
  | 'PENDING_APPROVAL'
  | 'SENT'
  | 'PARTIAL_APPROVED'
  | 'APPROVED'
  | 'REJECTED'
  | 'EXPIRED'
  | 'CANCELLED';

export type QuotationItemDecision = 'PENDING' | 'APPROVED' | 'REJECTED';

export type PaymentProofStatus = 'PENDING_VERIFY' | 'VERIFIED' | 'REJECTED';

export interface DiagnosedErrorDto {
  catalogId?: string | null;
  label: string;
  severity?: string;
  quantity?: number;
  unitPrice?: number | null;
  amount?: number | null;
  adjustmentNote?: string | null;
}

export interface WarrantyOptionDto {
  code: string;
  label: string;
  description?: string;
  months: number;
  fee: number;
  policyContent?: string | null;
}

export interface QuotationLineItemResponse {
  id: string;
  description: string;
  quantity: number;
  unitPrice: number;
  amount: number;
  sortOrder: number;
}

export interface QuotationItemResponse {
  id: string;
  repairOrderId: string;
  orderCode: string;
  deviceName: string;
  deviceType?: string | null;
  serialNumber?: string | null;
  diagnosedErrors: DiagnosedErrorDto[];
  lineItems: QuotationLineItemResponse[];
  baseCost: number;
  discountAmount?: number;
  warrantyOptions: WarrantyOptionDto[];
  selectedWarrantyCode?: string | null;
  selectedWarrantyLabel?: string | null;
  warrantyFee: number;
  finalAmount: number;
  decision: QuotationItemDecision;
  decisionLabel: string;
  rejectReason?: string | null;
  decidedAt?: string | null;
  orderStatus?: string | null;
  orderStatusLabel?: string | null;
  orderReceivedAt?: string | null;
  orderDescription?: string | null;
  latestInspectionNote?: string | null;
}

export interface PaymentProofResponse {
  id: string;
  quotationId: string;
  amount: number;
  transferContent: string;
  proofFileUrl: string;
  proofFileName?: string | null;
  note?: string | null;
  status: PaymentProofStatus;
  statusLabel: string;
  verifiedBy?: string | null;
  verifiedAt?: string | null;
  rejectionReason?: string | null;
  createdAt: string;
}

export interface QuotationBankInfoResponse {
  bankName: string;
  bankBin: string;
  bankAccountNumber: string;
  bankAccountHolder: string;
  transferContent: string;
  transferAmount: number;
  vietQrPayload: string;
}

export interface QuotationResponse {
  id: string;
  quoteCode: string;
  customerId: string;
  customerName: string;
  customerPhone?: string | null;
  title?: string | null;
  note?: string | null;
  status: QuotationStatus;
  statusLabel: string;
  totalEstimatedAmount: number;
  totalApprovedAmount: number;
  sentAt?: string | null;
  respondedAt?: string | null;
  expiresAt?: string | null;
  createdAt: string;
  itemCount: number;
  approvedItemCount: number;
  rejectedItemCount: number;
  pendingItemCount: number;
  bankInfo?: QuotationBankInfoResponse | null;
  items: QuotationItemResponse[];
  paymentProofs: PaymentProofResponse[];
  submittedBy?: string | null;
  submittedByName?: string | null;
  submittedForApprovalAt?: string | null;
  approvedBy?: string | null;
  approvedByName?: string | null;
  approvedAt?: string | null;
  adminRejectionReason?: string | null;
}

export interface PendingQuotationOrderResponse {
  id: string;
  orderCode: string;
  customerId?: string | null;
  customerName?: string | null;
  customerPhone?: string | null;
  deviceName: string;
  deviceType?: string | null;
  serialNumber?: string | null;
  status: string;
  statusLabel: string;
  receivedAt?: string | null;
  description?: string | null;
  latestInspectionTitle?: string | null;
  latestInspectionMessage?: string | null;
  latestInspectionAt?: string | null;
  hasInspectionReport?: boolean;
}

export interface CreateQuotationLineItemRequest {
  description: string;
  quantity: number;
  unitPrice: number;
}

export interface CreateQuotationItemRequest {
  repairOrderId: string;
  diagnosedErrors: DiagnosedErrorDto[];
  lineItems: CreateQuotationLineItemRequest[];
  warrantyOptions?: WarrantyOptionDto[];
  discountAmount?: number;
}

export interface CreateQuotationRequest {
  customerId?: string;
  title?: string;
  note?: string;
  expiresAt?: string;
  sendImmediately?: boolean;
  items: CreateQuotationItemRequest[];
}

export interface UpdateQuotationRequest {
  title?: string;
  note?: string;
  expiresAt?: string;
  sendImmediately?: boolean;
  resendToCustomer?: boolean;
  items: CreateQuotationItemRequest[];
}

export interface QuotationItemDecisionRequest {
  quotationItemId: string;
  decision: QuotationItemDecision;
  selectedWarrantyCode?: string;
  rejectReason?: string;
}

export interface RespondQuotationRequest {
  items: QuotationItemDecisionRequest[];
}

export interface RepairServiceCatalogItem {
  id: string;
  code: string;
  name: string;
  category: 'TECHNICAL_FAULT' | 'PART' | 'LABOR' | string;
  powerTier: 'ALL' | 'LT_10KW' | '10_50KW' | 'GT_50KW' | string;
  severity: 'LOW' | 'MEDIUM' | 'HIGH' | 'CRITICAL' | string;
  defaultPrice: number;
  unit: string;
  keywords?: string | null;
  excludedKeywords?: string | null;
  description?: string | null;
  isActive: boolean;
  sortOrder: number;
  updatedAt?: string | null;
}

export interface RepairServiceCatalogRequest {
  code?: string;
  name: string;
  category?: string;
  powerTier?: string;
  severity?: string;
  defaultPrice: number;
  unit?: string;
  keywords?: string;
  excludedKeywords?: string;
  description?: string;
  isActive?: boolean;
  sortOrder?: number;
}

export interface RepairWarrantyPackageItem {
  id: string;
  code: string;
  label: string;
  description?: string | null;
  policyContent?: string | null;
  months: number;
  defaultFee: number;
  isDefault: boolean;
  isActive: boolean;
  sortOrder: number;
}

export interface RepairWarrantyPackageRequest {
  code?: string;
  label: string;
  description?: string;
  policyContent?: string;
  months: number;
  defaultFee: number;
  isDefault?: boolean;
  isActive?: boolean;
  sortOrder?: number;
}
