package com.suachuabientan.system_internal.modules.quotation.dto;

import jakarta.validation.constraints.NotNull;

public record ReviewQuotationApprovalRequest(
        @NotNull(message = "Vui lòng chọn chấp nhận hoặc từ chối duyệt báo giá")
        Boolean approved,
        String rejectionReason
) {
}
