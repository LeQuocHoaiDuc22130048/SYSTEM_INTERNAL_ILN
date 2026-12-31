package com.suachuabientan.system_internal.modules.repair.dto.response;

import java.util.Map;

public record RepairOrderStatsResponse(
        long totalOrders,
        long pendingOrders,
        long checkingOrders,
        long inProgressOrders,
        long completedOrders,
        long deliveredOrders,
        long cancelledOrders,
        long returnedOrders,
        Map<String, Long> byStatus
) {
}
