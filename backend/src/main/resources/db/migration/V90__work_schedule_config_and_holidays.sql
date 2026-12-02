-- V90: Cấu hình lịch làm việc chung (giờ hành chính, ca làm việc, OT) và danh sách ngày lễ/nghỉ lễ

CREATE TABLE IF NOT EXISTS work_schedule_configs
(
    id                      INT PRIMARY KEY DEFAULT 1,
    morning_start           TIME WITHOUT TIME ZONE NOT NULL DEFAULT '08:30:00',
    morning_end             TIME WITHOUT TIME ZONE NOT NULL DEFAULT '12:00:00',
    afternoon_start         TIME WITHOUT TIME ZONE NOT NULL DEFAULT '13:30:00',
    afternoon_end           TIME WITHOUT TIME ZONE NOT NULL DEFAULT '17:30:00',
    late_grace_minutes      INT                    NOT NULL DEFAULT 15,
    overtime_start          TIME WITHOUT TIME ZONE NOT NULL DEFAULT '17:30:00',
    overtime_min_checkout   TIME WITHOUT TIME ZONE NOT NULL DEFAULT '21:00:00',
    overtime_work_day_credit DOUBLE PRECISION      NOT NULL DEFAULT 1.5,
    sunday_work_day_credit  DOUBLE PRECISION       NOT NULL DEFAULT 1.5,
    standard_work_days      DOUBLE PRECISION       NOT NULL DEFAULT 26.0,
    updated_at              TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_by              UUID,
    CONSTRAINT chk_work_schedule_config_singleton CHECK (id = 1)
);

INSERT INTO work_schedule_configs (
    id,
    morning_start,
    morning_end,
    afternoon_start,
    afternoon_end,
    late_grace_minutes,
    overtime_start,
    overtime_min_checkout,
    overtime_work_day_credit,
    sunday_work_day_credit,
    standard_work_days,
    updated_at
) VALUES (
    1,
    '08:30:00',
    '12:00:00',
    '13:30:00',
    '17:30:00',
    15,
    '17:30:00',
    '21:00:00',
    1.5,
    1.5,
    26.0,
    CURRENT_TIMESTAMP
) ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS work_holidays
(
    id                   UUID                   NOT NULL,
    created_at           TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by           UUID,
    updated_by           UUID,
    is_deleted           BOOLEAN                NOT NULL DEFAULT FALSE,
    deleted_at           TIMESTAMP WITHOUT TIME ZONE,
    holiday_date         DATE                   NOT NULL,
    name                 VARCHAR(200)           NOT NULL,
    work_day_credit      DOUBLE PRECISION       NOT NULL DEFAULT 1.0,
    worked_work_day_credit DOUBLE PRECISION     NOT NULL DEFAULT 2.0,
    note                 TEXT,
    CONSTRAINT pk_work_holidays PRIMARY KEY (id)
);

CREATE UNIQUE INDEX IF NOT EXISTS ux_work_holidays_date_active
    ON work_holidays (holiday_date)
    WHERE is_deleted = FALSE;

CREATE INDEX IF NOT EXISTS idx_work_holidays_date
    ON work_holidays (holiday_date)
    WHERE is_deleted = FALSE;

-- Bổ sung tùy chỉnh chi tiết ca/OT cho lịch làm việc riêng của nhân viên (tùy chọn, null = theo cấu hình chung)
ALTER TABLE work_schedules
    ADD COLUMN IF NOT EXISTS morning_end TIME WITHOUT TIME ZONE,
    ADD COLUMN IF NOT EXISTS afternoon_start TIME WITHOUT TIME ZONE,
    ADD COLUMN IF NOT EXISTS overtime_start TIME WITHOUT TIME ZONE,
    ADD COLUMN IF NOT EXISTS overtime_min_checkout TIME WITHOUT TIME ZONE;
