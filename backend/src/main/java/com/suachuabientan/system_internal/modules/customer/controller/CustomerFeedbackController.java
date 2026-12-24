package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerFeedbackResponse;
import com.suachuabientan.system_internal.modules.customer.dto.FeedbackChannelStatusResponse;
import com.suachuabientan.system_internal.modules.customer.dto.ReplyCustomerFeedbackRequest;
import com.suachuabientan.system_internal.modules.customer.service.CustomerFeedbackService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@Tag(name = "Customer Feedback Management", description = "Quản lý và tiếp nhận phản hồi, đánh giá CSKH của khách hàng")
@RestController
@RequestMapping("/api/v1/customers/feedbacks")
@RequiredArgsConstructor
public class CustomerFeedbackController {

    private final CustomerFeedbackService feedbackService;

    @Operation(summary = "Xem danh sách phản hồi từ khách hàng")
    @GetMapping
    @PreAuthorize("hasAuthority('CUSTOMER_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerFeedbackResponse>>> getAll(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) Boolean isUrgent,
            @RequestParam(required = false) UUID customerId,
            @PageableDefault(size = 50) Pageable pageable) {
        return ResponseEntity.ok(ApiResponse.success(
                feedbackService.getAllFeedbacks(keyword, status, type, isUrgent, customerId, pageable)
        ));
    }

    @Operation(summary = "Kiểm tra trạng thái sẵn sàng các kênh phản hồi (Email SMTP, Zalo, Chat trực tiếp)")
    @GetMapping("/channel-status")
    @PreAuthorize("hasAuthority('CUSTOMER_VIEW') or hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<FeedbackChannelStatusResponse>> getChannelStatus() {
        return ResponseEntity.ok(ApiResponse.success(feedbackService.getChannelStatus()));
    }

    @Operation(summary = "Kỹ sư / CSKH trả lời và cập nhật tiến độ giải quyết (đa kênh Email / Zalo / Chat trực tiếp)")
    @PutMapping("/{id}/reply")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerFeedbackResponse>> replyFeedback(
            @PathVariable UUID id,
            @Valid @RequestBody ReplyCustomerFeedbackRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String defaultReplier = userDetails != null && userDetails.getUsername() != null && !userDetails.getUsername().isBlank()
                ? userDetails.getUsername()
                : "Kỹ sư LikeNew";
        UUID staffUserId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                feedbackService.replyFeedback(id, request, staffUserId, defaultReplier),
                "Đã gửi phản hồi thành công"
        ));
    }

    @Operation(summary = "Gửi lại Email cho một lượt phản hồi trước đó bị lỗi")
    @PostMapping("/{id}/replies/{replyId}/retry-email")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerFeedbackResponse>> retryReplyEmail(
            @PathVariable UUID id,
            @PathVariable UUID replyId,
            @RequestBody(required = false) Map<String, String> body) {
        String overrideEmail = body != null ? body.get("overrideEmail") : null;
        return ResponseEntity.ok(ApiResponse.success(
                feedbackService.retryReplyEmail(id, replyId, overrideEmail),
                "Đã thực hiện gửi lại email phản hồi"
        ));
    }

    @Operation(summary = "Cập nhật trạng thái xử lý phản hồi")
    @PatchMapping("/{id}/status")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerFeedbackResponse>> updateStatus(
            @PathVariable UUID id,
            @RequestBody Map<String, String> body) {
        String status = body.getOrDefault("status", "IN_PROGRESS");
        return ResponseEntity.ok(ApiResponse.success(
                feedbackService.updateStatus(id, status),
                "Cập nhật trạng thái thành công"
        ));
    }
}
