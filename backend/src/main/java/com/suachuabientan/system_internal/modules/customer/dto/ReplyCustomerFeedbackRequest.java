package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

import java.util.List;

@Data
public class ReplyCustomerFeedbackRequest {
    private String status = "IN_PROGRESS"; // IN_PROGRESS, RESOLVED

    @NotBlank(message = "Nội dung phản hồi kỹ thuật không được để trống")
    private String reply;

    private String repliedBy;

    /** Các kênh gửi đi: PORTAL, EMAIL, ZALO, IN_APP_CHAT */
    private List<String> channels;

    /** Email ghi đè nếu khách hàng chưa có sẵn email trong hồ sơ */
    private String overrideEmail;

    /** SĐT ghi đè nếu cần mở Zalo theo số khác */
    private String overridePhone;
}

