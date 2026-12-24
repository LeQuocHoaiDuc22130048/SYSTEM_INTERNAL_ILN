package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotBlank;

public record LinkExistingCustomerProfileRequest(
        @NotBlank(message = "Số điện thoại không được để trống")
        String phone,

        @NotBlank(message = "Mã đơn sửa chữa không được để trống")
        String orderCode
) {
}
