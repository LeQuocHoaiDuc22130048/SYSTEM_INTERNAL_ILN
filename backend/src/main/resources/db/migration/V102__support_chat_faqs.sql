-- V102: Quản lý câu hỏi thường gặp & câu trả lời có sẵn cho Chat hỗ trợ khách hàng
CREATE TABLE IF NOT EXISTS support_chat_faqs (
    id                 UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    question           VARCHAR(300) NOT NULL,
    short_label        VARCHAR(120),
    answer             TEXT         NOT NULL,
    category           VARCHAR(60)  NOT NULL DEFAULT 'GENERAL',
    display_order      INT          NOT NULL DEFAULT 0,
    show_as_quick_chip BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active          BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by         UUID,
    updated_by         UUID,
    is_deleted         BOOLEAN      NOT NULL DEFAULT FALSE,
    deleted_at         TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_support_chat_faqs_active_order
    ON support_chat_faqs (is_deleted, is_active, display_order);

INSERT INTO support_chat_faqs (
    id, question, short_label, answer, category, display_order, show_as_quick_chip, is_active
) VALUES
(
    'a1000000-0000-4000-8000-000000000001',
    'Thời gian bảo hành linh kiện thay thế là bao lâu?',
    'Chính sách bảo hành',
    'Inverter Like New bảo hành linh kiện thay thế từ 12 đến 24 tháng tùy dòng biến tần và hạng mục sửa chữa. Bạn có thể tra cứu hạn bảo hành trực tiếp tại mục Sổ bảo hành điện tử hoặc gửi mã đơn / số sê-ri ngay tại đây để kỹ thuật viên kiểm tra chi tiết.',
    'WARRANTY',
    1,
    TRUE,
    TRUE
),
(
    'a1000000-0000-4000-8000-000000000002',
    'Làm sao thay đổi lịch hẹn kỹ thuật viên?',
    'Đổi giờ hẹn',
    'Bạn được hỗ trợ đổi lịch hẹn kỹ thuật viên hoàn toàn miễn phí trước giờ hẹn ít nhất 2 tiếng. Vui lòng nhắn mã đơn hàng kèm khung giờ mới mong muốn ngay tại khung chat này hoặc gọi Hotline để điều phối viên xác nhận ngay.',
    'ORDER',
    2,
    TRUE,
    TRUE
),
(
    'a1000000-0000-4000-8000-000000000003',
    'Hệ thống có hỗ trợ xuất hóa đơn VAT không?',
    'Xuất hóa đơn VAT',
    'Có. Inverter Like New hỗ trợ xuất hóa đơn VAT điện tử trong vòng 24 giờ sau khi hoàn tất thanh toán. Quý khách vui lòng gửi tên doanh nghiệp, mã số thuế, địa chỉ và email nhận hóa đơn ngay tại khung chat này.',
    'BILLING',
    3,
    TRUE,
    TRUE
),
(
    'a1000000-0000-4000-8000-000000000004',
    'Chi phí kiểm tra lỗi tận nơi được tính thế nào?',
    'Phí kiểm tra lỗi',
    'Miễn phí công kiểm tra chẩn đoán lỗi khi khách hàng tiếp tục sửa chữa tại Inverter Like New. Mọi chi phí linh kiện và nhân công đều được báo giá minh bạch và chờ bạn xác nhận trước khi thực hiện.',
    'BILLING',
    4,
    FALSE,
    TRUE
),
(
    'a1000000-0000-4000-8000-000000000005',
    'Làm sao kiểm tra tiến độ đơn sửa chữa biến tần?',
    'Tiến độ đơn hàng',
    'Bạn có thể theo dõi tiến độ sửa chữa 5 bước theo thời gian thực tại mục Đơn hàng trên ứng dụng, hoặc chọn gắn mã đơn hàng ngay phía trên khung chat này để kỹ thuật viên kiểm tra và phản hồi thời gian hoàn tất dự kiến.',
    'ORDER',
    5,
    FALSE,
    TRUE
)
ON CONFLICT (id) DO NOTHING;
