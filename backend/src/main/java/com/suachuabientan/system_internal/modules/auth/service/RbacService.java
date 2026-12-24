package com.suachuabientan.system_internal.modules.auth.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;

import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.security.service.AuthCacheService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class RbacService {
    private final JdbcTemplate jdbcTemplate;

    private AuthCacheService authCacheService;

    @Autowired(required = false)
    public void setAuthCacheService(AuthCacheService authCacheService) {
        this.authCacheService = authCacheService;
    }

    private void evictUserCache(UUID userId) {
        if (authCacheService != null) {
            authCacheService.evictByUserId(userId);
        }
    }

    private void evictAllAuthCaches() {
        if (authCacheService != null) {
            authCacheService.evictAll();
        }
    }

    @Transactional(readOnly = true)
    public List<String> getRoleCodes(UUID userId) {
        return jdbcTemplate.queryForList("""
                SELECT DISTINCT r.code
                FROM user_roles ur
                JOIN roles r ON r.id = ur.role_id
                WHERE ur.user_id = ?
                ORDER BY r.code
                """, String.class, userId);
    }

    /**
     * Lấy tập quyền cuối cùng của user:
     *   = (quyền từ role) UNION (override GRANT) EXCEPT (override DENY)
     */
    @Transactional(readOnly = true)
    public List<String> getPermissionCodes(UUID userId) {
        return jdbcTemplate.queryForList("""
                SELECT code FROM (
                    -- Quyền từ role
                    SELECT DISTINCT p.code
                    FROM user_roles ur
                    JOIN role_permissions rp ON rp.role_id = ur.role_id
                    JOIN permissions p ON p.id = rp.permission_id
                    WHERE ur.user_id = ? AND p.assignable = TRUE

                    UNION

                    -- Override GRANT thêm quyền
                    SELECT p.code
                    FROM user_permissions up
                    JOIN permissions p ON p.id = up.permission_id
                    WHERE up.user_id = ? AND up.granted = TRUE AND p.assignable = TRUE

                    EXCEPT

                    -- Override DENY thu hồi quyền
                    SELECT p.code
                    FROM user_permissions up
                    JOIN permissions p ON p.id = up.permission_id
                    WHERE up.user_id = ? AND up.granted = FALSE AND p.assignable = TRUE
                ) final_perms
                UNION
                SELECT p.code FROM permissions p
                WHERE p.assignable = TRUE AND EXISTS (
                    SELECT 1 FROM user_roles ur JOIN roles r ON r.id = ur.role_id
                    WHERE ur.user_id = ? AND r.code = 'SUPER_ADMIN'
                )
                ORDER BY code
                """, String.class, userId, userId, userId, userId);
    }

    /**
     * Lấy chi tiết permissions của user: từng quyền có nguồn gốc rõ ràng.
     * Trả về List<Map> với keys: code, name, module, from_role, override_granted (nullable boolean)
     */
    @Transactional(readOnly = true)
    public List<Map<String, Object>> getUserPermissionDetails(UUID userId) {
        return jdbcTemplate.queryForList("""
                SELECT
                    p.code,
                    p.name,
                    p.module,
                    p.description,
                    EXISTS (
                        SELECT 1
                        FROM user_roles ur
                        JOIN role_permissions rp ON rp.role_id = ur.role_id
                        WHERE ur.user_id = ? AND rp.permission_id = p.id
                    ) AS from_role,
                    up.granted AS override_granted
                FROM permissions p
                LEFT JOIN user_permissions up ON up.permission_id = p.id AND up.user_id = ?
                WHERE p.assignable = TRUE
                ORDER BY p.module, p.code
                """, userId, userId);
    }

    @Transactional
    public void ensurePrimaryRoleAssigned(UUID userId, UserRole role) {
        ensureRoleAssigned(userId, role.name());
    }

    @Transactional
    public void ensureRoleAssigned(UUID userId, String roleCode) {
        jdbcTemplate.update("""
                INSERT INTO user_roles (user_id, role_id)
                SELECT ?, r.id
                FROM roles r
                WHERE r.code = ?
                ON CONFLICT DO NOTHING
                """, userId, roleCode);
        evictUserCache(userId);
    }

    @Transactional
    public void updateRole(UUID userId, UserRole role) {
        jdbcTemplate.update("DELETE FROM user_roles WHERE user_id = ?", userId);
        ensurePrimaryRoleAssigned(userId, role);
        evictUserCache(userId);
    }

    /**
     * Lưu permission overrides cho user.
     * overrides: Map<permissionCode, granted>
     *   - TRUE  = cấp thêm quyền (GRANT)
     *   - FALSE = thu hồi quyền (DENY)
     *   - null  = xóa override (kế thừa từ role)
     */
    @Transactional
    public void setUserPermissionOverrides(UUID userId, Map<String, Boolean> overrides, UUID grantedBy) {
        if (overrides.isEmpty()) {
            clearUserPermissionOverrides(userId);
            return;
        }
        var knownCodes = new java.util.HashSet<>(jdbcTemplate.queryForList("SELECT code FROM permissions WHERE assignable = TRUE", String.class));
        if (!knownCodes.containsAll(overrides.keySet())) {
            throw new BusinessException("Mã quyền không hợp lệ", 400);
        }
        for (Map.Entry<String, Boolean> entry : overrides.entrySet()) {
            String permCode = entry.getKey();
            Boolean granted = entry.getValue();

            if (granted == null) {
                // Xóa override → trở về kế thừa từ role
                jdbcTemplate.update("""
                        DELETE FROM user_permissions
                        WHERE user_id = ?
                          AND permission_id = (SELECT id FROM permissions WHERE code = ?)
                        """, userId, permCode);
            } else {
                // Upsert override
                jdbcTemplate.update("""
                        INSERT INTO user_permissions (user_id, permission_id, granted, granted_by, granted_at)
                        SELECT ?, p.id, ?, ?, NOW()
                        FROM permissions p
                        WHERE p.code = ?
                        ON CONFLICT (user_id, permission_id)
                            DO UPDATE SET granted = EXCLUDED.granted,
                                          granted_by = EXCLUDED.granted_by,
                                          granted_at = NOW()
                        """, userId, granted, grantedBy, permCode);
            }
        }
        evictUserCache(userId);
    }

    /**
     * Xóa toàn bộ overrides của user (reset về mặc định role).
     */
    @Transactional
    public void clearUserPermissionOverrides(UUID userId) {
        jdbcTemplate.update("DELETE FROM user_permissions WHERE user_id = ?", userId);
        evictUserCache(userId);
    }

    /**
     * Danh sách toàn bộ quyền assignable cho tài khoản nội bộ (loại trừ CUSTOMER_PORTAL_VIEW).
     */
    @Transactional(readOnly = true)
    public List<Map<String, Object>> getAssignableInternalPermissions() {
        return jdbcTemplate.queryForList("""
                SELECT p.code, p.name, p.module, p.description
                FROM permissions p
                WHERE p.assignable = TRUE
                  AND p.code <> 'CUSTOMER_PORTAL_VIEW'
                ORDER BY p.module, p.code
                """);
    }

    /**
     * Lấy danh sách mã quyền assignable mặc định của từng role.
     */
    @Transactional(readOnly = true)
    public Map<String, List<String>> getRolePermissionMatrix() {
        List<Map<String, Object>> rows = jdbcTemplate.queryForList("""
                SELECT r.code AS role_code, p.code AS perm_code
                FROM roles r
                JOIN role_permissions rp ON rp.role_id = r.id
                JOIN permissions p ON p.id = rp.permission_id
                WHERE p.assignable = TRUE
                  AND p.code <> 'CUSTOMER_PORTAL_VIEW'
                ORDER BY r.code, p.code
                """);
        Map<String, List<String>> matrix = new java.util.LinkedHashMap<>();
        for (Map<String, Object> row : rows) {
            String roleCode = (String) row.get("role_code");
            String permCode = (String) row.get("perm_code");
            matrix.computeIfAbsent(roleCode, ignored -> new java.util.ArrayList<>()).add(permCode);
        }
        return matrix;
    }

    /**
     * Lấy tập mã quyền mặc định của 1 role cụ thể.
     */
    @Transactional(readOnly = true)
    public java.util.Set<String> getRolePermissionCodes(String roleCode) {
        return new java.util.LinkedHashSet<>(jdbcTemplate.queryForList("""
                SELECT p.code
                FROM roles r
                JOIN role_permissions rp ON rp.role_id = r.id
                JOIN permissions p ON p.id = rp.permission_id
                WHERE r.code = ?
                  AND p.assignable = TRUE
                  AND p.code <> 'CUSTOMER_PORTAL_VIEW'
                ORDER BY p.code
                """, String.class, roleCode));
    }

    /**
     * Đếm số lượng tài khoản (chưa xóa) theo từng role.
     */
    @Transactional(readOnly = true)
    public Map<String, Long> getRoleUserCounts() {
        List<Map<String, Object>> rows = jdbcTemplate.queryForList("""
                SELECT CAST(u.role AS TEXT) AS role_code, COUNT(*) AS cnt
                FROM users u
                WHERE u.is_deleted = FALSE
                GROUP BY u.role
                """);
        Map<String, Long> counts = new java.util.LinkedHashMap<>();
        for (Map<String, Object> row : rows) {
            String roleCode = (String) row.get("role_code");
            Number cnt = (Number) row.get("cnt");
            counts.put(roleCode, cnt != null ? cnt.longValue() : 0L);
        }
        return counts;
    }

    /**
     * Cập nhật toàn bộ tập quyền assignable mặc định cho 1 role nội bộ.
     */
    @Transactional
    public void setRolePermissions(String roleCode, java.util.Set<String> permissionCodes) {
        Integer roleExists = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM roles WHERE code = ?", Integer.class, roleCode);
        if (roleExists == null || roleExists == 0) {
            throw new BusinessException("Vai trò không tồn tại: " + roleCode, 404);
        }

        var validCodes = new java.util.HashSet<>(jdbcTemplate.queryForList(
                "SELECT code FROM permissions WHERE assignable = TRUE AND code <> 'CUSTOMER_PORTAL_VIEW'",
                String.class));
        if (!validCodes.containsAll(permissionCodes)) {
            throw new BusinessException("Danh sách chứa mã quyền không hợp lệ", 400);
        }

        jdbcTemplate.update("""
                DELETE FROM role_permissions rp
                USING roles r, permissions p
                WHERE rp.role_id = r.id
                  AND rp.permission_id = p.id
                  AND r.code = ?
                  AND p.assignable = TRUE
                  AND p.code <> 'CUSTOMER_PORTAL_VIEW'
                """, roleCode);

        for (String permCode : permissionCodes) {
            jdbcTemplate.update("""
                    INSERT INTO role_permissions (role_id, permission_id)
                    SELECT r.id, p.id
                    FROM roles r
                    JOIN permissions p ON p.code = ?
                    WHERE r.code = ?
                    ON CONFLICT DO NOTHING
                    """, permCode, roleCode);
        }
        evictAllAuthCaches();
    }
}
