package com.suachuabientan.system_internal.modules.notification.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationItemRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationTemplateRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpsertSystemAnnouncementRequest;
import com.suachuabientan.system_internal.modules.notification.dto.response.AdminNotificationItemResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationTemplateResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.SystemAnnouncementResponse;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.SystemNotificationManagementService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@Tag(name = "System Notification Management", description = "Quản trị & chỉnh sửa thông báo hệ thống, gửi broadcast và mẫu thông báo tự động")
@RestController
@RequestMapping("/api/v1/admin/notifications")
@RequiredArgsConstructor
@PreAuthorize("hasAnyAuthority('NOTIFICATION_MANAGE', 'PERMISSION_VIEW', 'BANNER_MANAGE') or hasRole('SUPER_ADMIN')")
public class SystemNotificationAdminController {

    private final SystemNotificationManagementService managementService;

    @Operation(summary = "Danh sách toàn bộ thông báo đã phát sinh trong hệ thống")
    @GetMapping("/all")
    public ResponseEntity<ApiResponse<Page<AdminNotificationItemResponse>>> listAllNotifications(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) Boolean isRead,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "30") int size) {
        return ResponseEntity.ok(ApiResponse.success(
                managementService.listAllNotifications(keyword, type, isRead, page, size)));
    }

    @Operation(summary = "Chỉnh sửa nội dung một thông báo bất kỳ đã phát sinh trong hệ thống")
    @PutMapping("/items/{id}")
    public ResponseEntity<ApiResponse<AdminNotificationItemResponse>> updateNotificationItem(
            @PathVariable UUID id,
            @Valid @RequestBody UpdateNotificationItemRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                managementService.updateNotificationItem(id, request, actorId),
                "Đã cập nhật nội dung thông báo"));
    }

    @Operation(summary = "Thu hồi / xóa một thông báo bất kỳ trong hệ thống")
    @DeleteMapping("/items/{id}")
    public ResponseEntity<ApiResponse<Void>> deleteNotificationItem(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        managementService.deleteNotificationItem(id, actorId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa thông báo khỏi hệ thống"));
    }

    @Operation(summary = "Danh sách thông báo chung của hệ thống")
    @GetMapping("/announcements")
    public ResponseEntity<ApiResponse<List<SystemAnnouncementResponse>>> listAnnouncements(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String audience,
            @RequestParam(required = false) String status) {
        return ResponseEntity.ok(ApiResponse.success(
                managementService.listAnnouncements(keyword, audience, status)));
    }

    @Operation(summary = "Tạo mới và gửi (hoặc lưu nháp) thông báo hệ thống")
    @PostMapping("/announcements")
    public ResponseEntity<ApiResponse<SystemAnnouncementResponse>> createAnnouncement(
            @Valid @RequestBody UpsertSystemAnnouncementRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        String actorName = resolveActorName(userDetails);
        return ResponseEntity.status(201).body(ApiResponse.created(
                managementService.createAnnouncement(request, actorId, actorName)));
    }

    @Operation(summary = "Chỉnh sửa thông báo hệ thống (tự động đồng bộ nội dung đã gửi tới người nhận)")
    @PutMapping("/announcements/{id}")
    public ResponseEntity<ApiResponse<SystemAnnouncementResponse>> updateAnnouncement(
            @PathVariable UUID id,
            @Valid @RequestBody UpsertSystemAnnouncementRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        String actorName = resolveActorName(userDetails);
        return ResponseEntity.ok(ApiResponse.success(
                managementService.updateAnnouncement(id, request, actorId, actorName),
                "Đã cập nhật thông báo hệ thống"));
    }

    @Operation(summary = "Gửi lại thông báo hệ thống tới đối tượng đã cấu hình")
    @PostMapping("/announcements/{id}/resend")
    public ResponseEntity<ApiResponse<SystemAnnouncementResponse>> resendAnnouncement(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        String actorName = resolveActorName(userDetails);
        return ResponseEntity.ok(ApiResponse.success(
                managementService.resendAnnouncement(id, actorId, actorName),
                "Đã gửi lại thông báo hệ thống"));
    }

    @Operation(summary = "Thu hồi & xóa thông báo hệ thống")
    @DeleteMapping("/announcements/{id}")
    public ResponseEntity<ApiResponse<Void>> deleteAnnouncement(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        managementService.deleteAnnouncement(id, actorId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã thu hồi và xóa thông báo hệ thống"));
    }

    @Operation(summary = "Danh sách mẫu & cấu hình thông báo tự động của hệ thống")
    @GetMapping("/templates")
    public ResponseEntity<ApiResponse<List<NotificationTemplateResponse>>> listTemplates() {
        return ResponseEntity.ok(ApiResponse.success(managementService.listTemplates()));
    }

    @Operation(summary = "Chỉnh sửa mẫu tiêu đề/nội dung và bật/tắt thông báo tự động")
    @PutMapping("/templates/{type}")
    public ResponseEntity<ApiResponse<NotificationTemplateResponse>> updateTemplate(
            @PathVariable NotificationType type,
            @Valid @RequestBody UpdateNotificationTemplateRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                managementService.updateTemplate(type, request, actorId),
                "Đã lưu cấu hình mẫu thông báo"));
    }

    @Operation(summary = "Khôi phục mẫu thông báo về mặc định")
    @PostMapping("/templates/{type}/reset")
    public ResponseEntity<ApiResponse<NotificationTemplateResponse>> resetTemplate(
            @PathVariable NotificationType type,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                managementService.resetTemplate(type, actorId),
                "Đã khôi phục mẫu thông báo mặc định"));
    }

    private String resolveActorName(CustomUserDetails userDetails) {
        if (userDetails == null) return "Quản trị viên";
        if (userDetails.getUsername() != null && !userDetails.getUsername().isBlank()) {
            return userDetails.getUsername();
        }
        return "Quản trị viên";
    }
}
