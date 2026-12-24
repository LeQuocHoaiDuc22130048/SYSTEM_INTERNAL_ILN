package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotNull;

import java.util.UUID;

public record ReassignCustomerAccountRequest(
        @NotNull(message = "Vui lòng chọn hồ sơ khách hàng đích")
        UUID targetCustomerId,

        Boolean mergeSourceIfEmpty
) {
}
