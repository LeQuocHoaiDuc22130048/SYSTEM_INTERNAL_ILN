package com.suachuabientan.system_internal.modules.quotation.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.math.BigDecimal;

public record RepairWarrantyPackageRequest(
        String code,
        @NotBlank(message = "Tên gói bảo hành không được để trống")
        String label,
        String description,
        String policyContent,
        @NotNull(message = "Số tháng bảo hành không được để trống")
        @Min(value = 0, message = "Số tháng bảo hành không hợp lệ")
        Integer months,
        @NotNull(message = "Phụ phí bảo hành không được để trống")
        @Min(value = 0, message = "Phụ phí bảo hành không được âm")
        BigDecimal defaultFee,
        Boolean isDefault,
        Boolean isActive,
        Integer sortOrder
) {
}
