package com.suachuabientan.system_internal.modules.customer.dto;

import com.suachuabientan.system_internal.modules.messaging.dto.response.MessageResponse;

public record AskSupportFaqResponse(
        SupportChatFaqResponse faq,
        MessageResponse customerMessage,
        MessageResponse autoReplyMessage
) {}
