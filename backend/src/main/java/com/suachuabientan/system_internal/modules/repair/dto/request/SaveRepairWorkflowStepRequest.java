package com.suachuabientan.system_internal.modules.repair.dto.request;

import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record SaveRepairWorkflowStepRequest(
        @Size(max = 60, message = "Mã bước tối đa 60 ký tự")
        String stepKey,

        @NotBlank(message = "Tên bước quy trình không được để trống")
        @Size(max = 120, message = "Tên bước quy trình tối đa 120 ký tự")
        String name,

        String description,

        @NotNull(message = "Loại bước không được để trống")
        RepairWorkflowStepType stepType,

        @NotNull(message = "Trạng thái hệ thống tương ứng không được để trống")
        RepairStatus mappedStatus,

        Integer displayOrder,

        @Size(max = 20, message = "Mã màu tối đa 20 ký tự")
        String color,

        @Size(max = 40, message = "Tên icon tối đa 40 ký tự")
        String icon,

        Boolean active
) {
}
