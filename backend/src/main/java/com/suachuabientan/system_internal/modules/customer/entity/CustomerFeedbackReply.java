package com.suachuabientan.system_internal.modules.customer.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

import java.util.UUID;

@Entity
@Table(name = "customer_feedback_replies")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CustomerFeedbackReply extends BaseEntity {

    @Column(name = "feedback_id", nullable = false)
    private UUID feedbackId;

    @Column(name = "sender_type", nullable = false, length = 20)
    @Builder.Default
    private String senderType = "STAFF";

    @Column(name = "sender_user_id")
    private UUID senderUserId;

    @Column(name = "sender_name", nullable = false, length = 150)
    private String senderName;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String message;

    @Column(nullable = false, length = 120)
    @Builder.Default
    private String channels = "PORTAL";

    @Column(name = "email_recipient", length = 254)
    private String emailRecipient;

    @Column(name = "email_status", nullable = false, length = 20)
    @Builder.Default
    private String emailStatus = "NOT_SENT";

    @Column(name = "email_error", columnDefinition = "TEXT")
    private String emailError;

    @Column(name = "zalo_phone", length = 50)
    private String zaloPhone;

    @Column(name = "zalo_status", nullable = false, length = 20)
    @Builder.Default
    private String zaloStatus = "NOT_SENT";

    @Column(name = "zalo_deep_link", length = 500)
    private String zaloDeepLink;

    @Column(name = "chat_conversation_id")
    private UUID chatConversationId;

    @Column(name = "chat_message_id")
    private UUID chatMessageId;

    @Column(name = "chat_status", nullable = false, length = 20)
    @Builder.Default
    private String chatStatus = "NOT_SENT";
}
