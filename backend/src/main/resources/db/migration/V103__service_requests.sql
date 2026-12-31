-- V103: Tách riêng bảng yêu cầu đặt lịch dịch vụ (service_requests) khỏi yêu cầu sửa chữa / đơn sửa chữa
CREATE TABLE IF NOT EXISTS service_requests
(
    id                 UUID         NOT NULL DEFAULT gen_random_uuid(),
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by         UUID,
    updated_by         UUID,
    is_deleted         BOOLEAN      NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ,
    request_code       VARCHAR(30)  NOT NULL UNIQUE,
    customer_id        UUID         NOT NULL,
    customer_user_id   UUID,
    customer_name      VARCHAR(150) NOT NULL,
    customer_phone     VARCHAR(30),
    service_catalog_id UUID,
    service_code       VARCHAR(60),
    service_title      VARCHAR(200) NOT NULL,
    equipment_scope    VARCHAR(300),
    preferred_schedule VARCHAR(120),
    service_address    VARCHAR(500),
    notes              TEXT         NOT NULL,
    priority           VARCHAR(20)  NOT NULL DEFAULT 'NORMAL',
    status             VARCHAR(30)  NOT NULL DEFAULT 'PENDING',
    assigned_to        UUID,
    assigned_to_name   VARCHAR(150),
    handled_by         UUID,
    handled_by_name    VARCHAR(150),
    handled_at         TIMESTAMPTZ,
    admin_note         TEXT,
    rejection_reason   TEXT,
    CONSTRAINT pk_service_requests PRIMARY KEY (id)
);

CREATE INDEX IF NOT EXISTS idx_service_requests_status
    ON service_requests (status, created_at DESC)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_service_requests_customer
    ON service_requests (customer_id, created_at DESC)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_service_requests_code
    ON service_requests (service_code)
    WHERE is_deleted = FALSE;

-- Di chuyển idempotent các yêu cầu dịch vụ cũ từng lưu tạm trong customer_repair_requests
INSERT INTO service_requests (
    id, created_at, updated_at, created_by, updated_by, is_deleted, deleted_at,
    request_code, customer_id, customer_user_id, customer_name, customer_phone,
    service_title, notes, priority, status,
    handled_by, handled_by_name, handled_at, admin_note, rejection_reason
)
SELECT
    id, created_at, updated_at, created_by, updated_by, FALSE, NULL,
    request_code, customer_id, customer_user_id, customer_name, customer_phone,
    COALESCE(NULLIF(TRIM(REGEXP_REPLACE(device_name, '^\[Dịch vụ\]\s*', '')), ''), device_name),
    issue_description,
    priority,
    CASE status WHEN 'APPROVED' THEN 'CONFIRMED' ELSE status END,
    reviewed_by, reviewed_by_name, reviewed_at, review_note, rejection_reason
FROM customer_repair_requests
WHERE is_deleted = FALSE
  AND (device_name LIKE '[Dịch vụ]%' OR device_type = 'Dịch vụ kỹ thuật')
ON CONFLICT (request_code) DO NOTHING;

UPDATE customer_repair_requests
SET is_deleted = TRUE,
    deleted_at = NOW()
WHERE is_deleted = FALSE
  AND (device_name LIKE '[Dịch vụ]%' OR device_type = 'Dịch vụ kỹ thuật');
