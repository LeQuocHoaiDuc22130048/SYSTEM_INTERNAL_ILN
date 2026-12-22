-- V97: Add granular permissions for newly added modules (Inverter warehouse & transfer,
-- Service Catalog, Quotation approval & pricing catalog, Repair workflow, Customer request review,
-- Field work review, Media Cleanup Engine, System Terminal, Account creation).
-- Preserves all existing explicit user_permissions overrides.

INSERT INTO permissions (code, module, name, description, assignable)
VALUES
    -- Kho biến tần & chuyển kho
    ('INVERTER_CREATE', 'INVENTORY', 'Tạo biến tần kho', 'Thêm mới biến tần vào kho', TRUE),
    ('INVERTER_UPDATE', 'INVENTORY', 'Sửa biến tần kho', 'Cập nhật thông tin biến tần trong kho', TRUE),
    ('INVERTER_DELETE', 'INVENTORY', 'Xóa biến tần kho', 'Xóa biến tần khỏi kho', TRUE),
    ('INVERTER_CHECKOUT', 'INVENTORY', 'Xuất hoặc mượn biến tần', 'Xuất hoặc mượn biến tần khỏi kho', TRUE),
    ('INVERTER_RETURN', 'INVENTORY', 'Trả biến tần về kho', 'Trả lại biến tần đã mượn vào kho', TRUE),
    ('INVERTER_TRANSFER_REQUEST', 'INVENTORY', 'Yêu cầu chuyển kho biến tần', 'Tạo yêu cầu chuyển biến tần từ đơn sửa chữa vào kho', TRUE),
    ('INVERTER_TRANSFER_REVIEW', 'INVENTORY', 'Duyệt chuyển kho biến tần', 'Chấp nhận hoặc từ chối yêu cầu chuyển biến tần vào kho', TRUE),

    -- Danh mục chi tiết dịch vụ (Service Catalog)
    ('SERVICE_CATALOG_VIEW', 'SERVICE', 'Xem danh mục dịch vụ', 'Xem danh sách quản trị chi tiết dịch vụ ứng dụng', TRUE),
    ('SERVICE_CATALOG_CREATE', 'SERVICE', 'Tạo dịch vụ', 'Thêm dịch vụ mới vào danh mục hiển thị', TRUE),
    ('SERVICE_CATALOG_UPDATE', 'SERVICE', 'Sửa dịch vụ', 'Chỉnh sửa nội dung và bật/tắt dịch vụ', TRUE),
    ('SERVICE_CATALOG_DELETE', 'SERVICE', 'Xóa dịch vụ', 'Xóa dịch vụ khỏi danh mục hiển thị', TRUE),

    -- Báo giá, bảng giá & quy trình sửa chữa
    ('REPAIR_QUOTATION_APPROVE', 'REPAIR', 'Duyệt báo giá sửa chữa', 'Phê duyệt hoặc từ chối báo giá trước khi gửi khách hàng', TRUE),
    ('REPAIR_PRICING_MANAGE', 'REPAIR', 'Quản lý bảng giá & bảo hành', 'Cấu hình bảng giá lỗi kỹ thuật, gói và chính sách bảo hành', TRUE),
    ('REPAIR_WORKFLOW_MANAGE', 'REPAIR', 'Cấu hình quy trình sửa chữa', 'Thêm, sửa, xóa và sắp xếp các bước quy trình sửa chữa', TRUE),

    -- Yêu cầu đặt lịch & đánh giá khách hàng
    ('CUSTOMER_REQUEST_REVIEW', 'CUSTOMER', 'Duyệt yêu cầu & phản hồi KH', 'Duyệt yêu cầu đặt lịch sửa chữa và phản hồi đánh giá khách hàng', TRUE),

    -- Duyệt khai báo công tác
    ('FIELD_WORK_REVIEW', 'ATTENDANCE', 'Duyệt khai báo công tác', 'Phê duyệt hoặc từ chối ngày khai báo công tác của nhân viên', TRUE),

    -- Hệ thống (Media Cleanup & Terminal)
    ('MEDIA_CLEANUP_MANAGE', 'SYSTEM', 'Quản trị Media Cleanup', 'Giám sát, lập lịch và dọn dẹp tệp media hệ thống', TRUE),
    ('SYSTEM_TERMINAL', 'SYSTEM', 'Terminal quản trị hệ thống', 'Truy cập terminal và nhật ký hoạt động hệ thống', TRUE),

    -- Tài khoản nội bộ
    ('ACCOUNT_CREATE', 'AUTH', 'Tạo tài khoản nhân viên', 'Tạo mới tài khoản nhân viên hệ thống', TRUE)
ON CONFLICT (code) DO UPDATE
SET module = EXCLUDED.module,
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    assignable = TRUE,
    updated_at = NOW();

-- 1. SUPER_ADMIN luôn có toàn bộ quyền assignable (trừ CUSTOMER_PORTAL_VIEW)
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND p.code IN (
      'INVERTER_CREATE', 'INVERTER_UPDATE', 'INVERTER_DELETE', 'INVERTER_CHECKOUT', 'INVERTER_RETURN',
      'INVERTER_TRANSFER_REQUEST', 'INVERTER_TRANSFER_REVIEW',
      'SERVICE_CATALOG_VIEW', 'SERVICE_CATALOG_CREATE', 'SERVICE_CATALOG_UPDATE', 'SERVICE_CATALOG_DELETE',
      'REPAIR_QUOTATION_APPROVE', 'REPAIR_PRICING_MANAGE', 'REPAIR_WORKFLOW_MANAGE',
      'CUSTOMER_REQUEST_REVIEW',
      'FIELD_WORK_REVIEW',
      'MEDIA_CLEANUP_MANAGE', 'SYSTEM_TERMINAL',
      'ACCOUNT_CREATE'
  )
ON CONFLICT DO NOTHING;

-- 2. Kế thừa nhóm INVERTER_* theo các role hiện có quyền BOARD_* tương ứng
INSERT INTO role_permissions (role_id, permission_id)
SELECT rp.role_id, target.id
FROM (VALUES
    ('BOARD_CREATE', 'INVERTER_CREATE'),
    ('BOARD_UPDATE', 'INVERTER_UPDATE'),
    ('BOARD_DELETE', 'INVERTER_DELETE'),
    ('BOARD_CHECKOUT', 'INVERTER_CHECKOUT'),
    ('BOARD_RETURN', 'INVERTER_RETURN')
) AS m(src_code, dst_code)
JOIN permissions src ON src.code = m.src_code
JOIN role_permissions rp ON rp.permission_id = src.id
JOIN permissions target ON target.code = m.dst_code
ON CONFLICT DO NOTHING;

-- Kế thừa luôn user_permissions override từ BOARD_* -> INVERTER_* cho các user đã cấu hình riêng trước đó
INSERT INTO user_permissions (user_id, permission_id, granted, granted_by, granted_at)
SELECT up.user_id, target.id, up.granted, up.granted_by, up.granted_at
FROM (VALUES
    ('BOARD_CREATE', 'INVERTER_CREATE'),
    ('BOARD_UPDATE', 'INVERTER_UPDATE'),
    ('BOARD_DELETE', 'INVERTER_DELETE'),
    ('BOARD_CHECKOUT', 'INVERTER_CHECKOUT'),
    ('BOARD_RETURN', 'INVERTER_RETURN')
) AS m(src_code, dst_code)
JOIN permissions src ON src.code = m.src_code
JOIN user_permissions up ON up.permission_id = src.id
JOIN permissions target ON target.code = m.dst_code
ON CONFLICT DO NOTHING;

-- 3. Kế thừa nhóm SERVICE_CATALOG_* theo các role hiện có quyền BANNER_* tương ứng
INSERT INTO role_permissions (role_id, permission_id)
SELECT rp.role_id, target.id
FROM (VALUES
    ('BANNER_VIEW', 'SERVICE_CATALOG_VIEW'),
    ('BANNER_CREATE', 'SERVICE_CATALOG_CREATE'),
    ('BANNER_UPDATE', 'SERVICE_CATALOG_UPDATE'),
    ('BANNER_DELETE', 'SERVICE_CATALOG_DELETE')
) AS m(src_code, dst_code)
JOIN permissions src ON src.code = m.src_code
JOIN role_permissions rp ON rp.permission_id = src.id
JOIN permissions target ON target.code = m.dst_code
ON CONFLICT DO NOTHING;

INSERT INTO user_permissions (user_id, permission_id, granted, granted_by, granted_at)
SELECT up.user_id, target.id, up.granted, up.granted_by, up.granted_at
FROM (VALUES
    ('BANNER_VIEW', 'SERVICE_CATALOG_VIEW'),
    ('BANNER_CREATE', 'SERVICE_CATALOG_CREATE'),
    ('BANNER_UPDATE', 'SERVICE_CATALOG_UPDATE'),
    ('BANNER_DELETE', 'SERVICE_CATALOG_DELETE')
) AS m(src_code, dst_code)
JOIN permissions src ON src.code = m.src_code
JOIN user_permissions up ON up.permission_id = src.id
JOIN permissions target ON target.code = m.dst_code
ON CONFLICT DO NOTHING;

-- 4. Tạo yêu cầu chuyển kho biến tần: ADMIN, MANAGER, TECHNICIAN, WAREHOUSE, EMPLOYEE
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code IN ('ADMIN', 'MANAGER', 'TECHNICIAN', 'WAREHOUSE', 'EMPLOYEE')
  AND p.code = 'INVERTER_TRANSFER_REQUEST'
ON CONFLICT DO NOTHING;

-- 5. Quyền quản trị cấp ADMIN: duyệt chuyển kho, duyệt công tác, Media Cleanup, Terminal, tạo tài khoản
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code = 'ADMIN'
  AND p.code IN (
      'INVERTER_TRANSFER_REVIEW',
      'FIELD_WORK_REVIEW',
      'MEDIA_CLEANUP_MANAGE',
      'SYSTEM_TERMINAL',
      'ACCOUNT_CREATE'
  )
ON CONFLICT DO NOTHING;

-- 6. Quyền cấp ADMIN & MANAGER: duyệt báo giá, quản lý bảng giá/bảo hành, cấu hình quy trình, duyệt yêu cầu/phản hồi KH
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code IN ('ADMIN', 'MANAGER')
  AND p.code IN (
      'REPAIR_QUOTATION_APPROVE',
      'REPAIR_PRICING_MANAGE',
      'REPAIR_WORKFLOW_MANAGE',
      'CUSTOMER_REQUEST_REVIEW'
  )
ON CONFLICT DO NOTHING;
