package com.suachuabientan.system_internal.modules.quotation.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.math.BigDecimal;

public record RepairServiceCatalogRequest(
        String code,
        @NotBlank(message = "Tên lỗi / hạng mục sửa chữa không được để trống")
        String name,
        String category,
        String powerTier,
        String severity,
        @NotNull(message = "Đơn giá chuẩn không được để trống")
        @Min(value = 0, message = "Đơn giá không được âm")
        BigDecimal defaultPrice,
        String unit,
        String keywords,
        String excludedKeywords,
        String description,
        Boolean isActive,
        Integer sortOrder
) {
}
