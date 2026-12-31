package com.suachuabientan.system_internal.modules.servicecatalog.dto;

import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record UpdateServiceRequestStatusDto(
        @NotNull(message = "Vui lòng chọn trạng thái xử lý")
        ServiceRequestStatus status,

        UUID assignedTo,

        @Size(max = 2000, message = "Ghi chú xử lý tối đa 2000 ký tự")
        String adminNote,

        @Size(max = 2000, message = "Lý do từ chối tối đa 2000 ký tự")
        String rejectionReason,

        @Size(max = 120, message = "Lịch hẹn tối đa 120 ký tự")
        String preferredSchedule
) {
}
