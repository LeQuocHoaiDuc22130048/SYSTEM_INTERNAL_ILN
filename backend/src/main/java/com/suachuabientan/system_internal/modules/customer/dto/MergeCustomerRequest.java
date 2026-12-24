package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record MergeCustomerRequest(
        @NotNull(message = "Vui lòng chọn hồ sơ khách hàng nguồn cần gộp")
        UUID sourceCustomerId
) {
}
