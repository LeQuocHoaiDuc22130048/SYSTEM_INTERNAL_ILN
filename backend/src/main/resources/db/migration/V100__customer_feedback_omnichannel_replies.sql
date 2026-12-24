-- V100: Phản hồi khách hàng đa kênh (Email, Zalo, Chat trực tiếp) & Nhật ký nhiều lượt trả lời

ALTER TABLE customer_feedbacks
    ADD COLUMN IF NOT EXISTS customer_email VARCHAR(254),
    ADD COLUMN IF NOT EXISTS preferred_channel VARCHAR(30) NOT NULL DEFAULT 'IN_APP_CHAT',
    ADD COLUMN IF NOT EXISTS last_reply_channels VARCHAR(120);

CREATE TABLE IF NOT EXISTS customer_feedback_replies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    feedback_id UUID NOT NULL REFERENCES customer_feedbacks(id) ON DELETE CASCADE,
    sender_type VARCHAR(20) NOT NULL DEFAULT 'STAFF',
    sender_user_id UUID,
    sender_name VARCHAR(150) NOT NULL,
    message TEXT NOT NULL,
    channels VARCHAR(120) NOT NULL DEFAULT 'PORTAL',
    email_recipient VARCHAR(254),
    email_status VARCHAR(20) NOT NULL DEFAULT 'NOT_SENT',
    email_error TEXT,
    zalo_phone VARCHAR(50),
    zalo_status VARCHAR(20) NOT NULL DEFAULT 'NOT_SENT',
    zalo_deep_link VARCHAR(500),
    chat_conversation_id UUID,
    chat_message_id UUID,
    chat_status VARCHAR(20) NOT NULL DEFAULT 'NOT_SENT',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_by UUID,
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMP WITH TIME ZONE
);

CREATE INDEX IF NOT EXISTS idx_customer_feedback_replies_feedback
    ON customer_feedback_replies (feedback_id, created_at ASC)
    WHERE is_deleted = FALSE;
