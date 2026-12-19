-- V94: Tighten EMPLOYEE default RBAC permissions so standard employees cannot view or manage customers by default.
-- Preserves all explicit user_permissions overrides (both GRANT and DENY).

DELETE FROM role_permissions rp
USING roles r, permissions p
WHERE rp.role_id = r.id
  AND rp.permission_id = p.id
  AND r.code = 'EMPLOYEE'
  AND p.code IN (
      'CUSTOMER_VIEW',
      'CUSTOMER_MANAGE',
      'CUSTOMER_CREATE',
      'CUSTOMER_UPDATE',
      'CUSTOMER_STATUS_UPDATE',
      'CUSTOMER_ASSIGN',
      'CUSTOMER_TRANSFER',
      'CUSTOMER_HISTORY_VIEW',
      'CUSTOMER_ACCOUNT_MANAGE'
  );

-- Ensure ADMIN and MANAGER roles retain full granular customer management permissions by default.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code IN ('SUPER_ADMIN', 'ADMIN', 'MANAGER')
  AND p.code IN (
      'CUSTOMER_VIEW',
      'CUSTOMER_CREATE',
      'CUSTOMER_UPDATE',
      'CUSTOMER_STATUS_UPDATE',
      'CUSTOMER_ASSIGN',
      'CUSTOMER_TRANSFER',
      'CUSTOMER_HISTORY_VIEW',
      'CUSTOMER_ACCOUNT_MANAGE'
  )
ON CONFLICT DO NOTHING;
