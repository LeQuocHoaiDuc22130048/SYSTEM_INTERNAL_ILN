package com.suachuabientan.system_internal.modules.mediacleanup.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.mediacleanup.config.MediaCleanupProperties;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupJob;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaReference;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupJobStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupLogOutcome;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupTriggerType;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaCleanupJobRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaReferenceRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import io.micrometer.core.instrument.MeterRegistry;
import lombok.Builder;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Slf4j
@Service
@RequiredArgsConstructor
public class MediaCleanupEngineService {

    private static final DateTimeFormatter JOB_CODE_FORMAT =
            DateTimeFormatter.ofPattern("yyyyMMdd-HHmmss").withZone(ZoneOffset.UTC);

    private final MediaCleanupProperties properties;
    private final MediaCleanupBatchWorker batchWorker;
    private final MediaCleanupRecoveryService recoveryService;
    private final MediaAssetRepository mediaAssetRepository;
    private final MediaCleanupJobRepository mediaCleanupJobRepository;
    private final NotificationService notificationService;
    private final MeterRegistry meterRegistry;

    @Value("${app.instance-id:default-instance}")
    private String instanceId;

    private WarrantyOrderCleanupService warrantyOrderCleanupService;
    private MediaReferenceRepository mediaReferenceRepository;

    @Autowired(required = false)
    public void setWarrantyOrderCleanupService(WarrantyOrderCleanupService warrantyOrderCleanupService) {
        this.warrantyOrderCleanupService = warrantyOrderCleanupService;
    }

    @Autowired(required = false)
    public void setMediaReferenceRepository(MediaReferenceRepository mediaReferenceRepository) {
        this.mediaReferenceRepository = mediaReferenceRepository;
    }

    @Getter
    @Builder
    public static class CleanupDashboardStats {
        private final boolean engineEnabled;
        private final String cronExpression;
        private final int batchSize;
        private final long activeMediaCount;
        private final long eligibleExpiredCandidates;
        private final long cleanupInProgressCount;
        private final long softDeletedMediaCount;
        private final long permanentlyFailedMediaCount;
        private final long totalFreedBytes;
        private final long expiredWarrantyOrdersWithMedia;
        private final long reclaimableWarrantyBytes;
    }

    @Getter
    @Builder
    public static class AssetSelectionDeleteResult {
        private final UUID jobId;
        private final String jobCode;
        private final int requestedCount;
        private final int deletedCount;
        private final int failedCount;
        private final int skippedCount;
        private final long freedBytes;
        private final List<String> skippedReasons;
    }

    /**
     * Thực thi chu trình Media Cleanup Engine hoàn chỉnh:
     * 1. Phục hồi các job/bản ghi bị kẹt từ lần chạy trước (nếu có).
     * 2. Khởi tạo bản ghi MediaCleanupJob.
     * 3. Lặp theo từng batch 100 bản ghi (ShedLock + PostgreSQL FOR UPDATE SKIP LOCKED).
     * 4. Xóa S3 trước -> Cập nhật PostgreSQL SOFT_DELETED sau -> Ghi Audit Log & Metrics.
     */
    public MediaCleanupJob executeCleanupJob(CleanupTriggerType triggerType) {
        long startNanos = System.nanoTime();

        // Bước 1: Phục hồi trạng thái bị kẹt trước khi chạy
        recoveryService.recoverStuckState();

        // Bước 1b: Giải phóng reference cho các đơn hàng hết hạn bảo hành / đến lịch xóa riêng
        List<UUID> preparedWarrantyOrderIds = List.of();
        if (warrantyOrderCleanupService != null) {
            try {
                preparedWarrantyOrderIds = warrantyOrderCleanupService.prepareDueWarrantyOrdersForCleanup();
            } catch (Exception ex) {
                log.warn("Không thể chuẩn bị danh sách đơn hết hạn bảo hành trước khi dọn media: {}", ex.getMessage());
            }
        }

        int batchSize = properties.getBatchSize() > 0 ? properties.getBatchSize() : 100;
        int maxBatches = properties.getMaxBatchesPerRun() > 0 ? properties.getMaxBatchesPerRun() : 100;

        String jobCode = "MCJ-" + JOB_CODE_FORMAT.format(Instant.now()) + "-"
                + UUID.randomUUID().toString().substring(0, 6).toUpperCase();

        MediaCleanupJob job = MediaCleanupJob.builder()
                .jobCode(jobCode)
                .triggerType(triggerType)
                .status(CleanupJobStatus.RUNNING)
                .instanceId(instanceId)
                .batchSize(batchSize)
                .startedAt(Instant.now())
                .lastHeartbeatAt(Instant.now())
                .build();
        job = mediaCleanupJobRepository.save(job);

        log.info("Media Cleanup Engine started: jobCode={}, trigger={}, batchSize={}, instance={}",
                jobCode, triggerType, batchSize, instanceId);

        int batchesRun = 0;
        int totalProcessed = 0;
        int deletedCount = 0;
        int failedCount = 0;
        int skippedCount = 0;
        int permanentFailureCount = 0;
        long freedBytes = 0L;

        try {
            while (batchesRun < maxBatches) {
                List<MediaAsset> claimedBatch = batchWorker.claimNextBatch(job.getId(), batchSize);
                if (claimedBatch.isEmpty()) {
                    break;
                }

                batchesRun++;
                for (MediaAsset media : claimedBatch) {
                    MediaCleanupBatchWorker.ItemProcessResult result =
                            batchWorker.processClaimedMedia(job.getId(), media);
                    totalProcessed++;

                    if (result.getOutcome() == CleanupLogOutcome.SUCCESS) {
                        deletedCount++;
                        freedBytes += result.getFreedBytes();
                    } else if (result.getOutcome() == CleanupLogOutcome.SKIPPED) {
                        skippedCount++;
                    } else {
                        failedCount++;
                        if (result.isPermanentlyFailed()) {
                            permanentFailureCount++;
                        }
                    }
                }

                // Cập nhật Heartbeat và tiến độ sau mỗi batch 100 records
                job.setTotalBatches(batchesRun);
                job.setTotalProcessed(totalProcessed);
                job.setDeletedCount(deletedCount);
                job.setFailedCount(failedCount);
                job.setSkippedCount(skippedCount);
                job.setFreedBytes(freedBytes);
                job.setLastHeartbeatAt(Instant.now());
                job = mediaCleanupJobRepository.save(job);
            }

            job.setFinishedAt(Instant.now());
            job.setLastHeartbeatAt(Instant.now());
            if (failedCount == 0) {
                job.setStatus(CleanupJobStatus.COMPLETED);
            } else if (deletedCount > 0 || skippedCount > 0) {
                job.setStatus(CleanupJobStatus.PARTIAL_FAILURE);
                job.setErrorSummary("Hoàn tất với " + failedCount + " bản ghi lỗi (sẽ tự động retry theo Exponential Backoff).");
            } else {
                job.setStatus(CleanupJobStatus.FAILED);
                job.setErrorSummary("Tất cả " + failedCount + " bản ghi trong phiên đều gặp lỗi khi xóa S3.");
            }
            job = mediaCleanupJobRepository.save(job);

            if (warrantyOrderCleanupService != null && !preparedWarrantyOrderIds.isEmpty()) {
                try {
                    warrantyOrderCleanupService.markOrdersCleanedIfNoActiveMediaRemains(preparedWarrantyOrderIds);
                } catch (Exception ex) {
                    log.warn("Không thể cập nhật media_cleaned_at cho đơn hàng sau cleanup: {}", ex.getMessage());
                }
            }

            recordMetrics(deletedCount, failedCount, skippedCount, freedBytes, System.nanoTime() - startNanos);
            if (permanentFailureCount > 0) {
                notifyAdminsOnPermanentFailure(jobCode, permanentFailureCount);
            }

            log.info("Media Cleanup Engine finished: jobCode={}, status={}, batches={}, deleted={}, failed={}, skipped={}, freedBytes={}",
                    jobCode, job.getStatus(), batchesRun, deletedCount, failedCount, skippedCount, freedBytes);
            return job;

        } catch (Exception ex) {
            log.error("Media Cleanup Engine encountered unexpected fatal error in job {}: {}", jobCode, ex.getMessage(), ex);
            job.setStatus(CleanupJobStatus.FAILED);
            job.setFinishedAt(Instant.now());
            job.setLastHeartbeatAt(Instant.now());
            job.setErrorSummary("Lỗi hệ thống: " + ex.getMessage());
            return mediaCleanupJobRepository.save(job);
        }
    }

    /**
     * Cho phép Admin đặt lại (reset) một bản ghi FAILED_PERMANENT hoặc ACTIVE đang chờ backoff để thử lại ngay.
     */
    @Transactional
    public MediaAsset resetMediaForImmediateRetry(UUID mediaId) {
        MediaAsset asset = mediaAssetRepository.findById(mediaId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bản ghi Media: " + mediaId));
        if (asset.getStatus() == MediaAssetStatus.SOFT_DELETED) {
            return asset;
        }
        asset.setStatus(MediaAssetStatus.ACTIVE);
        asset.setRetryCount(0);
        asset.setNextRetryAt(Instant.now());
        asset.setClaimedByJobId(null);
        asset.setClaimedAt(null);
        if (asset.getExpiresAt() == null || asset.getExpiresAt().isAfter(Instant.now())) {
            asset.setExpiresAt(Instant.now());
        }
        return mediaAssetRepository.save(asset);
    }

    /**
     * Xóa ngay các bản ghi MediaAsset được Admin tích chọn.
     */
    public AssetSelectionDeleteResult deleteSelectedAssetsNow(
            List<UUID> mediaIds,
            boolean forceReleaseReferences,
            String actor
    ) {
        if (mediaIds == null || mediaIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một tệp media để xóa.");
        }
        List<MediaAsset> assets = mediaAssetRepository.findAllById(mediaIds);
        if (assets.isEmpty()) {
            throw new BusinessException("Không tìm thấy tệp media hợp lệ.");
        }

        List<String> skippedReasons = new ArrayList<>();
        List<MediaAsset> claimedAssets = new ArrayList<>();

        String jobCode = "MCJ-SEL-" + JOB_CODE_FORMAT.format(Instant.now()) + "-"
                + UUID.randomUUID().toString().substring(0, 6).toUpperCase(Locale.ROOT);
        MediaCleanupJob job = mediaCleanupJobRepository.save(MediaCleanupJob.builder()
                .jobCode(jobCode)
                .triggerType(CleanupTriggerType.MANUAL_ADMIN_SELECTION)
                .status(CleanupJobStatus.RUNNING)
                .instanceId(instanceId)
                .batchSize(assets.size())
                .startedAt(Instant.now())
                .lastHeartbeatAt(Instant.now())
                .errorSummary("Xóa chọn lọc bởi " + actor)
                .build());

        Instant now = Instant.now();
        for (MediaAsset asset : assets) {
            String label = asset.getOriginalFilename() != null ? asset.getOriginalFilename() : asset.getObjectKey();
            if (asset.getStatus() == MediaAssetStatus.SOFT_DELETED) {
                skippedReasons.add(label + ": Tệp đã được xóa trước đó.");
                continue;
            }
            if (asset.isCleanupExempt()) {
                skippedReasons.add(label + ": Tệp đang được ghim miễn xóa.");
                continue;
            }
            if (mediaReferenceRepository != null) {
                List<MediaReference> activeRefs = mediaReferenceRepository.findByMediaIdAndActiveTrue(asset.getId());
                if (!activeRefs.isEmpty()) {
                    if (!forceReleaseReferences) {
                        skippedReasons.add(label + ": Đang có " + activeRefs.size() + " tham chiếu hoạt động (bật xác nhận giải phóng tham chiếu để xóa).");
                        continue;
                    }
                    for (MediaReference ref : activeRefs) {
                        ref.setActive(false);
                        ref.setReleasedAt(now);
                        mediaReferenceRepository.save(ref);
                    }
                }
            }
            asset.setStatus(MediaAssetStatus.CLEANUP_IN_PROGRESS);
            asset.setClaimedByJobId(job.getId());
            asset.setClaimedAt(now);
            mediaAssetRepository.save(asset);
            claimedAssets.add(asset);
        }

        int deleted = 0;
        int failed = 0;
        int skipped = skippedReasons.size();
        long freedBytes = 0L;

        for (MediaAsset asset : claimedAssets) {
            MediaCleanupBatchWorker.ItemProcessResult res = batchWorker.processClaimedMedia(job.getId(), asset);
            if (res.getOutcome() == CleanupLogOutcome.SUCCESS) {
                deleted++;
                freedBytes += res.getFreedBytes();
            } else if (res.getOutcome() == CleanupLogOutcome.SKIPPED) {
                skipped++;
            } else {
                failed++;
            }
        }

        job.setTotalBatches(claimedAssets.isEmpty() ? 0 : 1);
        job.setTotalProcessed(deleted + failed + skipped);
        job.setDeletedCount(deleted);
        job.setFailedCount(failed);
        job.setSkippedCount(skipped);
        job.setFreedBytes(freedBytes);
        job.setFinishedAt(Instant.now());
        job.setLastHeartbeatAt(Instant.now());
        job.setStatus(failed == 0
                ? CleanupJobStatus.COMPLETED
                : (deleted > 0 ? CleanupJobStatus.PARTIAL_FAILURE : CleanupJobStatus.FAILED));
        mediaCleanupJobRepository.save(job);

        return AssetSelectionDeleteResult.builder()
                .jobId(job.getId())
                .jobCode(jobCode)
                .requestedCount(mediaIds.size())
                .deletedCount(deleted)
                .failedCount(failed)
                .skippedCount(skipped)
                .freedBytes(freedBytes)
                .skippedReasons(skippedReasons)
                .build();
    }

    /**
     * Đặt hoặc hủy mốc thời gian xóa theo lịch cho các MediaAsset được Admin chọn.
     */
    @Transactional
    public int scheduleSelectedAssets(
            List<UUID> mediaIds,
            Instant scheduledDeleteAt,
            boolean releaseReferences,
            String actor
    ) {
        if (mediaIds == null || mediaIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một tệp media.");
        }
        List<MediaAsset> assets = mediaAssetRepository.findAllById(mediaIds);
        Instant now = Instant.now();
        int updated = 0;
        for (MediaAsset asset : assets) {
            if (asset.getStatus() == MediaAssetStatus.SOFT_DELETED) {
                continue;
            }
            if (scheduledDeleteAt != null && asset.isCleanupExempt()) {
                continue;
            }
            asset.setExpiresAt(scheduledDeleteAt);
            asset.setScheduledDeleteBy(scheduledDeleteAt != null ? actor : null);
            if (scheduledDeleteAt != null && releaseReferences && mediaReferenceRepository != null) {
                List<MediaReference> activeRefs = mediaReferenceRepository.findByMediaIdAndActiveTrue(asset.getId());
                for (MediaReference ref : activeRefs) {
                    ref.setActive(false);
                    ref.setReleasedAt(now);
                    mediaReferenceRepository.save(ref);
                }
            }
            mediaAssetRepository.save(asset);
            updated++;
        }
        return updated;
    }

    /**
     * Bật / tắt cờ miễn xóa (ghim giữ lại) cho các MediaAsset được chọn.
     */
    @Transactional
    public int setAssetsExempt(List<UUID> mediaIds, boolean exempt) {
        if (mediaIds == null || mediaIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một tệp media.");
        }
        List<MediaAsset> assets = mediaAssetRepository.findAllById(mediaIds);
        int updated = 0;
        for (MediaAsset asset : assets) {
            if (asset.getStatus() == MediaAssetStatus.SOFT_DELETED) {
                continue;
            }
            asset.setCleanupExempt(exempt);
            if (exempt) {
                asset.setExpiresAt(null);
                asset.setScheduledDeleteBy(null);
            }
            mediaAssetRepository.save(asset);
            updated++;
        }
        return updated;
    }

    @Transactional(readOnly = true)
    public CleanupDashboardStats getDashboardStats() {
        Instant now = Instant.now();
        long expiredOrdersCount = 0L;
        long reclaimableWarrantyBytes = 0L;
        if (warrantyOrderCleanupService != null) {
            try {
                long[] summary = warrantyOrderCleanupService.computeExpiredWarrantySummary();
                expiredOrdersCount = summary[0];
                reclaimableWarrantyBytes = summary[1];
            } catch (Exception ex) {
                log.warn("Không thể tính thống kê đơn hết hạn bảo hành: {}", ex.getMessage());
            }
        }
        return CleanupDashboardStats.builder()
                .engineEnabled(properties.isEnabled())
                .cronExpression(properties.getCron())
                .batchSize(properties.getBatchSize())
                .activeMediaCount(mediaAssetRepository.countByStatus(MediaAssetStatus.ACTIVE))
                .eligibleExpiredCandidates(mediaAssetRepository.countEligibleCleanupCandidates(now))
                .cleanupInProgressCount(mediaAssetRepository.countByStatus(MediaAssetStatus.CLEANUP_IN_PROGRESS))
                .softDeletedMediaCount(mediaAssetRepository.countByStatus(MediaAssetStatus.SOFT_DELETED))
                .permanentlyFailedMediaCount(mediaAssetRepository.countByStatus(MediaAssetStatus.FAILED_PERMANENT))
                .totalFreedBytes(mediaAssetRepository.sumTotalFreedBytes())
                .expiredWarrantyOrdersWithMedia(expiredOrdersCount)
                .reclaimableWarrantyBytes(reclaimableWarrantyBytes)
                .build();
    }

    private void recordMetrics(int deletedCount, int failedCount, int skippedCount, long freedBytes, long durationNanos) {
        try {
            meterRegistry.counter("media.cleanup.deleted.total").increment(deletedCount);
            meterRegistry.counter("media.cleanup.failed.total").increment(failedCount);
            meterRegistry.counter("media.cleanup.skipped.total").increment(skippedCount);
            meterRegistry.counter("media.cleanup.freed.bytes").increment(freedBytes);
            meterRegistry.timer("media.cleanup.job.duration").record(durationNanos, TimeUnit.NANOSECONDS);
        } catch (Exception ignored) {
            // Không làm gián đoạn luồng chính nếu registry chưa sẵn sàng trong test
        }
    }

    private void notifyAdminsOnPermanentFailure(String jobCode, int permanentFailureCount) {
        try {
            notificationService.sendToRoles(
                    List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN),
                    NotificationType.MEDIA_CLEANUP_ALERT,
                    "Cảnh báo dọn dẹp Media S3",
                    "Phiên dọn dẹp " + jobCode + " có " + permanentFailureCount
                            + " tệp vượt quá số lần retry tối đa. Vui lòng kiểm tra nhật ký Media Cleanup.",
                    "MEDIA_CLEANUP",
                    jobCode,
                    true
            );
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo cảnh báo Media Cleanup: {}", ex.getMessage());
        }
    }
}

