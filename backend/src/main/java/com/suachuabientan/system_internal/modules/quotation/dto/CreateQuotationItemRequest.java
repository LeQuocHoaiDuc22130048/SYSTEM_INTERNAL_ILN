package com.suachuabientan.system_internal.modules.quotation.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

public record CreateQuotationItemRequest(
        @NotNull(message = "Mã đơn sửa chữa không được để trống")
        UUID repairOrderId,
        @Valid
        List<DiagnosedErrorDto> diagnosedErrors,
        @Valid
        List<QuotationLineItemRequest> lineItems,
        @Valid
        List<WarrantyOptionDto> warrantyOptions,
        BigDecimal discountAmount
) {
    public CreateQuotationItemRequest(
            UUID repairOrderId,
            List<DiagnosedErrorDto> diagnosedErrors,
            List<QuotationLineItemRequest> lineItems,
            List<WarrantyOptionDto> warrantyOptions
    ) {
        this(repairOrderId, diagnosedErrors, lineItems, warrantyOptions, BigDecimal.ZERO);
    }
}
