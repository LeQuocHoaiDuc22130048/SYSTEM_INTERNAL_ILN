package com.suachuabientan.system_internal.modules.repair.dto.response;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;

import java.util.UUID;

public record RepairWorkflowStepResponse(
        UUID id,
        String stepKey,
        String name,
        String description,
        RepairWorkflowStepType stepType,
        RepairStatus mappedStatus,
        Integer displayOrder,
        String color,
        String icon,
        Boolean active,
        Boolean isSystem,
        Long orderCount
) {
    public RepairWorkflowStepResponse(
            UUID id,
            String stepKey,
            String name,
            String description,
            RepairWorkflowStepType stepType,
            RepairStatus mappedStatus,
            Integer displayOrder,
            String color,
            String icon,
            Boolean active,
            Boolean isSystem
    ) {
        this(id, stepKey, name, description, stepType, mappedStatus, displayOrder, color, icon, active, isSystem, 0L);
    }
}
