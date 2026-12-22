package com.suachuabientan.system_internal.modules.mediacleanup.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupJob;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupLog;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupScheduleConfig;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupTriggerType;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaCleanupJobRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaCleanupLogRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaBackfillService;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaCleanupEngineService;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaCleanupRecoveryService;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaCleanupScheduleService;
import com.suachuabientan.system_internal.modules.mediacleanup.service.WarrantyOrderCleanupService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin/media-cleanup")
@RequiredArgsConstructor
@Tag(name = "Admin Media Cleanup Engine", description = "Giám sát, cấu hình lịch hẹn, dọn media đơn hết hạn bảo hành, xóa chọn lọc và Audit Log")
@PreAuthorize("hasAuthority('MEDIA_CLEANUP_MANAGE') or hasRole('SUPER_ADMIN')")
public class MediaCleanupAdminController {

    private final MediaCleanupEngineService cleanupEngineService;
    private final MediaCleanupRecoveryService recoveryService;
    private final MediaCleanupScheduleService scheduleService;
    private final MediaCleanupJobRepository jobRepository;
    private final MediaCleanupLogRepository logRepository;
    private final MediaAssetRepository mediaAssetRepository;
    private final MediaBackfillService mediaBackfillService;
    private final WarrantyOrderCleanupService warrantyOrderCleanupService;

    // ── Request DTOs ─────────────────────────────────────────

    public record OrderDeleteRequest(
            List<UUID> orderIds,
            Boolean allowNonExpired,
            String reason
    ) {}

    public record OrderScheduleRequest(
            List<UUID> orderIds,
            Instant scheduledDeleteAt
    ) {}

    public record OrderExemptRequest(
            List<UUID> orderIds,
            boolean exempt
    ) {}

    public record AssetDeleteRequest(
            List<UUID> mediaIds,
            Boolean forceReleaseReferences
    ) {}

    public record AssetScheduleRequest(
            List<UUID> mediaIds,
            Instant scheduledDeleteAt,
            Boolean releaseReferences
    ) {}

    public record AssetExemptRequest(
            List<UUID> mediaIds,
            boolean exempt
    ) {}

    // ── Thống kê & Cấu hình lịch ─────────────────────────────

    @Operation(summary = "Xem thống kê tổng quan Media Cleanup Engine")
    @GetMapping("/stats")
    public ResponseEntity<ApiResponse<MediaCleanupEngineService.CleanupDashboardStats>> getStats() {
        return ResponseEntity.ok(ApiResponse.success(cleanupEngineService.getDashboardStats()));
    }

    @Operation(summary = "Xem cấu hình lịch hẹn chạy Media Cleanup")
    @GetMapping("/schedule")
    public ResponseEntity<ApiResponse<MediaCleanupScheduleConfig>> getScheduleConfig() {
        return ResponseEntity.ok(ApiResponse.success(scheduleService.getConfig()));
    }

    @Operation(summary = "Cập nhật cấu hình lịch hẹn / mốc thời gian chạy Media Cleanup")
    @PutMapping("/schedule")
    public ResponseEntity<ApiResponse<MediaCleanupScheduleConfig>> updateScheduleConfig(
            @RequestBody MediaCleanupScheduleService.UpdateScheduleRequest request,
            Authentication authentication
    ) {
        String actor = authentication != null ? authentication.getName() : "ADMIN";
        MediaCleanupScheduleConfig saved = scheduleService.updateConfig(request, actor);
        return ResponseEntity.ok(ApiResponse.success(saved, "Đã lưu cấu hình lịch hẹn Media Cleanup"));
    }

    // ── Đồng bộ Media cũ (Legacy Backfill) ───────────────────

    @Operation(summary = "Đồng bộ media cũ từ MinIO và bảng repair_images vào media_assets (không xóa dữ liệu)")
    @PostMapping("/sync-legacy")
    public ResponseEntity<ApiResponse<MediaBackfillService.BackfillSummary>> syncLegacyMedia() {
        MediaBackfillService.BackfillSummary summary = mediaBackfillService.syncLegacyMedia();
        return ResponseEntity.ok(ApiResponse.success(summary, "Đã đồng bộ dữ liệu media cũ thành công"));
    }

    // ── Đơn hàng hết hạn bảo hành (Chọn & Xóa / Hẹn lịch) ────

    @Operation(summary = "Danh sách đơn hàng đã bàn giao / hết hạn bảo hành / đã hủy có dữ liệu media")
    @GetMapping("/expired-warranty-orders")
    public ResponseEntity<ApiResponse<WarrantyOrderCleanupService.ExpiredWarrantyOrderPage>> getExpiredWarrantyOrders(
            @RequestParam(defaultValue = "EXPIRED") String filterType,
            @RequestParam(required = false) String search,
            @RequestParam(defaultValue = "true") boolean onlyWithMedia,
            @RequestParam(defaultValue = "warrantyEndDate") String sortBy,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size
    ) {
        WarrantyOrderCleanupService.ExpiredWarrantyOrderPage result =
                warrantyOrderCleanupService.searchOrders(filterType, search, onlyWithMedia, sortBy, page, size);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    @Operation(summary = "Xóa ngay media trên MinIO của các đơn hàng được chọn (giữ nguyên dữ liệu đơn hàng)")
    @PostMapping("/expired-warranty-orders/delete-now")
    public ResponseEntity<ApiResponse<WarrantyOrderCleanupService.OrderCleanupExecutionResult>> deleteSelectedOrdersMedia(
            @RequestBody OrderDeleteRequest request,
            Authentication authentication
    ) {
        String actor = authentication != null ? authentication.getName() : "ADMIN";
        WarrantyOrderCleanupService.OrderCleanupExecutionResult result =
                warrantyOrderCleanupService.deleteMediaForSelectedOrders(
                        request.orderIds(),
                        Boolean.TRUE.equals(request.allowNonExpired()),
                        actor,
                        request.reason()
                );
        return ResponseEntity.ok(ApiResponse.success(result, "Đã thực thi xóa media cho các đơn hàng được chọn"));
    }

    @Operation(summary = "Đặt hoặc hủy lịch xóa media cho các đơn hàng được chọn")
    @PostMapping("/expired-warranty-orders/schedule")
    public ResponseEntity<ApiResponse<Map<String, Object>>> scheduleSelectedOrders(
            @RequestBody OrderScheduleRequest request,
            Authentication authentication
    ) {
        String actor = authentication != null ? authentication.getName() : "ADMIN";
        int updated = warrantyOrderCleanupService.scheduleOrdersForDeletion(
                request.orderIds(),
                request.scheduledDeleteAt(),
                actor
        );
        String msg = request.scheduledDeleteAt() != null
                ? "Đã đặt lịch xóa media cho " + updated + " đơn hàng"
                : "Đã hủy lịch xóa media cho " + updated + " đơn hàng";
        return ResponseEntity.ok(ApiResponse.success(
                Map.of("updatedCount", updated, "scheduledDeleteAt",
                        request.scheduledDeleteAt() != null ? request.scheduledDeleteAt().toString() : ""),
                msg
        ));
    }

    @Operation(summary = "Ghim miễn xóa hoặc bỏ ghim cho các đơn hàng được chọn")
    @PostMapping("/expired-warranty-orders/exempt")
    public ResponseEntity<ApiResponse<Map<String, Object>>> exemptSelectedOrders(
            @RequestBody OrderExemptRequest request
    ) {
        int updated = warrantyOrderCleanupService.setOrdersExempt(request.orderIds(), request.exempt());
        String msg = request.exempt()
                ? "Đã ghim miễn xóa cho " + updated + " đơn hàng"
                : "Đã bỏ ghim miễn xóa cho " + updated + " đơn hàng";
        return ResponseEntity.ok(ApiResponse.success(Map.of("updatedCount", updated, "exempt", request.exempt()), msg));
    }

    // ── Lịch sử Job & Audit Logs ─────────────────────────────

    @Operation(summary = "Danh sách lịch sử các phiên chạy Cleanup Job")
    @GetMapping("/jobs")
    public ResponseEntity<ApiResponse<Page<MediaCleanupJob>>> getJobs(
            @PageableDefault(size = 20) Pageable pageable
    ) {
        return ResponseEntity.ok(ApiResponse.success(jobRepository.findAllByOrderByStartedAtDesc(pageable)));
    }

    @Operation(summary = "Xem nhật ký Audit Log chi tiết của một phiên chạy Cleanup Job")
    @GetMapping("/jobs/{jobId}/logs")
    public ResponseEntity<ApiResponse<Page<MediaCleanupLog>>> getJobLogs(
            @PathVariable UUID jobId,
            @PageableDefault(size = 50) Pageable pageable
    ) {
        return ResponseEntity.ok(ApiResponse.success(logRepository.findByJobIdOrderByCreatedAtDesc(jobId, pageable)));
    }

    // ── Media Assets (Lọc nâng cao, Chọn & Xóa / Hẹn lịch) ───

    @Operation(summary = "Danh sách các bản ghi Media theo trạng thái & bộ lọc nâng cao")
    @GetMapping("/assets")
    public ResponseEntity<ApiResponse<Page<MediaAsset>>> getAssetsByStatus(
            @RequestParam(required = false) MediaAssetStatus status,
            @RequestParam(required = false) String bucketName,
            @RequestParam(required = false) String moduleSource,
            @RequestParam(defaultValue = "false") boolean exemptOnly,
            @RequestParam(defaultValue = "false") boolean scheduledOnly,
            @RequestParam(required = false) Long minSizeBytes,
            @RequestParam(required = false) String search,
            @RequestParam(defaultValue = "updatedAt") String sortBy,
            @PageableDefault(size = 20) Pageable pageable
    ) {
        boolean hasAdvancedFilter = StringUtils.hasText(bucketName)
                || StringUtils.hasText(moduleSource)
                || exemptOnly
                || scheduledOnly
                || minSizeBytes != null
                || StringUtils.hasText(search)
                || !"updatedAt".equals(sortBy)
                || status == null;

        if (!hasAdvancedFilter) {
            return ResponseEntity.ok(ApiResponse.success(
                    mediaAssetRepository.findByStatusOrderByUpdatedAtDesc(status, pageable)));
        }

        Page<MediaAsset> page = mediaAssetRepository.searchAssets(
                status != null ? status.name() : null,
                StringUtils.hasText(bucketName) ? bucketName.trim() : null,
                StringUtils.hasText(moduleSource) ? moduleSource.trim() : null,
                exemptOnly,
                scheduledOnly,
                minSizeBytes,
                StringUtils.hasText(search) ? search.trim() : null,
                sortBy,
                pageable
        );
        return ResponseEntity.ok(ApiResponse.success(page));
    }

    @Operation(summary = "Xóa ngay các bản ghi MediaAsset được chọn")
    @PostMapping("/assets/delete-now")
    public ResponseEntity<ApiResponse<MediaCleanupEngineService.AssetSelectionDeleteResult>> deleteSelectedAssets(
            @RequestBody AssetDeleteRequest request,
            Authentication authentication
    ) {
        String actor = authentication != null ? authentication.getName() : "ADMIN";
        MediaCleanupEngineService.AssetSelectionDeleteResult result =
                cleanupEngineService.deleteSelectedAssetsNow(
                        request.mediaIds(),
                        Boolean.TRUE.equals(request.forceReleaseReferences()),
                        actor
                );
        return ResponseEntity.ok(ApiResponse.success(result, "Đã thực thi xóa cho các tệp media được chọn"));
    }

    @Operation(summary = "Đặt hoặc hủy lịch xóa cho các bản ghi MediaAsset được chọn")
    @PostMapping("/assets/schedule-delete")
    public ResponseEntity<ApiResponse<Map<String, Object>>> scheduleSelectedAssets(
            @RequestBody AssetScheduleRequest request,
            Authentication authentication
    ) {
        String actor = authentication != null ? authentication.getName() : "ADMIN";
        int updated = cleanupEngineService.scheduleSelectedAssets(
                request.mediaIds(),
                request.scheduledDeleteAt(),
                request.releaseReferences() == null || Boolean.TRUE.equals(request.releaseReferences()),
                actor
        );
        String msg = request.scheduledDeleteAt() != null
                ? "Đã hẹn lịch xóa cho " + updated + " tệp media"
                : "Đã hủy lịch xóa cho " + updated + " tệp media";
        return ResponseEntity.ok(ApiResponse.success(
                Map.of("updatedCount", updated, "scheduledDeleteAt",
                        request.scheduledDeleteAt() != null ? request.scheduledDeleteAt().toString() : ""),
                msg
        ));
    }

    @Operation(summary = "Ghim miễn xóa hoặc bỏ ghim cho các bản ghi MediaAsset được chọn")
    @PostMapping("/assets/exempt")
    public ResponseEntity<ApiResponse<Map<String, Object>>> exemptSelectedAssets(
            @RequestBody AssetExemptRequest request
    ) {
        int updated = cleanupEngineService.setAssetsExempt(request.mediaIds(), request.exempt());
        String msg = request.exempt()
                ? "Đã ghim miễn xóa cho " + updated + " tệp media"
                : "Đã bỏ ghim miễn xóa cho " + updated + " tệp media";
        return ResponseEntity.ok(ApiResponse.success(Map.of("updatedCount", updated, "exempt", request.exempt()), msg));
    }

    // ── Điều khiển Engine thủ công & Phục hồi ────────────────

    @Operation(summary = "Kích hoạt chạy Media Cleanup thủ công ngay lập tức")
    @PostMapping("/trigger")
    public ResponseEntity<ApiResponse<MediaCleanupJob>> triggerManualCleanup() {
        MediaCleanupJob job = cleanupEngineService.executeCleanupJob(CleanupTriggerType.MANUAL_ADMIN);
        return ResponseEntity.ok(ApiResponse.success(job, "Đã thực thi phiên dọn dẹp Media thành công"));
    }

    @Operation(summary = "Chạy phục hồi các Job/Media bị kẹt (Stuck Recovery)")
    @PostMapping("/recover")
    public ResponseEntity<ApiResponse<MediaCleanupRecoveryService.RecoverySummary>> recoverStuckJobs() {
        MediaCleanupRecoveryService.RecoverySummary summary = recoveryService.recoverStuckState();
        return ResponseEntity.ok(ApiResponse.success(summary, "Đã hoàn tất kiểm tra và phục hồi trạng thái treo"));
    }

    @Operation(summary = "Đặt lại (Reset) một bản ghi Media lỗi để thử xóa lại ở chu kỳ tiếp theo")
    @PostMapping("/assets/{mediaId}/retry")
    public ResponseEntity<ApiResponse<MediaAsset>> retryMediaAsset(@PathVariable UUID mediaId) {
        MediaAsset updated = cleanupEngineService.resetMediaForImmediateRetry(mediaId);
        return ResponseEntity.ok(ApiResponse.success(updated, "Đã đặt lại trạng thái retry cho bản ghi Media"));
    }
}
