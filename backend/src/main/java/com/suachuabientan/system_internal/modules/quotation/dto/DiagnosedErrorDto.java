package com.suachuabientan.system_internal.modules.quotation.dto;

import jakarta.validation.constraints.NotBlank;

import java.math.BigDecimal;
import java.util.UUID;

public record DiagnosedErrorDto(
        UUID catalogId,
        @NotBlank(message = "Mô tả lỗi không được để trống")
        String label,
        String severity,
        Integer quantity,
        BigDecimal unitPrice,
        BigDecimal amount,
        String adjustmentNote
) {
    public DiagnosedErrorDto(String label, String severity) {
        this(null, label, severity, 1, null, null, null);
    }
}
