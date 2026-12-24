package com.suachuabientan.system_internal.modules.customer.dto;

import lombok.Builder;
import lombok.Data;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Data
@Builder
public class CustomerFeedbackReplyResponse {
    private UUID id;
    private UUID feedbackId;
    private String senderType;
    private UUID senderUserId;
    private String senderName;
    private String message;
    private List<String> channels;
    private String emailRecipient;
    private String emailStatus;
    private String emailError;
    private String zaloPhone;
    private String zaloStatus;
    private String zaloDeepLink;
    private UUID chatConversationId;
    private UUID chatMessageId;
    private String chatStatus;
    private Instant createdAt;
}
