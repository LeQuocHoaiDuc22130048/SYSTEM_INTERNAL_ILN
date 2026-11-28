package com.suachuabientan.system_internal.modules.quotation.dto;

import com.suachuabientan.system_internal.modules.quotation.enums.QuotationItemDecision;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record QuotationItemResponse(
        UUID id,
        UUID repairOrderId,
        String orderCode,
        String deviceName,
        String deviceType,
        String serialNumber,
        List<DiagnosedErrorDto> diagnosedErrors,
        List<QuotationLineItemResponse> lineItems,
        BigDecimal baseCost,
        BigDecimal discountAmount,
        List<WarrantyOptionDto> warrantyOptions,
        String selectedWarrantyCode,
        String selectedWarrantyLabel,
        BigDecimal warrantyFee,
        BigDecimal finalAmount,
        QuotationItemDecision decision,
        String decisionLabel,
        String rejectReason,
        Instant decidedAt,
        String orderStatus,
        String orderStatusLabel,
        Instant orderReceivedAt,
        String orderDescription,
        String latestInspectionNote
) {
    public QuotationItemResponse(
            UUID id,
            UUID repairOrderId,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            List<DiagnosedErrorDto> diagnosedErrors,
            List<QuotationLineItemResponse> lineItems,
            BigDecimal baseCost,
            List<WarrantyOptionDto> warrantyOptions,
            String selectedWarrantyCode,
            String selectedWarrantyLabel,
            BigDecimal warrantyFee,
            BigDecimal finalAmount,
            QuotationItemDecision decision,
            String decisionLabel,
            String rejectReason,
            Instant decidedAt
    ) {
        this(id, repairOrderId, orderCode, deviceName, deviceType, serialNumber, diagnosedErrors, lineItems,
                baseCost, BigDecimal.ZERO, warrantyOptions, selectedWarrantyCode, selectedWarrantyLabel, warrantyFee,
                finalAmount, decision, decisionLabel, rejectReason, decidedAt, null, null, null, null, null);
    }
}
