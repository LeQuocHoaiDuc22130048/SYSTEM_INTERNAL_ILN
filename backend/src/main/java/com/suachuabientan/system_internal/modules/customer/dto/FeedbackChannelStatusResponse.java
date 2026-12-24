package com.suachuabientan.system_internal.modules.customer.dto;

public record FeedbackChannelStatusResponse(
        boolean emailConfigured,
        String mailFrom,
        String zaloMode,
        boolean supportChatEnabled,
        String supportEmail,
        String zaloUrl
) {
}
