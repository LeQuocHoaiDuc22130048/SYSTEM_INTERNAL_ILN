package com.suachuabientan.system_internal.modules.auth.dto.request;

import jakarta.validation.constraints.NotNull;

import java.util.Set;

public record UpdateRolePermissionsRequest(
        @NotNull(message = "Danh sách mã quyền không được null")
        Set<String> permissionCodes
) {}
