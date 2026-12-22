package com.suachuabientan.system_internal.modules.auth.dto.response;

import java.util.List;
import java.util.UUID;

public record BulkUpdateUserPermissionsResponse(
        int updatedCount,
        int skippedCount,
        List<UUID> updatedUserIds,
        List<SkippedUserItem> skippedUsers
) {
    public record SkippedUserItem(
            UUID userId,
            String fullName,
            String reason
    ) {}
}
