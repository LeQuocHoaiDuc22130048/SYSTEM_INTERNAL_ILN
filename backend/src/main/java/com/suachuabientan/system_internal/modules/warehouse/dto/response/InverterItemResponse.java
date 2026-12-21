package com.suachuabientan.system_internal.modules.warehouse.dto.response;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record InverterItemResponse(
        UUID id,
        String qrCode,
        String name,
        String brand,
        String model,
        String powerRating,
        String voltageSpec,
        String serialNumber,
        String conditionStatus,
        String status,
        String location,
        UUID currentLocationId,
        String currentLocationCode,
        String currentLocationName,
        UUID sourceRepairOrderId,
        String sourceOrderCode,
        UUID customerId,
        String customerName,
        String customerPhone,
        LocalDate receivedDate,
        String description,
        String note,
        Instant createdAt,
        Instant updatedAt,
        ActiveCheckoutInfo activeCheckoutInfo
) {
    public record ActiveCheckoutInfo(
            UUID checkoutId,
            UUID takenBy,
            String takenByName,
            String takenByEmployeeCode,
            Instant takenAt,
            UUID repairOrderId,
            String purpose,
            String customerOrProject,
            String notes
    ) {}
}
