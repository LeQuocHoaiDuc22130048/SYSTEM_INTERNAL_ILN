package com.suachuabientan.system_internal.modules.customer.service;

import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

/**
 * Tầng điều phối phản hồi qua Zalo theo kiến trúc Adapter.
 * Hiện tại chạy chế độ DEEP_LINK (https://zalo.me/<SĐT> + mẫu tin nhắn soạn sẵn để CSKH dán gửi ngay, 0đ phí ZNS).
 * Có thể nâng cấp sang Zalo OA / ZNS API sau này mà không cần thay đổi DB hay giao diện.
 */
@Service
public class ZaloDispatchService {

    public static final String MODE_DEEP_LINK = "DEEP_LINK";

    public String getMode() {
        return MODE_DEEP_LINK;
    }

    public ZaloDispatchResult prepareReplyAction(
            String rawPhone,
            String customerName,
            String orderCode,
            String replyMessage) {
        String normalized = normalizeVietnamPhone(rawPhone);
        if (normalized.length() < 9) {
            return new ZaloDispatchResult(false, null, null, null, "FAILED");
        }

        String deepLink = "https://zalo.me/" + normalized;
        String safeName = StringUtils.hasText(customerName) ? customerName.trim() : "Quý khách";
        String safeOrder = StringUtils.hasText(orderCode) ? orderCode.trim() : "Ý kiến chung";
        String formattedMessage = """
                Kính gửi Quý khách %s,
                Inverter Like New xin phản hồi về %s:
                %s
                Nếu cần hỗ trợ thêm, Quý khách vui lòng nhắn lại tại đây hoặc trên ứng dụng Inverter Like New. Trân trọng cảm ơn!
                """.formatted(safeName, safeOrder, replyMessage != null ? replyMessage.trim() : "").trim();

        return new ZaloDispatchResult(true, normalized, deepLink, formattedMessage, "OPENED_ZALO");
    }

    public String normalizeVietnamPhone(String raw) {
        if (!StringUtils.hasText(raw)) {
            return "";
        }
        String digits = raw.replaceAll("[^0-9]", "");
        if (digits.startsWith("84") && digits.length() >= 11) {
            return "0" + digits.substring(2);
        }
        return digits;
    }

    public record ZaloDispatchResult(
            boolean available,
            String normalizedPhone,
            String deepLink,
            String formattedMessage,
            String status
    ) {}
}
