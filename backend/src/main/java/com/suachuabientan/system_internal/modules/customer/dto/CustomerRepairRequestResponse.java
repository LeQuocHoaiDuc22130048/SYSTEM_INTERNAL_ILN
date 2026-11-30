package com.suachuabientan.system_internal.modules.customer.dto;

import com.suachuabientan.system_internal.modules.customer.enums.CustomerRepairRequestStatus;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record CustomerRepairRequestResponse(
        UUID id,
        String requestCode,
        UUID customerId,
        UUID customerUserId,
        String customerName,
        String customerPhone,
        String deviceName,
        String deviceType,
        String serialNumber,
        String issueDescription,
        List<String> images,
        String priority,
        boolean urgent,
        CustomerRepairRequestStatus status,
        String statusLabel,
        UUID reviewedBy,
        String reviewedByName,
        Instant reviewedAt,
        String reviewNote,
        String rejectionReason,
        UUID linkedOrderId,
        String linkedOrderCode,
        Instant createdAt,
        Instant updatedAt
) {
}
