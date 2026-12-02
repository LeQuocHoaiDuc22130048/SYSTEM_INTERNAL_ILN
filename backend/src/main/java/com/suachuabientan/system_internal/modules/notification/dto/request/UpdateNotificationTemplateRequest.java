package com.suachuabientan.system_internal.modules.notification.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record UpdateNotificationTemplateRequest(
        @Size(max = 150, message = "Tên hiển thị tối đa 150 ký tự")
        String displayName,

        @Size(max = 500, message = "Mô tả tối đa 500 ký tự")
        String description,

        @NotBlank(message = "Mẫu tiêu đề không được để trống")
        @Size(max = 200, message = "Mẫu tiêu đề tối đa 200 ký tự")
        String titleTemplate,

        @NotBlank(message = "Mẫu nội dung không được để trống")
        @Size(max = 2000, message = "Mẫu nội dung tối đa 2000 ký tự")
        String bodyTemplate,

        Boolean enabled,

        Boolean pushEnabled
) {
}
