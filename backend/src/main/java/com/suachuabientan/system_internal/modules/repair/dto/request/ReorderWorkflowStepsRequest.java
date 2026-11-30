package com.suachuabientan.system_internal.modules.repair.dto.request;

import jakarta.validation.constraints.NotEmpty;

import java.util.List;
import java.util.UUID;

public record ReorderWorkflowStepsRequest(
        @NotEmpty(message = "Danh sách bước sắp xếp không được để trống")
        List<UUID> orderedIds
) {
}
