package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record CreateInverterRequest(
        String name,
        String brand,
        String model,
        String powerRating,
        String voltageSpec,
        String serialNumber,
        List<String> serialNumbers,
        InverterCondition conditionStatus,
        String location,
        String currentLocationId,
        UUID sourceRepairOrderId,
        String sourceOrderCode,
        UUID customerId,
        String customerName,
        String customerPhone,
        LocalDate receivedDate,
        String description,
        String note,
        @Min(value = 1, message = "Số lượng tối thiểu là 1")
        @Max(value = 100, message = "Mỗi lần tạo tối đa 100 biến tần")
        Integer quantity
) {
    public CreateInverterRequest(
            String name,
            String brand,
            String model,
            String powerRating,
            String voltageSpec,
            String serialNumber,
            List<String> serialNumbers,
            InverterCondition conditionStatus,
            String location,
            String currentLocationId,
            LocalDate receivedDate,
            String description,
            String note,
            Integer quantity
    ) {
        this(
                name, brand, model, powerRating, voltageSpec, serialNumber, serialNumbers,
                conditionStatus, location, currentLocationId,
                null, null, null, null, null,
                receivedDate, description, note, quantity
        );
    }
}
