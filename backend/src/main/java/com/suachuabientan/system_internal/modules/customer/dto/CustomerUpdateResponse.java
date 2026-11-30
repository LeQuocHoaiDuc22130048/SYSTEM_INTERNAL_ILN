package com.suachuabientan.system_internal.modules.customer.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record CustomerUpdateResponse(
        UUID id,
        String title,
        String message,
        String content,
        String statusAtTime,
        String statusAtUpdate,
        Instant publishedAt,
        UUID workflowStepId,
        String workflowStepKey,
        String workflowStepName,
        String workflowStepColor,
        List<CustomerMediaResponse> media
) {
    public CustomerUpdateResponse(UUID id, String title, String message, String statusAtTime, Instant publishedAt) {
        this(id, title, message, message, statusAtTime, statusAtTime, publishedAt, null, null, null, null, List.of());
    }

    public CustomerUpdateResponse(
            UUID id,
            String title,
            String message,
            String statusAtTime,
            Instant publishedAt,
            UUID workflowStepId,
            String workflowStepKey,
            String workflowStepName,
            String workflowStepColor,
            List<CustomerMediaResponse> media
    ) {
        this(
                id,
                title,
                message,
                message,
                statusAtTime,
                statusAtTime,
                publishedAt,
                workflowStepId,
                workflowStepKey,
                workflowStepName,
                workflowStepColor,
                media != null ? media : List.of()
        );
    }
}

