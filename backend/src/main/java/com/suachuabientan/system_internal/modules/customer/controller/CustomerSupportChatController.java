package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.AskSupportFaqRequest;
import com.suachuabientan.system_internal.modules.customer.dto.AskSupportFaqResponse;
import com.suachuabientan.system_internal.modules.customer.service.CustomerSupportChatService;
import com.suachuabientan.system_internal.modules.messaging.dto.request.SendMessageRequest;
import com.suachuabientan.system_internal.modules.messaging.dto.response.ConversationResponse;
import com.suachuabientan.system_internal.modules.messaging.dto.response.MessageResponse;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.UUID;

@Tag(name = "Customer Support Chat", description = "Chat trực tiếp trong ứng dụng giữa khách hàng và đội ngũ kỹ thuật/CSKH")
@RestController
@RequestMapping("/api/v1/customer/support-chat")
@RequiredArgsConstructor
@PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
public class CustomerSupportChatController {
    private final CustomerSupportChatService supportChatService;

    @Operation(summary = "Lấy hoặc khởi tạo cuộc trò chuyện hỗ trợ của khách hàng")
    @GetMapping
    public ResponseEntity<ApiResponse<ConversationResponse>> getOrCreateSupportConversation(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getOrCreateSupportConversation(userDetails.getUserId())));
    }

    @Operation(summary = "Lấy danh sách tin nhắn trong cuộc trò chuyện hỗ trợ của khách hàng")
    @GetMapping("/messages")
    public ResponseEntity<ApiResponse<Page<MessageResponse>>> getMessages(
            @PageableDefault(size = 30) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getMessages(userDetails.getUserId(), pageable)));
    }

    @Operation(summary = "Gửi tin nhắn hỗ trợ từ khách hàng")
    @PostMapping("/messages")
    public ResponseEntity<ApiResponse<MessageResponse>> sendMessage(
            @Valid @RequestBody SendMessageRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                supportChatService.sendMessage(userDetails.getUserId(), request)));
    }

    @Operation(summary = "Gửi ảnh/tệp đính kèm trong cuộc trò chuyện hỗ trợ của khách hàng")
    @PostMapping(value = "/messages/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<MessageResponse>> sendMediaMessage(
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String content,
            @RequestParam(defaultValue = "IMAGE") String messageType,
            @RequestParam(required = false) UUID parentMessageId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                supportChatService.sendMediaMessage(
                        userDetails.getUserId(),
                        file,
                        content,
                        messageType,
                        parentMessageId)));
    }

    @Operation(summary = "Lấy số tin nhắn chưa đọc trong cuộc trò chuyện hỗ trợ (không tự tạo phòng mới)")
    @GetMapping("/unread-count")
    public ResponseEntity<ApiResponse<CustomerSupportChatService.SupportChatUnreadSummary>> getUnreadCount(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getUnreadSummaryForCustomer(userDetails.getUserId())));
    }

    @Operation(summary = "Gửi câu hỏi có sẵn và nhận ngay câu trả lời tự động do quản trị viên cấu hình")
    @PostMapping("/faqs/{faqId}/ask")
    public ResponseEntity<ApiResponse<AskSupportFaqResponse>> askPresetFaq(
            @PathVariable UUID faqId,
            @Valid @RequestBody(required = false) AskSupportFaqRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String orderCode = request != null ? request.getOrderCode() : null;
        return ResponseEntity.status(201).body(ApiResponse.created(
                supportChatService.askPresetFaq(userDetails.getUserId(), faqId, orderCode)));
    }

    @Operation(summary = "Đánh dấu đã đọc tin nhắn trong cuộc trò chuyện hỗ trợ")
    @PutMapping("/read")
    public ResponseEntity<ApiResponse<Void>> markAsRead(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        supportChatService.markAsRead(userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(null, "Đã đánh dấu đã đọc"));
    }
}
