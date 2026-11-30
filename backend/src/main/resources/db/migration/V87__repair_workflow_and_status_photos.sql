-- V87: Configurable Repair Workflow Steps & Status Update Photos

CREATE TABLE IF NOT EXISTS repair_workflow_steps
(
    id            UUID                        NOT NULL,
    created_at    TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by    UUID,
    updated_by    UUID,
    is_deleted    BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at    TIMESTAMP WITHOUT TIME ZONE,
    step_key      VARCHAR(60)                 NOT NULL,
    name          VARCHAR(120)                NOT NULL,
    description   TEXT,
    step_type     VARCHAR(20)                 NOT NULL DEFAULT 'MAIN',
    mapped_status VARCHAR(20)                 NOT NULL,
    display_order INTEGER                     NOT NULL DEFAULT 1,
    color         VARCHAR(20)                 NOT NULL DEFAULT '#3B82F6',
    icon          VARCHAR(40)                 NOT NULL DEFAULT 'wrench',
    active        BOOLEAN                     NOT NULL DEFAULT TRUE,
    is_system     BOOLEAN                     NOT NULL DEFAULT FALSE,
    CONSTRAINT pk_repair_workflow_steps PRIMARY KEY (id)
);

CREATE UNIQUE INDEX IF NOT EXISTS ux_repair_workflow_steps_key_active
    ON repair_workflow_steps (step_key)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_repair_workflow_steps_order
    ON repair_workflow_steps (step_type, display_order)
    WHERE is_deleted = FALSE;

-- Seed default repair workflow steps (5 main steps + 2 terminal statuses)
INSERT INTO repair_workflow_steps (id, step_key, name, description, step_type, mapped_status, display_order, color, icon, active, is_system)
VALUES
    ('a1000000-0000-4000-8000-000000000001', 'PENDING', 'Chưa kiểm tra', 'Thiết bị mới tiếp nhận, đang chờ kỹ thuật viên kiểm tra ban đầu', 'MAIN', 'PENDING', 1, '#F59E0B', 'inbox', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000002', 'CHECKING', 'Đang kiểm tra', 'Kỹ thuật viên đang đo kiểm, xác định nguyên nhân hư hỏng', 'MAIN', 'CHECKING', 2, '#3B82F6', 'search', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000003', 'IN_PROGRESS', 'Đang sửa', 'Đang thay thế linh kiện và khắc phục lỗi kỹ thuật', 'MAIN', 'IN_PROGRESS', 3, '#8B5CF6', 'wrench', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000004', 'COMPLETED', 'Hoàn thành', 'Đã hoàn thành sửa chữa và kiểm thử vận hành thiết bị', 'MAIN', 'COMPLETED', 4, '#10B981', 'check-circle', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000005', 'READY_TO_COMPLETE', 'Có thể hoàn thành', 'Thiết bị sẵn sàng hoàn tất và bàn giao cho khách hàng', 'MAIN', 'DELIVERED', 5, '#0D9488', 'package-check', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000101', 'CANCELLED', 'Đã hủy', 'Đơn sửa chữa đã hủy xử lý', 'TERMINAL', 'CANCELLED', 100, '#EF4444', 'x-circle', TRUE, TRUE),
    ('a1000000-0000-4000-8000-000000000102', 'RETURNED', 'Đã trả hàng', 'Đã hoàn trả thiết bị cho khách hàng', 'TERMINAL', 'RETURNED', 101, '#EC4899', 'rotate-ccw', TRUE, TRUE)
ON CONFLICT (id) DO NOTHING;

-- Link repair orders to workflow steps
ALTER TABLE repair_orders
    ADD COLUMN IF NOT EXISTS workflow_step_id UUID REFERENCES repair_workflow_steps (id);

CREATE INDEX IF NOT EXISTS idx_repair_orders_workflow_step_id
    ON repair_orders (workflow_step_id);

-- Enrich repair_timeline with workflow step metadata
ALTER TABLE repair_timeline
    ADD COLUMN IF NOT EXISTS workflow_step_id   UUID,
    ADD COLUMN IF NOT EXISTS workflow_step_key  VARCHAR(60),
    ADD COLUMN IF NOT EXISTS workflow_step_name VARCHAR(120),
    ADD COLUMN IF NOT EXISTS status_code        VARCHAR(30);

CREATE INDEX IF NOT EXISTS idx_repair_timeline_order_created
    ON repair_timeline (order_id, created_at DESC);

-- Link repair_images to timeline updates and workflow steps
ALTER TABLE repair_images
    ADD COLUMN IF NOT EXISTS timeline_id      UUID,
    ADD COLUMN IF NOT EXISTS workflow_step_id UUID;

CREATE INDEX IF NOT EXISTS idx_repair_images_timeline_id
    ON repair_images (timeline_id)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_repair_images_order_step
    ON repair_images (order_id, workflow_step_id)
    WHERE is_deleted = FALSE;

-- Backfill existing repair orders to default workflow steps
UPDATE repair_orders
SET workflow_step_id = CASE status
    WHEN 'PENDING' THEN 'a1000000-0000-4000-8000-000000000001'::uuid
    WHEN 'WAITING_FOR_CHECK' THEN 'a1000000-0000-4000-8000-000000000001'::uuid
    WHEN 'CHECKING' THEN 'a1000000-0000-4000-8000-000000000002'::uuid
    WHEN 'CHECKED' THEN 'a1000000-0000-4000-8000-000000000002'::uuid
    WHEN 'IN_PROGRESS' THEN 'a1000000-0000-4000-8000-000000000003'::uuid
    WHEN 'COMPLETED' THEN 'a1000000-0000-4000-8000-000000000004'::uuid
    WHEN 'DELIVERED' THEN 'a1000000-0000-4000-8000-000000000005'::uuid
    WHEN 'CANCELLED' THEN 'a1000000-0000-4000-8000-000000000101'::uuid
    WHEN 'RETURNED' THEN 'a1000000-0000-4000-8000-000000000102'::uuid
    ELSE 'a1000000-0000-4000-8000-000000000001'::uuid
END
WHERE workflow_step_id IS NULL;
