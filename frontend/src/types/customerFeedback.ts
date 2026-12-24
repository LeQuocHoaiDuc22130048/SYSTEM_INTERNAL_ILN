export type FeedbackType = 'SERVICE_QUALITY' | 'WARRANTY_ISSUE' | 'SUGGESTION';

export type FeedbackStatus = 'PENDING' | 'IN_PROGRESS' | 'RESOLVED';

export type FeedbackChannel = 'PORTAL' | 'EMAIL' | 'ZALO' | 'IN_APP_CHAT';

export interface CustomerFeedbackReply {
  id: string;
  feedbackId: string;
  senderType: 'STAFF' | 'CUSTOMER' | string;
  senderUserId?: string | null;
  senderName: string;
  message: string;
  channels: FeedbackChannel[];
  emailRecipient?: string | null;
  emailStatus: 'NOT_SENT' | 'SENT' | 'FAILED' | string;
  emailError?: string | null;
  zaloPhone?: string | null;
  zaloStatus: 'NOT_SENT' | 'OPENED_ZALO' | 'SENT' | 'FAILED' | string;
  zaloDeepLink?: string | null;
  chatConversationId?: string | null;
  chatMessageId?: string | null;
  chatStatus: 'NOT_SENT' | 'SENT' | 'FAILED' | string;
  createdAt: string;
}

export interface FeedbackChannelStatus {
  emailConfigured: boolean;
  mailFrom?: string | null;
  zaloMode: string;
  supportChatEnabled: boolean;
  supportEmail?: string | null;
  zaloUrl?: string | null;
}

export interface CustomerFeedback {
  id: string;
  orderCode: string;
  customerId?: string | null;
  customerName: string;
  customerPhone?: string;
  customerEmail?: string;
  customerCode?: string;
  deviceModel?: string;
  rating: number; // 1 - 5
  type: FeedbackType;
  typeName: string;
  tags: string[];
  content: string;
  images?: string[];
  status: FeedbackStatus;
  statusName: string;
  createdAt: string;
  reply?: string | null;
  replyAt?: string | null;
  repliedBy?: string | null;
  preferredChannel?: FeedbackChannel;
  lastReplyChannels?: FeedbackChannel[];
  replies?: CustomerFeedbackReply[];
  latestZaloDeepLink?: string | null;
  latestZaloMessage?: string | null;
  isUrgent: boolean;
}

export interface ReplyFeedbackPayload {
  feedbackId: string;
  status: FeedbackStatus;
  reply: string;
  repliedBy?: string;
  channels?: FeedbackChannel[];
  overrideEmail?: string;
  overridePhone?: string;
}
