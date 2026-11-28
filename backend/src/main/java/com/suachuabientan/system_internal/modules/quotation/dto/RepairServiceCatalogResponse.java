package com.suachuabientan.system_internal.modules.quotation.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record RepairServiceCatalogResponse(
        UUID id,
        String code,
        String name,
        String category,
        String powerTier,
        String severity,
        BigDecimal defaultPrice,
        String unit,
        String keywords,
        String excludedKeywords,
        String description,
        boolean isActive,
        int sortOrder,
        Instant updatedAt
) {
}
