package com.suachuabientan.system_internal.modules.auth.dto.response;

import java.util.List;

public record RolePermissionMatrixResponse(
        List<PermissionCatalogItem> permissions,
        List<RolePermissionEntry> roles
) {
    public record PermissionCatalogItem(
            String code,
            String name,
            String module,
            String description
    ) {}

    public record RolePermissionEntry(
            String code,
            String name,
            boolean editable,
            long userCount,
            List<String> permissionCodes
    ) {}
}
