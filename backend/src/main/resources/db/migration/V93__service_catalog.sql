-- V93: Quản lý danh mục & chi tiết dịch vụ hiển thị trên ứng dụng khách hàng (public + admin CRUD)
CREATE TABLE IF NOT EXISTS service_catalog_items (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code                VARCHAR(60)  NOT NULL UNIQUE,
    title               VARCHAR(200) NOT NULL,
    subtitle            VARCHAR(300),
    description         TEXT,
    highlights_json     TEXT         NOT NULL DEFAULT '[]',
    processing_time     VARCHAR(150) NOT NULL DEFAULT 'Trong 24 - 48 giờ',
    icon_key            VARCHAR(50)  NOT NULL DEFAULT 'wrench',
    image_url           VARCHAR(500),
    primary_cta_label   VARCHAR(80)  NOT NULL DEFAULT 'Đặt lịch ngay',
    secondary_cta_label VARCHAR(80)  NOT NULL DEFAULT 'Liên hệ tư vấn',
    display_order       INT          NOT NULL DEFAULT 0,
    is_active           BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          UUID,
    updated_by          UUID,
    is_deleted          BOOLEAN      NOT NULL DEFAULT FALSE,
    deleted_at          TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_service_catalog_active_order
    ON service_catalog_items (is_deleted, is_active, display_order);

INSERT INTO service_catalog_items (
    code, title, subtitle, description, highlights_json, processing_time,
    icon_key, primary_cta_label, secondary_cta_label, display_order, is_active
) VALUES
(
    'repair',
    'Sửa chữa biến tần',
    'Giải pháp nhanh chóng, chuyên nghiệp',
    'Chẩn đoán chuyên sâu lỗi phần cứng, bo nguồn, IGBT và mạch điều khiển trên mọi dòng biến tần công nghiệp & năng lượng mặt trời.',
    '["Kiểm tra lỗi chính xác","Thay thế linh kiện chính hãng","Bảo hành dịch vụ sau sửa chữa"]',
    'Trong 24 - 48 giờ',
    'wrench',
    'Đặt lịch ngay',
    'Liên hệ tư vấn',
    0,
    TRUE
),
(
    'maintenance',
    'Bảo trì định kỳ',
    'Kéo dài tuổi thọ, vận hành ổn định',
    'Quy trình bảo dưỡng chuẩn hãng giúp giảm thiểu rủi ro dừng máy đột ngột và tối ưu hiệu suất hoạt động của hệ thống biến tần.',
    '["Vệ sinh bo mạch & hệ thống tản nhiệt","Đo kiểm tụ nguồn, IGBT và cảm biến","Báo cáo tình trạng & khuyến nghị phòng ngừa"]',
    'Trong 4 - 24 giờ',
    'settings',
    'Đặt lịch ngay',
    'Liên hệ tư vấn',
    1,
    TRUE
),
(
    'warranty',
    'Bảo hành điện tử',
    'Minh bạch, tra cứu mọi lúc mọi nơi',
    'Quản lý thông tin bảo hành trực tuyến theo mã đơn và số sê-ri thiết bị, tiếp nhận xử lý bảo hành ưu tiên nhanh chóng.',
    '["Kích hoạt bảo hành theo mã đơn & số sê-ri","Theo dõi thời hạn bảo hành trực tuyến 24/7","Hỗ trợ tiếp nhận bảo hành ưu tiên nhanh chóng"]',
    'Xử lý ưu tiên 12 - 24 giờ',
    'shield',
    'Đặt lịch ngay',
    'Liên hệ tư vấn',
    2,
    TRUE
),
(
    'protection',
    'Bảo vệ thiết bị',
    'Giám sát kỹ thuật & ứng cứu sự cố 24/7',
    'Tư vấn giải pháp chống sét lan truyền, bảo vệ quá áp/quá dòng và hỗ trợ chẩn đoán từ xa cùng đội ngũ kỹ sư LikeNew.',
    '["Tư vấn cấu hình bảo vệ quá áp, quá dòng","Hỗ trợ chẩn đoán từ xa cùng kỹ sư chuyên môn","Cung cấp thiết bị dự phòng khi sự cố khẩn cấp"]',
    'Hỗ trợ trực tuyến 24/7',
    'headset',
    'Đặt lịch ngay',
    'Liên hệ tư vấn',
    3,
    TRUE
)
ON CONFLICT (code) DO NOTHING;
