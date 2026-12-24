package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.List;

public record CreateCustomerRepairRequestDto(
        @NotBlank(message = "Vui lòng nhập tên thiết bị cần sửa chữa")
        @Size(max = 200, message = "Tên thiết bị tối đa 200 ký tự")
        String deviceName,

        @Size(max = 100, message = "Loại thiết bị tối đa 100 ký tự")
        String deviceType,

        @Size(max = 100, message = "Số serial tối đa 100 ký tự")
        String serialNumber,

        @NotBlank(message = "Vui lòng mô tả tình trạng / lỗi của thiết bị")
        @Size(max = 4000, message = "Mô tả lỗi tối đa 4000 ký tự")
        String issueDescription,

        String priority,

        List<String> images,

        @Size(max = 20, message = "Số điện thoại tối đa 20 ký tự")
        String contactPhone
) {
    public CreateCustomerRepairRequestDto(
            String deviceName,
            String deviceType,
            String serialNumber,
            String issueDescription,
            String priority,
            List<String> images
    ) {
        this(deviceName, deviceType, serialNumber, issueDescription, priority, images, null);
    }
}
