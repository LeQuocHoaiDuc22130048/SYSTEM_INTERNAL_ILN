package com.suachuabientan.system_internal.modules.customer.dto;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record CustomerWarrantyDeviceResponse(
        UUID deviceId,
        UUID orderId,
        String orderCode,
        String warrantyCode,
        String deviceName,
        String deviceType,
        String serialNumber,
        String description,
        RepairStatus status,
        String statusLabel,
        LocalDate warrantyStartDate,
        LocalDate warrantyExpiry,
        Long daysRemaining,
        Integer warrantyMonths,
        String warrantyPackageLabel,
        Instant deliveredAt,
        Instant completedAt,
        Instant receivedAt
) {}
