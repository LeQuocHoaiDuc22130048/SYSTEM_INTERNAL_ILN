package com.suachuabientan.system_internal.modules.notification.dto.response;

import com.suachuabientan.system_internal.modules.notification.enums.SystemAnnouncementAudience;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record SystemAnnouncementResponse(
        UUID id,
        String title,
        String body,
        SystemAnnouncementAudience audience,
        List<String> targetRoles,
        boolean pushEnabled,
        String status,
        int sentCount,
        long deliveredCount,
        long readCount,
        Instant sentAt,
        String createdByName,
        String updatedByName,
        Instant createdAt,
        Instant updatedAt
) {
}
