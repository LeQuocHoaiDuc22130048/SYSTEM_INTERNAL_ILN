package com.suachuabientan.system_internal.modules.quotation.dto;

import java.math.BigDecimal;
import java.util.UUID;

public record RepairWarrantyPackageResponse(
        UUID id,
        String code,
        String label,
        String description,
        String policyContent,
        int months,
        BigDecimal defaultFee,
        boolean isDefault,
        boolean isActive,
        int sortOrder
) {
}
