package com.suachuabientan.system_internal.modules.notification.dto.response;

import java.time.Instant;
import java.util.UUID;

public record AdminNotificationItemResponse(
        UUID id,
        UUID recipientId,
        String recipientName,
        String recipientUsername,
        String recipientRole,
        String type,
        String typeDisplayName,
        String title,
        String body,
        String refType,
        String refId,
        boolean isRead,
        Instant createdAt,
        Instant updatedAt
) {
}
