package com.suachuabientan.system_internal.modules.quotation.dto;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;

import java.time.Instant;
import java.util.UUID;

public record PendingQuotationOrderResponse(
        UUID id,
        String orderCode,
        UUID customerId,
        String customerName,
        String customerPhone,
        String deviceName,
        String deviceType,
        String serialNumber,
        RepairStatus status,
        String statusLabel,
        Instant receivedAt,
        String description,
        String latestInspectionTitle,
        String latestInspectionMessage,
        Instant latestInspectionAt,
        boolean hasInspectionReport
) {
    public PendingQuotationOrderResponse(
            UUID id,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            RepairStatus status,
            String statusLabel,
            Instant receivedAt,
            String description
    ) {
        this(id, orderCode, null, null, null, deviceName, deviceType, serialNumber, status, statusLabel,
                receivedAt, description, null, null, null, description != null && !description.isBlank());
    }
}
