package com.suachuabientan.system_internal.modules.auth.dto.response;

import java.util.List;

public record LoginResponse(
        String accessToken,
        String refreshToken,
        String tokenType,
        Long expiresIn,
        UserInfo userInfo
) {
    public record UserInfo(
            java.util.UUID id,
            String username,
            String fullName,
            String role,
            String status,
            String avatarUrl,
            Object department,
            List<String> permissions,
            String email,
            Boolean hasPassword,
            Boolean googleLinked
    ) {
        public UserInfo(
                java.util.UUID id,
                String username,
                String fullName,
                String role,
                String status,
                String avatarUrl,
                Object department,
                List<String> permissions
        ) {
            this(id, username, fullName, role, status, avatarUrl, department, permissions, null, true, false);
        }
    }
}
