package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;

import java.util.UUID;

public record InverterReturnRequest(
        UUID checkoutId,
        InverterCondition conditionStatus,
        String location,
        String currentLocationId,
        String notes
) {}
