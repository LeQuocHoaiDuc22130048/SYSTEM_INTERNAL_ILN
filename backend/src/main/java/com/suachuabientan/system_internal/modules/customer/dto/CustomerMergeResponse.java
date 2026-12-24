package com.suachuabientan.system_internal.modules.customer.dto;

import java.util.UUID;

public record CustomerMergeResponse(
        CustomerResponse targetCustomer,
        UUID mergedSourceCustomerId,
        int movedOrders,
        int movedAccounts,
        int movedRepairRequests,
        int movedFeedbacks,
        int movedQuotations,
        int movedInverters
) {
}
