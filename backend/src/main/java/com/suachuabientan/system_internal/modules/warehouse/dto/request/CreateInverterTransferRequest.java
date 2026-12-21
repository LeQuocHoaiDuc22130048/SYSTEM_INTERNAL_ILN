package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record CreateInverterTransferRequest(
        @NotNull(message = "Thiếu mã đơn sửa chữa cần chuyển kho")
        UUID repairOrderId,
        String inverterName,
        String brand,
        String model,
        String powerRating,
        String voltageSpec,
        String serialNumber,
        InverterCondition conditionStatus,
        String targetLocation,
        String targetLocationId,
        String reason,
        String note
) {}
