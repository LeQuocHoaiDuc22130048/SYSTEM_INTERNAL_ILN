-- V90: System Notification Management (Broadcast Announcements + Editable Notification Templates)

CREATE TABLE IF NOT EXISTS system_announcements (
    id              UUID                        NOT NULL,
    created_at      TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by      UUID,
    updated_by      UUID,
    is_deleted      BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at      TIMESTAMP WITHOUT TIME ZONE,
    title           VARCHAR(200)                NOT NULL,
    body            TEXT                        NOT NULL,
    audience        VARCHAR(30)                 NOT NULL DEFAULT 'ALL',
    target_roles    VARCHAR(255),
    push_enabled    BOOLEAN                     NOT NULL DEFAULT TRUE,
    status          VARCHAR(30)                 NOT NULL DEFAULT 'SENT',
    sent_count      INTEGER                     NOT NULL DEFAULT 0,
    sent_at         TIMESTAMP WITHOUT TIME ZONE,
    created_by_name VARCHAR(150),
    updated_by_name VARCHAR(150),
    CONSTRAINT pk_system_announcements PRIMARY KEY (id)
);

CREATE INDEX IF NOT EXISTS idx_system_announcements_active_created
    ON system_announcements (is_deleted, created_at DESC);

CREATE TABLE IF NOT EXISTS notification_templates (
    id                     UUID                        NOT NULL,
    created_at             TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at             TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by             UUID,
    updated_by             UUID,
    is_deleted             BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at             TIMESTAMP WITHOUT TIME ZONE,
    type                   VARCHAR(50)                 NOT NULL,
    category               VARCHAR(40)                 NOT NULL,
    display_name           VARCHAR(150)                NOT NULL,
    description            VARCHAR(500),
    default_title_template VARCHAR(200)                NOT NULL,
    default_body_template  TEXT                        NOT NULL,
    title_template         VARCHAR(200)                NOT NULL,
    body_template          TEXT                        NOT NULL,
    enabled                BOOLEAN                     NOT NULL DEFAULT TRUE,
    push_enabled           BOOLEAN                     NOT NULL DEFAULT TRUE,
    CONSTRAINT pk_notification_templates PRIMARY KEY (id),
    CONSTRAINT uk_notification_templates_type UNIQUE (type)
);

CREATE INDEX IF NOT EXISTS idx_notifications_ref_lookup
    ON notifications (ref_type, ref_id)
    WHERE is_deleted = FALSE;

INSERT INTO permissions (code, module, name, description)
VALUES (
    'NOTIFICATION_MANAGE',
    'NOTIFICATION',
    'Quản lý thông báo hệ thống',
    'Tạo, chỉnh sửa, gửi thông báo chung và cấu hình mẫu thông báo tự động'
)
ON CONFLICT (code) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
CROSS JOIN permissions p
WHERE r.code IN ('SUPER_ADMIN', 'ADMIN', 'MANAGER')
  AND p.code = 'NOTIFICATION_MANAGE'
ON CONFLICT DO NOTHING;
