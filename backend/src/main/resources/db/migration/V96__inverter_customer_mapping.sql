-- V96: Ánh xạ thông tin Khách hàng & Ngày nhận từ Đơn hàng sửa chữa sang Kho Biến Tần
ALTER TABLE inverter_items
    ADD COLUMN IF NOT EXISTS customer_id UUID NULL,
    ADD COLUMN IF NOT EXISTS customer_name VARCHAR(200) NULL,
    ADD COLUMN IF NOT EXISTS customer_phone VARCHAR(50) NULL;

CREATE INDEX IF NOT EXISTS idx_inverter_items_customer_id
    ON inverter_items(customer_id) WHERE is_deleted = false;

CREATE INDEX IF NOT EXISTS idx_inverter_items_customer_name
    ON inverter_items(LOWER(customer_name)) WHERE is_deleted = false AND customer_name IS NOT NULL;

ALTER TABLE inverter_transfer_requests
    ADD COLUMN IF NOT EXISTS customer_id UUID NULL,
    ADD COLUMN IF NOT EXISTS customer_name VARCHAR(200) NULL,
    ADD COLUMN IF NOT EXISTS customer_phone VARCHAR(50) NULL,
    ADD COLUMN IF NOT EXISTS received_date DATE NULL;
