package com.suachuabientan.system_internal.modules.servicecatalog.dto;

import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;

import java.time.Instant;
import java.util.UUID;

public record ServiceRequestResponse(
        UUID id,
        String requestCode,
        UUID customerId,
        UUID customerUserId,
        String customerName,
        String customerPhone,
        UUID serviceCatalogId,
        String serviceCode,
        String serviceTitle,
        String equipmentScope,
        String preferredSchedule,
        String serviceAddress,
        String notes,
        String priority,
        boolean urgent,
        ServiceRequestStatus status,
        String statusLabel,
        UUID assignedTo,
        String assignedToName,
        UUID handledBy,
        String handledByName,
        Instant handledAt,
        String adminNote,
        String rejectionReason,
        Instant createdAt,
        Instant updatedAt
) {
}
