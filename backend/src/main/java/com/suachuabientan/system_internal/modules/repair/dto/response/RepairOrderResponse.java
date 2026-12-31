package com.suachuabientan.system_internal.modules.repair.dto.response;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record RepairOrderResponse(
        UUID id,
        String orderCode,

        // Thông tin thiết bị đầu tiên (backward compat)
        String deviceName,
        String deviceType,
        String serialNumber,

        // Khách hàng
        String customerName,
        String customerPhone,
        String description,

        // Vòng đời
        String status,
        Integer priority,

        // Phân công
        UserSummary receivedBy,
        UserSummary assignedTo,
        List<UserSummary> assignees,

        // Thời gian
        Instant receivedAt,
        Instant estimatedDone,
        Instant startedAt,
        Instant completedAt,
        Instant deliveredAt,

        Boolean underWarranty,

        // Đính kèm
        List<ImageInfo> images,

        Instant createdAt,

        // Danh sách thiết bị trong đơn
        List<RepairDeviceResponse> devices,
        String notes,
        UUID customerId,

        // Bước quy trình sửa chữa hiện tại
        UUID workflowStepId,
        String workflowStepKey,
        String workflowStepName,
        String workflowStepColor,
        String workflowStepType,
        Instant mediaCleanedAt,
        String confirmationStatus
) {
    public RepairOrderResponse(
            UUID id,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            String customerName,
            String customerPhone,
            String description,
            String status,
            Integer priority,
            UserSummary receivedBy,
            UserSummary assignedTo,
            List<UserSummary> assignees,
            Instant receivedAt,
            Instant estimatedDone,
            Instant startedAt,
            Instant completedAt,
            Instant deliveredAt,
            Boolean underWarranty,
            List<ImageInfo> images,
            Instant createdAt,
            List<RepairDeviceResponse> devices,
            String notes,
            UUID customerId,
            UUID workflowStepId,
            String workflowStepKey,
            String workflowStepName,
            String workflowStepColor,
            String workflowStepType,
            Instant mediaCleanedAt
    ) {
        this(
                id, orderCode, deviceName, deviceType, serialNumber,
                customerName, customerPhone, description, status, priority,
                receivedBy, assignedTo, assignees,
                receivedAt, estimatedDone, startedAt, completedAt, deliveredAt,
                underWarranty, images, createdAt, devices, notes, customerId,
                workflowStepId, workflowStepKey, workflowStepName, workflowStepColor, workflowStepType,
                mediaCleanedAt, null
        );
    }
    public RepairOrderResponse(
            UUID id,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            String customerName,
            String customerPhone,
            String description,
            String status,
            Integer priority,
            UserSummary receivedBy,
            UserSummary assignedTo,
            List<UserSummary> assignees,
            Instant receivedAt,
            Instant estimatedDone,
            Instant startedAt,
            Instant completedAt,
            Instant deliveredAt,
            Boolean underWarranty,
            List<ImageInfo> images,
            Instant createdAt,
            List<RepairDeviceResponse> devices,
            String notes,
            UUID customerId,
            UUID workflowStepId,
            String workflowStepKey,
            String workflowStepName,
            String workflowStepColor,
            String workflowStepType
    ) {
        this(
                id, orderCode, deviceName, deviceType, serialNumber,
                customerName, customerPhone, description, status, priority,
                receivedBy, assignedTo, assignees,
                receivedAt, estimatedDone, startedAt, completedAt, deliveredAt,
                underWarranty, images, createdAt, devices, notes, customerId,
                workflowStepId, workflowStepKey, workflowStepName, workflowStepColor, workflowStepType,
                null
        );
    }

    public RepairOrderResponse(
            UUID id,
            String orderCode,
            String deviceName,
            String deviceType,
            String serialNumber,
            String customerName,
            String customerPhone,
            String description,
            String status,
            Integer priority,
            UserSummary receivedBy,
            UserSummary assignedTo,
            List<UserSummary> assignees,
            Instant receivedAt,
            Instant estimatedDone,
            Instant startedAt,
            Instant completedAt,
            Instant deliveredAt,
            Boolean underWarranty,
            List<ImageInfo> images,
            Instant createdAt,
            List<RepairDeviceResponse> devices,
            String notes,
            UUID customerId
    ) {
        this(
                id,
                orderCode,
                deviceName,
                deviceType,
                serialNumber,
                customerName,
                customerPhone,
                description,
                status,
                priority,
                receivedBy,
                assignedTo,
                assignees,
                receivedAt,
                estimatedDone,
                startedAt,
                completedAt,
                deliveredAt,
                underWarranty,
                images,
                createdAt,
                devices,
                notes,
                customerId,
                null,
                null,
                null,
                null,
                null,
                null
        );
    }

    public record UserSummary(
            UUID id,
            String fullName,
            String employeeCode,
            String avatarUrl
    ) {
    }

    public record ImageInfo(
            UUID id,
            String imageUrl,
            String mediaType,
            String caption,
            Instant uploadedAt,
            UUID timelineId,
            UUID workflowStepId
    ) {
        public ImageInfo(UUID id, String imageUrl, String mediaType, String caption, Instant uploadedAt) {
            this(id, imageUrl, mediaType, caption, uploadedAt, null, null);
        }
    }
}
