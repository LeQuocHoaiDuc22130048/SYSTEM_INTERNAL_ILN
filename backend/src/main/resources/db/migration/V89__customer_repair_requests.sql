CREATE TABLE IF NOT EXISTS customer_repair_requests
(
    id                UUID         NOT NULL,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by        UUID,
    updated_by        UUID,
    is_deleted        BOOLEAN      NOT NULL DEFAULT FALSE,
    deleted_at        TIMESTAMPTZ,
    request_code      VARCHAR(30)  NOT NULL UNIQUE,
    customer_id       UUID         NOT NULL,
    customer_user_id  UUID,
    customer_name     VARCHAR(150) NOT NULL,
    customer_phone    VARCHAR(30),
    device_name       VARCHAR(200) NOT NULL,
    device_type       VARCHAR(100),
    serial_number     VARCHAR(100),
    issue_description TEXT         NOT NULL,
    images            TEXT,
    priority          VARCHAR(20)  NOT NULL DEFAULT 'NORMAL',
    status            VARCHAR(30)  NOT NULL DEFAULT 'PENDING',
    reviewed_by       UUID,
    reviewed_by_name  VARCHAR(150),
    reviewed_at       TIMESTAMPTZ,
    review_note       TEXT,
    rejection_reason  TEXT,
    linked_order_id   UUID,
    linked_order_code VARCHAR(50),
    CONSTRAINT pk_customer_repair_requests PRIMARY KEY (id)
);

CREATE INDEX IF NOT EXISTS idx_customer_repair_requests_status
    ON customer_repair_requests (status, created_at DESC)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_customer_repair_requests_customer
    ON customer_repair_requests (customer_id, created_at DESC)
    WHERE is_deleted = FALSE;
