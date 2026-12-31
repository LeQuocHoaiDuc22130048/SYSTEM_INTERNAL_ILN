package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.SupportChatFaqResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpsertSupportChatFaqRequest;
import com.suachuabientan.system_internal.modules.customer.service.SupportChatFaqService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@Tag(name = "Support Chat FAQs", description = "Quản lý bộ câu hỏi thường gặp và câu trả lời có sẵn cho Chat hỗ trợ")
@RestController
@RequiredArgsConstructor
public class SupportChatFaqController {

    private final SupportChatFaqService faqService;

    @Operation(summary = "Lấy danh sách câu hỏi & câu trả lời có sẵn đang kích hoạt (công khai cho App & Web Portal)")
    @GetMapping("/api/v1/portal/support-chat/faqs")
    public ResponseEntity<ApiResponse<List<SupportChatFaqResponse>>> getPublicActiveFaqs() {
        return ResponseEntity.ok(ApiResponse.success(faqService.getActiveFaqs()));
    }

    @Operation(summary = "Lấy toàn bộ danh sách câu hỏi & câu trả lời có sẵn cho trang quản trị")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasAuthority('CUSTOMER_VIEW') or hasRole('SUPER_ADMIN')")
    @GetMapping("/api/v1/customers/support-chats/faqs")
    public ResponseEntity<ApiResponse<List<SupportChatFaqResponse>>> getAllFaqsAdmin() {
        return ResponseEntity.ok(ApiResponse.success(faqService.getAllFaqs()));
    }

    @Operation(summary = "Tạo mới câu hỏi & câu trả lời có sẵn")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    @PostMapping("/api/v1/customers/support-chats/faqs")
    public ResponseEntity<ApiResponse<SupportChatFaqResponse>> createFaq(
            @Valid @RequestBody UpsertSupportChatFaqRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.created(faqService.createFaq(request, userId)));
    }

    @Operation(summary = "Cập nhật câu hỏi & câu trả lời có sẵn")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    @PutMapping("/api/v1/customers/support-chats/faqs/{id}")
    public ResponseEntity<ApiResponse<SupportChatFaqResponse>> updateFaq(
            @PathVariable UUID id,
            @Valid @RequestBody UpsertSupportChatFaqRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(faqService.updateFaq(id, request, userId)));
    }

    @Operation(summary = "Xóa câu hỏi & câu trả lời có sẵn")
    @PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    @DeleteMapping("/api/v1/customers/support-chats/faqs/{id}")
    public ResponseEntity<ApiResponse<Void>> deleteFaq(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        faqService.deleteFaq(id, userId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa câu hỏi thường gặp"));
    }
}
