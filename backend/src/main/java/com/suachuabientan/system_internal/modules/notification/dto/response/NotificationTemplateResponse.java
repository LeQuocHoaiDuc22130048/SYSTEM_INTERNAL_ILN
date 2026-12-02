package com.suachuabientan.system_internal.modules.notification.dto.response;

import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;

import java.time.Instant;
import java.util.UUID;

public record NotificationTemplateResponse(
        UUID id,
        NotificationType type,
        String category,
        String displayName,
        String description,
        String sampleTitle,
        String sampleBody,
        String defaultTitleTemplate,
        String defaultBodyTemplate,
        String titleTemplate,
        String bodyTemplate,
        boolean enabled,
        boolean pushEnabled,
        boolean customized,
        long totalSentCount,
        Instant updatedAt
) {
}
