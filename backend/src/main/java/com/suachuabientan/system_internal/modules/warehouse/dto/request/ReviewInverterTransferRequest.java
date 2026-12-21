package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;

public record ReviewInverterTransferRequest(
        String targetLocation,
        String targetLocationId,
        InverterCondition conditionStatus,
        String brand,
        String powerRating,
        String voltageSpec,
        String reviewNote
) {}
