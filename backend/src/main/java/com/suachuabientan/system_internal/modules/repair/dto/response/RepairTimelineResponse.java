package com.suachuabientan.system_internal.modules.repair.dto.response;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record RepairTimelineResponse(
        UUID id,
        String action,
        String note,
        Instant createdAt,
        PerformerInfo performedBy,
        String status,
        String changedByName,
        Instant changedAt,
        UUID workflowStepId,
        String workflowStepKey,
        String workflowStepName,
        String statusCode,
        List<RepairOrderResponse.ImageInfo> media
) {
    public RepairTimelineResponse(UUID id, String action, String note, Instant createdAt, PerformerInfo performedBy) {
        this(
                id,
                action,
                note,
                createdAt,
                performedBy,
                action,
                performedBy != null ? performedBy.fullName() : "Hệ thống",
                createdAt,
                null,
                null,
                null,
                null,
                List.of()
        );
    }

    public record PerformerInfo(
            UUID id,
            String fullName,
            String employeeCode,
            String avatarUrl
    ) {
    }
}
