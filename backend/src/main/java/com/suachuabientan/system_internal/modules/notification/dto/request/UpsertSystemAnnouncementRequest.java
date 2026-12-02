package com.suachuabientan.system_internal.modules.notification.dto.request;

import com.suachuabientan.system_internal.modules.notification.enums.SystemAnnouncementAudience;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.util.List;

public record UpsertSystemAnnouncementRequest(
        @NotBlank(message = "Tiêu đề thông báo không được để trống")
        @Size(max = 200, message = "Tiêu đề tối đa 200 ký tự")
        String title,

        @NotBlank(message = "Nội dung thông báo không được để trống")
        @Size(max = 4000, message = "Nội dung tối đa 4000 ký tự")
        String body,

        SystemAnnouncementAudience audience,

        List<String> targetRoles,

        Boolean pushEnabled,

        Boolean sendNow
) {
}
