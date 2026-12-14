-- V92: Media Cleanup for Expired Warranty Orders & Selective/Scheduled Deletion

ALTER TABLE media_cleanup_schedule_config
    ADD COLUMN IF NOT EXISTS clean_expired_warranty_orders BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS default_warranty_months INTEGER NOT NULL DEFAULT 6,
    ADD COLUMN IF NOT EXISTS warranty_grace_days INTEGER NOT NULL DEFAULT 30,
    ADD COLUMN IF NOT EXISTS clean_cancelled_orders BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS cancelled_order_ttl_days INTEGER NOT NULL DEFAULT 30;

ALTER TABLE repair_orders
    ADD COLUMN IF NOT EXISTS media_cleanup_exempt BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS media_scheduled_delete_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS media_cleaned_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE media_assets
    ADD COLUMN IF NOT EXISTS cleanup_exempt BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS scheduled_delete_by VARCHAR(100);

CREATE INDEX IF NOT EXISTS idx_repair_orders_media_cleanup
    ON repair_orders (is_deleted, status, media_cleanup_exempt, delivered_at);

CREATE INDEX IF NOT EXISTS idx_repair_orders_media_scheduled_delete
    ON repair_orders (media_scheduled_delete_at)
    WHERE media_scheduled_delete_at IS NOT NULL AND is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_media_assets_filter_lookup
    ON media_assets (status, bucket_name, module_source, cleanup_exempt, file_size DESC);
