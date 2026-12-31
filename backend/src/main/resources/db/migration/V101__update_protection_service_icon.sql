-- V101: Cập nhật icon dịch vụ "Bảo vệ thiết bị" từ headset sang protection (khiên bảo vệ)
UPDATE service_catalog_items
SET icon_key = 'protection',
    updated_at = NOW()
WHERE code = 'protection'
  AND icon_key = 'headset';
