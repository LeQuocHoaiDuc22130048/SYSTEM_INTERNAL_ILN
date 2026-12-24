-- V98: Bổ sung các trường quản lý thông tin "Giới thiệu về chúng tôi" cho ứng dụng khách hàng
ALTER TABLE portal_support_configs
    ADD COLUMN IF NOT EXISTS about_section_title VARCHAR(150) NOT NULL DEFAULT 'Giới thiệu về chúng tôi',
    ADD COLUMN IF NOT EXISTS about_card_title VARCHAR(200) NOT NULL DEFAULT 'Inverter Like New',
    ADD COLUMN IF NOT EXISTS about_sheet_title VARCHAR(250) NOT NULL DEFAULT 'Giới thiệu về Inverter Like New',
    ADD COLUMN IF NOT EXISTS about_description TEXT NOT NULL DEFAULT 'Đơn vị chuyên sâu trong sửa chữa, bảo trì và bảo hành biến tần năng lượng mặt trời & công nghiệp tại Việt Nam với quy trình minh bạch, thiết bị đo kiểm chuẩn hãng và đội ngũ kỹ sư giàu kinh nghiệm.',
    ADD COLUMN IF NOT EXISTS about_highlights_json TEXT NOT NULL DEFAULT '[]',
    ADD COLUMN IF NOT EXISTS about_image_url VARCHAR(1000),
    ADD COLUMN IF NOT EXISTS about_workshop_name VARCHAR(200) NOT NULL DEFAULT 'Trung tâm kỹ thuật LikeNew',
    ADD COLUMN IF NOT EXISTS about_website_url VARCHAR(500),
    ADD COLUMN IF NOT EXISTS about_email VARCHAR(200),
    ADD COLUMN IF NOT EXISTS about_visible BOOLEAN NOT NULL DEFAULT TRUE;

UPDATE portal_support_configs
SET about_section_title = COALESCE(NULLIF(BTRIM(about_section_title), ''), 'Giới thiệu về chúng tôi'),
    about_card_title = COALESCE(NULLIF(BTRIM(about_card_title), ''), 'Inverter Like New'),
    about_sheet_title = COALESCE(NULLIF(BTRIM(about_sheet_title), ''), 'Giới thiệu về Inverter Like New'),
    about_description = COALESCE(
        NULLIF(BTRIM(about_description), ''),
        'Đơn vị chuyên sâu trong sửa chữa, bảo trì và bảo hành biến tần năng lượng mặt trời & công nghiệp tại Việt Nam với quy trình minh bạch, thiết bị đo kiểm chuẩn hãng và đội ngũ kỹ sư giàu kinh nghiệm.'
    ),
    about_highlights_json = COALESCE(NULLIF(BTRIM(about_highlights_json), ''), '[]'),
    about_workshop_name = COALESCE(NULLIF(BTRIM(about_workshop_name), ''), 'Trung tâm kỹ thuật LikeNew'),
    about_visible = COALESCE(about_visible, TRUE)
WHERE id = '00000000-0000-0000-0000-000000000001';
