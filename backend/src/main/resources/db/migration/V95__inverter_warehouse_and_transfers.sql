-- V95: Inverter Warehouse & Repair-Order-to-Warehouse Transfer Approval Workflow

CREATE TABLE IF NOT EXISTS inverter_items (
    id                      UUID                        NOT NULL,
    created_at              TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by              UUID,
    updated_by              UUID,
    is_deleted              BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at              TIMESTAMP WITHOUT TIME ZONE,
    qr_code                 VARCHAR(100)                NOT NULL,
    name                    TEXT                        NOT NULL,
    brand                   VARCHAR(100),
    model                   VARCHAR(120),
    power_rating            VARCHAR(80),
    voltage_spec            VARCHAR(80),
    serial_number           VARCHAR(100),
    condition_status        VARCHAR(30)                 NOT NULL DEFAULT 'LIKENEW',
    status                  VARCHAR(30)                 NOT NULL DEFAULT 'AVAILABLE',
    location                VARCHAR(255),
    current_location_id     UUID,
    source_repair_order_id  UUID,
    source_order_code       VARCHAR(50),
    received_date           DATE,
    description             TEXT,
    note                    TEXT,
    CONSTRAINT pk_inverter_items PRIMARY KEY (id),
    CONSTRAINT fk_inverter_items_location FOREIGN KEY (current_location_id) REFERENCES store_locations(id),
    CONSTRAINT fk_inverter_items_repair_order FOREIGN KEY (source_repair_order_id) REFERENCES repair_orders(id)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_inverter_items_qr_code
    ON inverter_items (qr_code);

CREATE UNIQUE INDEX IF NOT EXISTS uq_inverter_items_serial_active
    ON inverter_items (serial_number)
    WHERE is_deleted = FALSE AND serial_number IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_inverter_items_location
    ON inverter_items (current_location_id)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_inverter_items_status
    ON inverter_items (status)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_inverter_items_source_order
    ON inverter_items (source_repair_order_id)
    WHERE source_repair_order_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS inverter_checkouts (
    id                  UUID                        NOT NULL,
    created_at          TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by          UUID,
    updated_by          UUID,
    is_deleted          BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at          TIMESTAMP WITHOUT TIME ZONE,
    inverter_item_id    UUID                        NOT NULL,
    taken_by            UUID                        NOT NULL,
    repair_order_id     UUID,
    taken_at            TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    returned_at         TIMESTAMP WITHOUT TIME ZONE,
    purpose             VARCHAR(255),
    customer_or_project VARCHAR(255),
    notes               TEXT,
    checkout_status     VARCHAR(20)                 NOT NULL DEFAULT 'OPEN',
    CONSTRAINT pk_inverter_checkouts PRIMARY KEY (id),
    CONSTRAINT fk_inverter_checkouts_item FOREIGN KEY (inverter_item_id) REFERENCES inverter_items(id)
);

CREATE INDEX IF NOT EXISTS idx_inverter_checkouts_item_id
    ON inverter_checkouts (inverter_item_id)
    WHERE is_deleted = FALSE;

CREATE TABLE IF NOT EXISTS inverter_transfer_requests (
    id                  UUID                        NOT NULL,
    created_at          TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    created_by          UUID,
    updated_by          UUID,
    is_deleted          BOOLEAN                     NOT NULL DEFAULT FALSE,
    deleted_at          TIMESTAMP WITHOUT TIME ZONE,
    repair_order_id     UUID                        NOT NULL,
    order_code          VARCHAR(50)                 NOT NULL,
    inverter_name       TEXT                        NOT NULL,
    brand               VARCHAR(100),
    model               VARCHAR(120),
    power_rating        VARCHAR(80),
    voltage_spec        VARCHAR(80),
    serial_number       VARCHAR(100),
    condition_status    VARCHAR(30)                 NOT NULL DEFAULT 'REPAIRED',
    target_location     VARCHAR(255),
    target_location_id  UUID,
    reason              TEXT,
    note                TEXT,
    status              VARCHAR(20)                 NOT NULL DEFAULT 'PENDING',
    requested_by        UUID                        NOT NULL,
    requested_at        TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    reviewed_by         UUID,
    reviewed_at         TIMESTAMP WITHOUT TIME ZONE,
    review_note         TEXT,
    created_inverter_id UUID,
    CONSTRAINT pk_inverter_transfer_requests PRIMARY KEY (id),
    CONSTRAINT fk_itr_repair_order FOREIGN KEY (repair_order_id) REFERENCES repair_orders(id),
    CONSTRAINT fk_itr_target_location FOREIGN KEY (target_location_id) REFERENCES store_locations(id),
    CONSTRAINT fk_itr_created_inverter FOREIGN KEY (created_inverter_id) REFERENCES inverter_items(id)
);

CREATE INDEX IF NOT EXISTS idx_itr_repair_order
    ON inverter_transfer_requests (repair_order_id)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_itr_status
    ON inverter_transfer_requests (status)
    WHERE is_deleted = FALSE;

ALTER TABLE stock_movements
    ADD COLUMN IF NOT EXISTS inverter_item_id UUID;

CREATE INDEX IF NOT EXISTS idx_stock_movements_inverter_item_id
    ON stock_movements (inverter_item_id)
    WHERE inverter_item_id IS NOT NULL;
