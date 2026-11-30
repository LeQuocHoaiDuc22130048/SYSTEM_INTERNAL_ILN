package com.suachuabientan.system_internal.modules.repair.dto.request;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;

import java.util.List;
import java.util.UUID;

public record UpdateStatusRequest(
        RepairStatus status,
        String note,
        UUID workflowStepId,
        List<UUID> mediaIds
) {
    public UpdateStatusRequest(RepairStatus status, String note) {
        this(status, note, null, null);
    }
}
