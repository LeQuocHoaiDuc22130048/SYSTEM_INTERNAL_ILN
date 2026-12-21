package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;

import java.time.LocalDate;
import java.util.UUID;

public record UpdateInverterRequest(
        String name,
        String brand,
        String model,
        String powerRating,
        String voltageSpec,
        String serialNumber,
        InverterCondition conditionStatus,
        InverterStatus status,
        String location,
        String currentLocationId,
        UUID sourceRepairOrderId,
        String sourceOrderCode,
        UUID customerId,
        Boolean clearCustomer,
        String customerName,
        String customerPhone,
        LocalDate receivedDate,
        String description,
        String note
) {}
