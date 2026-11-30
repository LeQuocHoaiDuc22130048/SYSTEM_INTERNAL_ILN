package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record ReviewCustomerRepairRequestDto(
        @NotNull(message = "Vui lòng chọn chấp nhận hoặc từ chối yêu cầu")
        Boolean approved,
        String rejectionReason,
        String reviewNote,
        UUID assignedTo
) {
}
