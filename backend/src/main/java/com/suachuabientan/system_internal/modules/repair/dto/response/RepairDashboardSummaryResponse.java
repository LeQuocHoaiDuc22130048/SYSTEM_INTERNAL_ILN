package com.suachuabientan.system_internal.modules.repair.dto.response;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record RepairDashboardSummaryResponse(
        long totalOrders,
        long inProgressOrders,
        long completedOrders,
        long unassignedOrders,
        BoardStats boardStats,
        List<OrderSummaryItem> orders
) {
    public record BoardStats(
            long totalBoards,
            long availableBoards,
            long maintenanceBoards
    ) {}

    public record OrderSummaryItem(
            UUID id,
            String orderCode,
            String deviceName,
            String customerName,
            String status,
            boolean hasAssignee,
            Instant createdAt
    ) {}
}
