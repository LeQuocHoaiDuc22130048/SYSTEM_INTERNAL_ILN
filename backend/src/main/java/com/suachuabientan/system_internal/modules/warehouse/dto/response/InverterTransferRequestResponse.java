package com.suachuabientan.system_internal.modules.warehouse.dto.response;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record InverterTransferRequestResponse(
        UUID id,
        UUID repairOrderId,
        String orderCode,
        UUID customerId,
        String customerName,
        String customerPhone,
        LocalDate receivedDate,
        String inverterName,
        String brand,
        String model,
        String powerRating,
        String voltageSpec,
        String serialNumber,
        String conditionStatus,
        String targetLocation,
        UUID targetLocationId,
        String reason,
        String note,
        String status,
        UUID requestedBy,
        String requestedByName,
        String requestedByEmployeeCode,
        Instant requestedAt,
        UUID reviewedBy,
        String reviewedByName,
        Instant reviewedAt,
        String reviewNote,
        UUID createdInverterId,
        String createdInverterQrCode
) {}
