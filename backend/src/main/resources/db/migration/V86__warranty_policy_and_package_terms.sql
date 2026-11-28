-- V86: Editable warranty policy & per-package warranty terms

ALTER TABLE repair_warranty_packages
    ADD COLUMN IF NOT EXISTS policy_content TEXT;

UPDATE repair_warranty_packages
SET policy_content = '• Bảo hành miễn phí đối với đúng hạng mục mạch công suất và linh kiện đã thay thế trong báo giá.' || E'\n' ||
                     '• Tiếp nhận kiểm tra và xử lý bảo hành ưu tiên trong 24–48 giờ làm việc.' || E'\n' ||
                     '• Áp dụng khi tem bảo hành của xưởng còn nguyên vẹn, không rách hoặc tẩy xóa.'
WHERE code = 'STANDARD_6M' AND (policy_content IS NULL OR policy_content = '');

UPDATE repair_warranty_packages
SET policy_content = '• Bảo hành mở rộng 12 tháng toàn diện cho linh kiện công suất, bo nguồn và mạch điều khiển đã phục hồi.' || E'\n' ||
                     '• Ưu tiên xử lý nhanh trong 24 giờ, miễn phí công kiểm tra & cân chỉnh tải xưởng định kỳ.' || E'\n' ||
                     '• Hỗ trợ tư vấn kỹ thuật đấu nối & vận hành từ xa suốt thời gian bảo hành.'
WHERE code = 'EXTENDED_12M' AND (policy_content IS NULL OR policy_content = '');

ALTER TABLE portal_support_configs
    ADD COLUMN IF NOT EXISTS warranty_policy TEXT;

UPDATE portal_support_configs
SET warranty_policy = '1. Phạm vi bảo hành: Bảo hành miễn phí đối với các lỗi kỹ thuật và linh kiện đã được xưởng sửa chữa/thay thế theo biên bản bàn giao và phiếu báo giá đã duyệt.' || E'\n' ||
                      '2. Điều kiện tiếp nhận: Thiết bị còn trong thời hạn bảo hành, còn nguyên tem niêm phong bảo hành của xưởng và mã S/N trùng khớp hệ thống.' || E'\n' ||
                      '3. Trường hợp miễn trừ bảo hành: Hư hỏng do thiên tai, sét đánh lan truyền, ngập nước, côn trùng xâm nhập, đấu nối sai cực tính/quá áp vượt ngưỡng cho phép, hoặc thiết bị đã bị bên thứ ba tự ý tháo mở.' || E'\n' ||
                      '4. Thời gian xử lý: Xưởng cam kết kiểm tra phản hồi trong vòng 24 giờ kể từ khi nhận lại thiết bị bảo hành.'
WHERE warranty_policy IS NULL OR warranty_policy = '';
