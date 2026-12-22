package com.suachuabientan.system_internal.modules.auth.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;

import java.util.List;
import java.util.Map;
import java.util.UUID;

public record BulkUpdateUserPermissionsRequest(
        @NotEmpty(message = "Vui lòng chọn ít nhất một tài khoản")
        List<UUID> userIds,

        @NotBlank(message = "Chế độ phân quyền hàng loạt không được để trống")
        String mode,

        Map<String, Boolean> overrides,

        UUID sourceUserId
) {}
