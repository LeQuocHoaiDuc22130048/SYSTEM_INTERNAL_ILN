-- V84: Repair Service Pricing Catalog, Warranty Packages, Quotation Discounts & Blank Bank Defaults

-- 1. Remove hardcoded bank defaults on portal_support_configs so blank values stay blank
ALTER TABLE portal_support_configs
    ALTER COLUMN bank_name SET DEFAULT '',
    ALTER COLUMN bank_bin SET DEFAULT '',
    ALTER COLUMN bank_account_number SET DEFAULT '',
    ALTER COLUMN bank_account_holder SET DEFAULT '';

-- 2. Add per-device discount/adjustment support to repair_quotation_items
ALTER TABLE repair_quotation_items
    ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(15, 2) NOT NULL DEFAULT 0;

-- 3. Master catalog of technical faults, replacement parts, and labor fees
CREATE TABLE IF NOT EXISTS repair_service_catalog (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(250) NOT NULL,
    category VARCHAR(40) NOT NULL DEFAULT 'TECHNICAL_FAULT',
    power_tier VARCHAR(50) NOT NULL DEFAULT 'ALL',
    severity VARCHAR(20) NOT NULL DEFAULT 'MEDIUM',
    default_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
    unit VARCHAR(40) NOT NULL DEFAULT 'Mạch',
    keywords VARCHAR(500),
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_by UUID,
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMP WITH TIME ZONE
);

CREATE INDEX IF NOT EXISTS idx_repair_service_catalog_active
    ON repair_service_catalog (is_active, category, sort_order)
    WHERE is_deleted = FALSE;

INSERT INTO repair_service_catalog (code, name, category, power_tier, severity, default_price, unit, keywords, description, sort_order)
VALUES
    ('ERR-IGBT-POWER', 'Hỏng công suất IGBT / Module công suất vào-ra', 'TECHNICAL_FAULT', 'ALL', 'CRITICAL', 2500000, 'Bộ', 'chết công suất,hỏng công suất,igbt,module công suất', 'Thay thế và cân chỉnh cụm công suất IGBT chính', 10),
    ('ERR-DRIVER-IGBT', 'Lỗi mạch kích IGBT / Driver công suất', 'TECHNICAL_FAULT', 'ALL', 'HIGH', 950000, 'Mạch', 'mạch kích,driver,kích mềm', 'Phục hồi mạch opto/driver điều khiển xung kích IGBT', 20),
    ('ERR-RELAY-ACDC', 'Hỏng relay đóng ngắt AC/DC', 'TECHNICAL_FAULT', 'ALL', 'MEDIUM', 750000, 'Cụm', 'relay,rơ le,hổng relay,cháy relay', 'Thay mới cụm relay đóng ngắt cao tải đầu ra/đầu vào', 30),
    ('ERR-PSU-XFMR', 'Cháy biến áp nguồn / Lỗi nguồn xung điều khiển', 'TECHNICAL_FAULT', 'ALL', 'HIGH', 1200000, 'Mạch', 'biến áp nguồn,nguồn xung,bo nguồn,mất nguồn', 'Sửa chữa nguồn cấp trước DC-DC và thay biến áp xung', 40),
    ('ERR-CAP-DC', 'Phồng / nổ tụ lọc nguồn DC Bus', 'TECHNICAL_FAULT', 'ALL', 'MEDIUM', 850000, 'Bộ', 'phồng tụ,cháy tụ,nổ tụ,tụ nguồn', 'Thay dàn tụ lọc công suất cao áp và vệ sinh mạch lực', 50),
    ('ERR-DSP-BOARD', 'Hư hỏng board xử lý DSP / Bo điều khiển AC-DC', 'TECHNICAL_FAULT', 'ALL', 'HIGH', 1800000, 'Bo', 'bo xử lí,bo xử lý,dsp,board ac,board dc,nổ linh kiện,thủng bo,quá dòng,nhiệt độ', 'Sửa chữa chuyên sâu vi mạch đo lường cảm biến & vi điều khiển DSP', 60),
    ('ERR-SURGE-MC4', 'Chết chống sét SPD / Cháy dây & đầu nối MC4', 'PART', 'ALL', 'MEDIUM', 450000, 'Bộ', 'chống sét,mc4,cháy dây,đứt dây', 'Thay module cắt lọc sét DC/AC và đầu cos/MC4 tiêu chuẩn', 70),
    ('SRV-TECH-LOAD', 'Công kỹ thuật vệ sinh, phủ keo cách điện & test tải xưởng', 'LABOR', 'ALL', 'LOW', 500000, 'Lần', 'kiểm tra tải,vệ sinh,công kỹ thuật', 'Vệ sinh công nghiệp, phủ sơn bảo vệ mạch và chạy thử tải thực tế', 80)
ON CONFLICT (code) DO NOTHING;

-- 4. Configurable warranty packages for quotations
CREATE TABLE IF NOT EXISTS repair_warranty_packages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) NOT NULL UNIQUE,
    label VARCHAR(150) NOT NULL,
    description VARCHAR(300),
    months INT NOT NULL DEFAULT 6,
    default_fee NUMERIC(15, 2) NOT NULL DEFAULT 0,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMP WITH TIME ZONE
);

INSERT INTO repair_warranty_packages (code, label, description, months, default_fee, is_default, sort_order)
VALUES
    ('STANDARD_6M', 'Bảo hành 6 tháng', 'Gói tiêu chuẩn đi kèm hạng mục sửa chữa', 6, 0, TRUE, 10),
    ('EXTENDED_12M', 'Bảo hành 1 năm', 'Bảo vệ toàn diện linh kiện thay thế & mạch công suất', 12, 500000, FALSE, 20)
ON CONFLICT (code) DO NOTHING;
