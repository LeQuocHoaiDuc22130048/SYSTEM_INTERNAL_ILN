package com.suachuabientan.system_internal.modules.customer.dto;

import java.util.UUID;

public record CustomerAccountProfileResponse(
        UUID userId,
        String username,
        String contactName,
        String phone,
        String email,
        String avatarUrl,
        UUID customerId,
        String customerCode,
        String customerName,
        String companyAddress,
        String companyTaxCode,
        Boolean hasPassword,
        Boolean googleLinked,
        String googleEmail
) {
    public CustomerAccountProfileResponse(
            UUID userId,
            String username,
            String contactName,
            String phone,
            String email,
            String avatarUrl,
            UUID customerId,
            String customerCode,
            String customerName,
            String companyAddress,
            String companyTaxCode
    ) {
        this(userId, username, contactName, phone, email, avatarUrl, customerId, customerCode,
                customerName, companyAddress, companyTaxCode, true, false, null);
    }
}
