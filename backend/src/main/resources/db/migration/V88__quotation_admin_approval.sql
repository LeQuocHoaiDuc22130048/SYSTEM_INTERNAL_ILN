ALTER TABLE repair_quotations
    ADD COLUMN IF NOT EXISTS submitted_by UUID,
    ADD COLUMN IF NOT EXISTS submitted_for_approval_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS approved_by UUID,
    ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS admin_rejection_reason TEXT;

CREATE INDEX IF NOT EXISTS idx_repair_quotations_status_active
    ON repair_quotations (status)
    WHERE is_deleted = FALSE;
