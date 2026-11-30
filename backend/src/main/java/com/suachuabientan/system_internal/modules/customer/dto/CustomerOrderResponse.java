package com.suachuabientan.system_internal.modules.customer.dto;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import java.time.Instant;
import java.util.UUID;

public record CustomerOrderResponse(
        UUID id,
        String orderCode,
        String orderTitle,
        String deviceName,
        String deviceType,
        String serialNumber,
        String description,
        RepairStatus status,
        String statusLabel,
        String friendlyStatus,
        Instant receivedAt,
        Instant receivedDate,
        Instant estimatedDone,
        Instant expectedDeliveryDate,
        Instant completedAt,
        Instant deliveredAt,
        int deviceCount,
        int devicesCount,
        String confirmationStatus,
        UUID quotationId,
        String quoteCode,
        UUID workflowStepId,
        String workflowStepKey,
        String workflowStepName,
        String workflowStepColor,
        String workflowStepType
) {
    public CustomerOrderResponse(
            UUID id,
            String orderCode,
            String orderTitle,
            String deviceName,
            String deviceType,
            String serialNumber,
            String description,
            RepairStatus status,
            String statusLabel,
            String friendlyStatus,
            Instant receivedAt,
            Instant receivedDate,
            Instant estimatedDone,
            Instant expectedDeliveryDate,
            Instant completedAt,
            Instant deliveredAt,
            int deviceCount,
            int devicesCount,
            String confirmationStatus,
            UUID quotationId,
            String quoteCode
    ) {
        this(
                id,
                orderCode,
                orderTitle,
                deviceName,
                deviceType,
                serialNumber,
                description,
                status,
                statusLabel,
                friendlyStatus,
                receivedAt,
                receivedDate,
                estimatedDone,
                expectedDeliveryDate,
                completedAt,
                deliveredAt,
                deviceCount,
                devicesCount,
                confirmationStatus,
                quotationId,
                quoteCode,
                null,
                null,
                null,
                null,
                null
        );
    }

    public CustomerOrderResponse(
            UUID id,
            String orderCode,
            String orderTitle,
            String deviceName,
            String deviceType,
            String serialNumber,
            String description,
            RepairStatus status,
            String statusLabel,
            String friendlyStatus,
            Instant receivedAt,
            Instant receivedDate,
            Instant estimatedDone,
            Instant expectedDeliveryDate,
            Instant completedAt,
            Instant deliveredAt,
            int deviceCount,
            int devicesCount
    ) {
        this(
                id,
                orderCode,
                orderTitle,
                deviceName,
                deviceType,
                serialNumber,
                description,
                status,
                statusLabel,
                friendlyStatus,
                receivedAt,
                receivedDate,
                estimatedDone,
                expectedDeliveryDate,
                completedAt,
                deliveredAt,
                deviceCount,
                devicesCount,
                null,
                null,
                null
        );
    }

    public CustomerOrderResponse(
            UUID id,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            RepairStatus status,
            String statusLabel,
            Instant receivedAt,
            Instant estimatedDone,
            Instant completedAt,
            Instant deliveredAt,
            int deviceCount
    ) {
        this(
                id,
                orderCode,
                buildOrderTitle(deviceName, deviceType, null),
                deviceName,
                deviceType,
                serialNumber,
                null,
                status,
                statusLabel,
                statusLabel,
                receivedAt,
                receivedAt,
                estimatedDone,
                estimatedDone,
                completedAt,
                deliveredAt,
                deviceCount,
                deviceCount,
                null,
                null,
                null
        );
    }

    public static String buildOrderTitle(String deviceName, String deviceType, String description) {
        String name = deviceName != null ? deviceName.strip() : "";
        String type = deviceType != null ? deviceType.strip() : "";
        if (!name.isEmpty()) {
            if (!type.isEmpty() && !name.toLowerCase().contains(type.toLowerCase())) {
                return name + " (" + type + ")";
            }
            return name;
        }
        if (!type.isEmpty()) {
            return type;
        }
        if (description != null && !description.isBlank()) {
            return description.strip();
        }
        return "Đơn sửa chữa thiết bị";
    }

    public static String getFriendlyStatusLabel(RepairStatus status) {
        if (status == null) return "Chưa xác định";
        return switch (status) {
            case PENDING -> "Chưa kiểm tra";
            case WAITING_FOR_CHECK -> "Chờ kiểm tra";
            case CHECKING -> "Đang kiểm tra";
            case CHECKED -> "Đã kiểm tra";
            case IN_PROGRESS -> "Đang tiến hành sửa chữa";
            case COMPLETED -> "Hoàn thành";
            case DELIVERED -> "Có thể hoàn thành";
            case CANCELLED -> "Đã hủy";
            case RETURNED -> "Đã trả hàng";
        };
    }
}
