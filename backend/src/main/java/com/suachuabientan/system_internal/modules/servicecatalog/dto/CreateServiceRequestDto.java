package com.suachuabientan.system_internal.modules.servicecatalog.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record CreateServiceRequestDto(
        UUID serviceCatalogId,

        @Size(max = 60, message = "Mã dịch vụ tối đa 60 ký tự")
        String serviceCode,

        @Size(max = 200, message = "Tên dịch vụ tối đa 200 ký tự")
        String serviceTitle,

        @Size(max = 300, message = "Thông tin thiết bị / quy mô tối đa 300 ký tự")
        String equipmentScope,

        @Size(max = 120, message = "Thời gian mong muốn tối đa 120 ký tự")
        String preferredSchedule,

        @Size(max = 500, message = "Địa chỉ thực hiện tối đa 500 ký tự")
        String serviceAddress,

        @NotBlank(message = "Vui lòng nhập yêu cầu chi tiết để kỹ thuật viên hỗ trợ chính xác")
        @Size(max = 4000, message = "Yêu cầu chi tiết tối đa 4000 ký tự")
        String notes,

        String priority,

        @Size(max = 20, message = "Số điện thoại tối đa 20 ký tự")
        String contactPhone
) {
}
