package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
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
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.UUID;

@Tag(name = "Customer Support Chat (Admin/CSKH)", description = "Quản trị & chat trực tiếp với khách hàng từ Web Admin / App CSKH")
@RestController
@RequestMapping("/api/v1/customers/support-chats")
@RequiredArgsConstructor
@PreAuthorize("hasAuthority('CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
public class CustomerSupportChatAdminController {

    private final CustomerSupportChatService supportChatService;

    @Operation(summary = "Tổng số tin nhắn hỗ trợ khách hàng chưa đọc của nhân viên/CSKH")
    @GetMapping("/unread-count")
    public ResponseEntity<ApiResponse<CustomerSupportChatService.SupportChatUnreadSummary>> getUnreadCount(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getUnreadSummaryForStaff(userDetails.getUserId())));
    }

    @Operation(summary = "Danh sách các phòng chat hỗ trợ khách hàng")
    @GetMapping
    public ResponseEntity<ApiResponse<List<ConversationResponse>>> listSupportChats(
            @RequestParam(required = false) String keyword,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.listSupportConversationsForStaff(userDetails.getUserId(), keyword)));
    }

    @Operation(summary = "Mở hoặc tạo phòng chat hỗ trợ theo mã hồ sơ khách hàng")
    @PostMapping("/by-customer/{customerId}")
    public ResponseEntity<ApiResponse<ConversationResponse>> openByCustomer(
            @PathVariable UUID customerId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getOrCreateSupportConversationByCustomerId(customerId, userDetails.getUserId())));
    }

    @Operation(summary = "Lấy tin nhắn trong phòng chat hỗ trợ khách hàng")
    @GetMapping("/{conversationId}/messages")
    public ResponseEntity<ApiResponse<Page<MessageResponse>>> getMessages(
            @PathVariable UUID conversationId,
            @PageableDefault(size = 40) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                supportChatService.getMessagesForStaff(conversationId, userDetails.getUserId(), pageable)));
    }

    @Operation(summary = "CSKH gửi tin nhắn vào phòng chat hỗ trợ khách hàng")
    @PostMapping("/{conversationId}/messages")
    public ResponseEntity<ApiResponse<MessageResponse>> sendMessage(
            @PathVariable UUID conversationId,
            @Valid @RequestBody SendMessageRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                supportChatService.sendMessageAsStaff(conversationId, request, userDetails.getUserId())));
    }

    @Operation(summary = "CSKH gửi ảnh/tệp đính kèm vào phòng chat hỗ trợ khách hàng")
    @PostMapping(value = "/{conversationId}/messages/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<MessageResponse>> sendMediaMessage(
            @PathVariable UUID conversationId,
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String content,
            @RequestParam(defaultValue = "IMAGE") String messageType,
            @RequestParam(required = false) UUID parentMessageId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                supportChatService.sendMediaMessageAsStaff(
                        conversationId,
                        file,
                        content,
                        messageType,
                        parentMessageId,
                        userDetails.getUserId())));
    }

    @Operation(summary = "Đánh dấu đã đọc tin nhắn trong phòng chat hỗ trợ khách hàng")
    @PutMapping("/{conversationId}/read")
    public ResponseEntity<ApiResponse<Void>> markAsRead(
            @PathVariable UUID conversationId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        supportChatService.markAsReadAsStaff(conversationId, userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(null, "Đã đánh dấu đã đọc"));
    }
}
