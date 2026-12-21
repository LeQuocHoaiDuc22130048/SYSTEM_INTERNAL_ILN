package com.suachuabientan.system_internal.modules.customer.dto;

import java.time.LocalDate;
import java.util.List;

public record PublicInverterLookupResponse(
        String serialNumber,
        String deviceName,
        String deviceType,
        Boolean underWarranty,
        LocalDate warrantyExpiry,
        String description,
        String customerName,
        CustomerOrderDetailResponse latestOrder,
        List<CustomerOrderResponse> repairHistory,
        int totalRepairCount
) {}
