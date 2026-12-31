package com.suachuabientan.system_internal.modules.customer.dto;

import java.time.Instant;
import java.util.UUID;

public record SupportChatFaqResponse(
        UUID id,
        String question,
        String shortLabel,
        String answer,
        String category,
        Integer displayOrder,
        Boolean showAsQuickChip,
        Boolean isActive,
        Instant createdAt,
        Instant updatedAt
) {}
