package com.suachuabientan.system_internal.modules.mediacleanup.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.customer.entity.RepairOrderConfirmation;
import com.suachuabientan.system_internal.modules.customer.repository.RepairOrderConfirmationRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupJob;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupScheduleConfig;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaReference;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupJobStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupLogOutcome;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupTriggerType;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaModuleSource;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaCleanupJobRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaReferenceRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import lombok.Builder;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class WarrantyOrderCleanupService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final List<RepairStatus> CLOSED_STATUSES = List.of(
            RepairStatus.DELIVERED,
            RepairStatus.CANCELLED,
            RepairStatus.RETURNED
    );
    private static final DateTimeFormatter JOB_CODE_FORMAT =
            DateTimeFormatter.ofPattern("yyyyMMdd-HHmmss").withZone(ZoneOffset.UTC);

    private final RepairOrderRepository repairOrderRepository;
    private final RepairDeviceRepository repairDeviceRepository;
    private final RepairImageRepository repairImageRepository;
    private final RepairOrderConfirmationRepository confirmationRepository;
    private final MediaAssetRepository mediaAssetRepository;
    private final MediaReferenceRepository mediaReferenceRepository;
    private final MediaCleanupJobRepository mediaCleanupJobRepository;
    private final MediaCleanupScheduleService scheduleService;
    private final MediaCleanupBatchWorker batchWorker;

    @Value("${app.instance-id:default-instance}")
    private String instanceId;

    @Value("${app.repair.minio.bucket:repair-media}")
    private String repairBucket = "repair-media";

    private ObjectStorageCleanupClient objectStorageCleanupClient;

    @Autowired(required = false)
    public void setObjectStorageCleanupClient(ObjectStorageCleanupClient objectStorageCleanupClient) {
        this.objectStorageCleanupClient = objectStorageCleanupClient;
    }

    @Getter
    @Builder
    public static class WarrantyEvaluation {
        private final LocalDate warrantyEndDate;
        private final String warrantySource;
        private final boolean warrantyExpired;
        private final boolean eligibleForAutoCleanup;
        private final long daysPastExpiry;
        private final LocalDate eligibleAfterDate;
    }

    @Getter
    @Builder
    public static class OrderMediaPreview {
        private final UUID repairImageId;
        private final UUID mediaAssetId;
        private final String imageUrl;
        private final String mediaType;
        private final String caption;
        private final long fileSize;
        private final String status;
        private final boolean cleanupExempt;
        private final Instant uploadedAt;
    }

    @Getter
    @Builder
    public static class ExpiredWarrantyOrderItem {
        private final UUID orderId;
        private final String orderCode;
        private final String customerName;
        private final String customerPhone;
        private final String deviceName;
        private final String status;
        private final Instant receivedAt;
        private final Instant completedAt;
        private final Instant deliveredAt;
        private final LocalDate warrantyEndDate;
        private final String warrantySource;
        private final boolean warrantyExpired;
        private final boolean eligibleForAutoCleanup;
        private final long daysPastExpiry;
        private final LocalDate eligibleAfterDate;
        private final int activeMediaCount;
        private final int softDeletedMediaCount;
        private final long totalMediaBytes;
        private final boolean mediaCleanupExempt;
        private final Instant mediaScheduledDeleteAt;
        private final Instant mediaCleanedAt;
        private final List<OrderMediaPreview> mediaItems;
    }

    @Getter
    @Builder
    public static class ExpiredWarrantyOrderPage {
        private final List<ExpiredWarrantyOrderItem> content;
        private final int page;
        private final int size;
        private final long totalElements;
        private final int totalPages;
        private final long totalExpiredOrdersWithMedia;
        private final long totalReclaimableBytes;
        private final long totalReclaimableFiles;
    }

    @Getter
    @Builder
    public static class OrderCleanupExecutionResult {
        private final UUID jobId;
        private final String jobCode;
        private final int requestedOrders;
        private final int processedOrders;
        private final int deletedFiles;
        private final int failedFiles;
        private final int skippedFiles;
        private final long freedBytes;
        private final List<String> skippedOrderReasons;
    }

    /**
     * Tính ngày hết hạn bảo hành hiệu lực của đơn hàng theo thứ tự ưu tiên:
     * 1. Ngày hết hạn lớn nhất trên các thiết bị (repair_devices.warranty_expiry)
     * 2. Gói bảo hành đã xác nhận (repair_order_confirmations.warranty_months)
     * 3. Chính sách bảo hành mặc định (defaultWarrantyMonths, mặc định 6 tháng)
     * Đơn CANCELLED/RETURNED không có bảo hành và áp dụng cancelledOrderTtlDays.
     */
    public WarrantyEvaluation evaluateWarranty(
            RepairOrder order,
            List<RepairDevice> devices,
            RepairOrderConfirmation confirmation,
            MediaCleanupScheduleConfig config,
            LocalDate today
    ) {
        if (order.getStatus() == RepairStatus.CANCELLED || order.getStatus() == RepairStatus.RETURNED) {
            Instant refInstant = order.getUpdatedAt() != null ? order.getUpdatedAt() : order.getReceivedAt();
            LocalDate baseDate = toLocalDate(refInstant, today);
            int ttlDays = Math.max(0, config.getCancelledOrderTtlDays());
            LocalDate eligibleAfter = baseDate.plusDays(ttlDays);
            long daysPast = ChronoUnit.DAYS.between(baseDate, today);
            boolean expired = !today.isBefore(eligibleAfter);
            return WarrantyEvaluation.builder()
                    .warrantyEndDate(baseDate)
                    .warrantySource("CANCELLED_RETURNED")
                    .warrantyExpired(expired)
                    .eligibleForAutoCleanup(expired)
                    .daysPastExpiry(daysPast)
                    .eligibleAfterDate(eligibleAfter)
                    .build();
        }

        LocalDate warrantyEndDate = null;
        String source = null;

        // Ưu tiên 1: Lấy ngày hết hạn muộn nhất trong danh sách thiết bị của đơn
        if (devices != null && !devices.isEmpty()) {
            warrantyEndDate = devices.stream()
                    .map(RepairDevice::getWarrantyExpiry)
                    .filter(Objects::nonNull)
                    .max(LocalDate::compareTo)
                    .orElse(null);
            if (warrantyEndDate != null) {
                source = "DEVICE_EXPIRY";
            }
        }

        // Ưu tiên 2: Gói bảo hành từ xác nhận đơn hàng (6 tháng / 12 tháng)
        if (warrantyEndDate == null && confirmation != null
                && confirmation.getWarrantyMonths() != null && confirmation.getWarrantyMonths() > 0) {
            Instant baseInstant = resolveWarrantyStartInstant(order);
            LocalDate startDate = toLocalDate(baseInstant, today);
            warrantyEndDate = startDate.plusMonths(confirmation.getWarrantyMonths());
            source = "CONFIRMATION_PACKAGE_" + confirmation.getWarrantyMonths() + "M";
        }

        // Ưu tiên 3: Thời hạn bảo hành mặc định theo chính sách xưởng
        if (warrantyEndDate == null) {
            int defaultMonths = Math.max(1, config.getDefaultWarrantyMonths());
            Instant baseInstant = resolveWarrantyStartInstant(order);
            LocalDate startDate = toLocalDate(baseInstant, today);
            warrantyEndDate = startDate.plusMonths(defaultMonths);
            source = "DEFAULT_POLICY_" + defaultMonths + "M";
        }

        int graceDays = Math.max(0, config.getWarrantyGraceDays());
        LocalDate eligibleAfter = warrantyEndDate.plusDays(graceDays);
        long daysPast = ChronoUnit.DAYS.between(warrantyEndDate, today);
        boolean expired = today.isAfter(warrantyEndDate);
        boolean eligible = today.isAfter(eligibleAfter);

        return WarrantyEvaluation.builder()
                .warrantyEndDate(warrantyEndDate)
                .warrantySource(source)
                .warrantyExpired(expired)
                .eligibleForAutoCleanup(eligible)
                .daysPastExpiry(daysPast)
                .eligibleAfterDate(eligibleAfter)
                .build();
    }

    @Transactional(readOnly = true)
    public ExpiredWarrantyOrderPage searchOrders(
            String filterType,
            String search,
            boolean onlyWithMedia,
            String sortBy,
            int page,
            int size
    ) {
        MediaCleanupScheduleConfig config = scheduleService.getConfig();
        LocalDate today = LocalDate.now(VN_ZONE);

        List<RepairOrder> closedOrders = repairOrderRepository
                .findByStatusInAndIsDeletedFalseOrderByReceivedAtDesc(CLOSED_STATUSES);

        if (closedOrders.isEmpty()) {
            return ExpiredWarrantyOrderPage.builder()
                    .content(List.of())
                    .page(page)
                    .size(size)
                    .totalElements(0)
                    .totalPages(1)
                    .totalExpiredOrdersWithMedia(0)
                    .totalReclaimableBytes(0)
                    .totalReclaimableFiles(0)
                    .build();
        }

        List<ExpiredWarrantyOrderItem> allItems = buildOrderItems(closedOrders, config, today);

        // Thống kê tổng quan toàn bộ đơn hết hạn bảo hành còn media
        long totalExpiredWithMedia = 0;
        long totalReclaimableBytes = 0;
        long totalReclaimableFiles = 0;
        for (ExpiredWarrantyOrderItem item : allItems) {
            boolean isExpiredOrder = item.isWarrantyExpired() && !item.isMediaCleanupExempt();
            if (isExpiredOrder && item.getActiveMediaCount() > 0) {
                totalExpiredWithMedia++;
                totalReclaimableBytes += item.getTotalMediaBytes();
                totalReclaimableFiles += item.getActiveMediaCount();
            }
        }

        String normalizedFilter = StringUtils.hasText(filterType) ? filterType.trim().toUpperCase(Locale.ROOT) : "EXPIRED";
        String normalizedSearch = StringUtils.hasText(search) ? search.trim().toLowerCase(Locale.ROOT) : null;

        List<ExpiredWarrantyOrderItem> filtered = allItems.stream()
                .filter(item -> !onlyWithMedia || item.getActiveMediaCount() > 0)
                .filter(item -> matchesFilterType(item, normalizedFilter))
                .filter(item -> matchesSearch(item, normalizedSearch))
                .sorted(buildComparator(sortBy))
                .toList();

        int safeSize = Math.max(1, Math.min(100, size));
        int safePage = Math.max(0, page);
        int totalElements = filtered.size();
        int totalPages = Math.max(1, (int) Math.ceil((double) totalElements / safeSize));
        int fromIdx = Math.min(safePage * safeSize, totalElements);
        int toIdx = Math.min(fromIdx + safeSize, totalElements);

        return ExpiredWarrantyOrderPage.builder()
                .content(filtered.subList(fromIdx, toIdx))
                .page(safePage)
                .size(safeSize)
                .totalElements(totalElements)
                .totalPages(totalPages)
                .totalExpiredOrdersWithMedia(totalExpiredWithMedia)
                .totalReclaimableBytes(totalReclaimableBytes)
                .totalReclaimableFiles(totalReclaimableFiles)
                .build();
    }

    /**
     * Xóa ngay toàn bộ media của các đơn hàng được Admin chọn.
     * Chỉ xóa file trên MinIO & cập nhật SOFT_DELETED, giữ nguyên bản ghi đơn hàng.
     */
    public OrderCleanupExecutionResult deleteMediaForSelectedOrders(
            List<UUID> orderIds,
            boolean allowNonExpired,
            String actor,
            String reason
    ) {
        if (orderIds == null || orderIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một đơn hàng để xóa media.");
        }

        MediaCleanupScheduleConfig config = scheduleService.getConfig();
        LocalDate today = LocalDate.now(VN_ZONE);

        List<RepairOrder> orders = repairOrderRepository.findByIdInAndIsDeletedFalse(orderIds);
        if (orders.isEmpty()) {
            throw new BusinessException("Không tìm thấy đơn hàng hợp lệ.");
        }

        List<UUID> foundOrderIds = orders.stream().map(RepairOrder::getId).toList();
        Map<UUID, List<RepairDevice>> devicesByOrder = repairDeviceRepository.findByOrderIdIn(foundOrderIds)
                .stream().collect(Collectors.groupingBy(d -> d.getOrder().getId()));
        Map<UUID, RepairOrderConfirmation> confByOrder = confirmationRepository.findByOrderIdInAndIsDeletedFalse(foundOrderIds)
                .stream().collect(Collectors.toMap(RepairOrderConfirmation::getOrderId, c -> c, (a, b) -> a));
        Map<UUID, List<RepairImage>> imagesByOrder = repairImageRepository.findByOrderIdInAndIsDeletedFalse(foundOrderIds)
                .stream().collect(Collectors.groupingBy(RepairImage::getOrderId));

        List<String> skippedReasons = new ArrayList<>();
        List<RepairOrder> validOrders = new ArrayList<>();

        for (RepairOrder order : orders) {
            if (order.isActive()) {
                skippedReasons.add(order.getOrderCode() + ": Đơn đang xử lý, không được phép xóa media.");
                continue;
            }
            if (Boolean.TRUE.equals(order.getMediaCleanupExempt())) {
                skippedReasons.add(order.getOrderCode() + ": Đơn đang được ghim miễn xóa.");
                continue;
            }
            WarrantyEvaluation eval = evaluateWarranty(
                    order,
                    devicesByOrder.getOrDefault(order.getId(), List.of()),
                    confByOrder.get(order.getId()),
                    config,
                    today
            );
            if (!eval.isWarrantyExpired() && !allowNonExpired) {
                skippedReasons.add(order.getOrderCode() + ": Đơn vẫn còn hạn bảo hành đến " + eval.getWarrantyEndDate() + ".");
                continue;
            }
            validOrders.add(order);
        }

        String jobCode = "MCJ-ORD-" + JOB_CODE_FORMAT.format(Instant.now()) + "-"
                + UUID.randomUUID().toString().substring(0, 6).toUpperCase(Locale.ROOT);

        MediaCleanupJob job = mediaCleanupJobRepository.save(MediaCleanupJob.builder()
                .jobCode(jobCode)
                .triggerType(CleanupTriggerType.MANUAL_ADMIN_SELECTION)
                .status(CleanupJobStatus.RUNNING)
                .instanceId(instanceId)
                .batchSize(Math.max(1, validOrders.size()))
                .startedAt(Instant.now())
                .lastHeartbeatAt(Instant.now())
                .errorSummary(StringUtils.hasText(reason) ? "Lý do (" + actor + "): " + reason.trim() : null)
                .build());

        int processedOrders = 0;
        int deletedFiles = 0;
        int failedFiles = 0;
        int skippedFiles = 0;
        long freedBytes = 0L;

        for (RepairOrder order : validOrders) {
            List<RepairImage> imgs = imagesByOrder.getOrDefault(order.getId(), List.of());
            List<MediaAsset> assetsToDelete = releaseAndClaimOrderAssets(order, imgs, job.getId());
            if (assetsToDelete.isEmpty()) {
                skippedReasons.add(order.getOrderCode() + ": Không có tệp media ACTIVE nào (hãy chạy Đồng bộ media cũ nếu đơn có ảnh cũ).");
                continue;
            }

            processedOrders++;
            int orderFailures = 0;
            for (MediaAsset asset : assetsToDelete) {
                MediaCleanupBatchWorker.ItemProcessResult res = batchWorker.processClaimedMedia(job.getId(), asset);
                if (res.getOutcome() == CleanupLogOutcome.SUCCESS) {
                    deletedFiles++;
                    freedBytes += res.getFreedBytes();
                } else if (res.getOutcome() == CleanupLogOutcome.SKIPPED) {
                    skippedFiles++;
                } else {
                    failedFiles++;
                    orderFailures++;
                }
            }

            if (orderFailures == 0) {
                order.setMediaCleanedAt(Instant.now());
                order.setMediaScheduledDeleteAt(null);
                repairOrderRepository.save(order);
            }
        }

        job.setTotalBatches(processedOrders > 0 ? 1 : 0);
        job.setTotalProcessed(deletedFiles + failedFiles + skippedFiles);
        job.setDeletedCount(deletedFiles);
        job.setFailedCount(failedFiles);
        job.setSkippedCount(skippedFiles);
        job.setFreedBytes(freedBytes);
        job.setFinishedAt(Instant.now());
        job.setLastHeartbeatAt(Instant.now());
        job.setStatus(failedFiles == 0
                ? CleanupJobStatus.COMPLETED
                : (deletedFiles > 0 ? CleanupJobStatus.PARTIAL_FAILURE : CleanupJobStatus.FAILED));
        mediaCleanupJobRepository.save(job);

        log.info("Selective order media cleanup finished: jobCode={}, actor={}, orders={}/{}, deleted={}, failed={}, freedBytes={}",
                jobCode, actor, processedOrders, orderIds.size(), deletedFiles, failedFiles, freedBytes);

        return OrderCleanupExecutionResult.builder()
                .jobId(job.getId())
                .jobCode(jobCode)
                .requestedOrders(orderIds.size())
                .processedOrders(processedOrders)
                .deletedFiles(deletedFiles)
                .failedFiles(failedFiles)
                .skippedFiles(skippedFiles)
                .freedBytes(freedBytes)
                .skippedOrderReasons(skippedReasons)
                .build();
    }

    /**
     * Đặt hoặc hủy lịch xóa media cho các đơn hàng được chọn.
     */
    @Transactional
    public int scheduleOrdersForDeletion(List<UUID> orderIds, Instant scheduledDeleteAt, String actor) {
        if (orderIds == null || orderIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một đơn hàng.");
        }
        List<RepairOrder> orders = repairOrderRepository.findByIdInAndIsDeletedFalse(orderIds);
        int updated = 0;
        for (RepairOrder order : orders) {
            if (scheduledDeleteAt != null) {
                if (order.isActive() || Boolean.TRUE.equals(order.getMediaCleanupExempt())) {
                    continue;
                }
            }
            order.setMediaScheduledDeleteAt(scheduledDeleteAt);
            repairOrderRepository.save(order);
            updated++;
        }
        log.info("Updated scheduled media delete for {} orders by {} -> {}", updated, actor, scheduledDeleteAt);
        return updated;
    }

    /**
     * Bật / tắt cờ miễn xóa (ghim giữ lại vĩnh viễn) cho các đơn hàng được chọn.
     */
    @Transactional
    public int setOrdersExempt(List<UUID> orderIds, boolean exempt) {
        if (orderIds == null || orderIds.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ít nhất một đơn hàng.");
        }
        List<RepairOrder> orders = repairOrderRepository.findByIdInAndIsDeletedFalse(orderIds);
        int updated = 0;
        for (RepairOrder order : orders) {
            order.setMediaCleanupExempt(exempt);
            if (exempt) {
                order.setMediaScheduledDeleteAt(null);
            }
            repairOrderRepository.save(order);
            updated++;
        }
        return updated;
    }

    /**
     * Chuẩn bị media của các đơn hàng đủ điều kiện (hết hạn bảo hành theo cấu hình hoặc đã đến mốc media_scheduled_delete_at)
     * bằng cách giải phóng MediaReference và gán expires_at = now để Cleanup Engine dọn theo batch an toàn.
     */
    @Transactional
    public List<UUID> prepareDueWarrantyOrdersForCleanup() {
        MediaCleanupScheduleConfig config = scheduleService.getConfig();
        Instant now = Instant.now();
        LocalDate today = LocalDate.now(VN_ZONE);

        Set<UUID> targetOrderIds = new LinkedHashSet<>();

        // 1. Các đơn đã được Admin hẹn lịch xóa riêng và đã đến hạn
        List<RepairOrder> manuallyScheduled = repairOrderRepository
                .findByMediaScheduledDeleteAtLessThanEqualAndMediaCleanupExemptFalseAndIsDeletedFalse(now);
        for (RepairOrder o : manuallyScheduled) {
            if (!o.isActive()) {
                targetOrderIds.add(o.getId());
            }
        }

        // 2. Các đơn hết hạn bảo hành (hoặc hủy/trả) theo chính sách tự động
        if (config.isCleanExpiredWarrantyOrders() || config.isCleanCancelledOrders()) {
            List<RepairStatus> statuses = new ArrayList<>();
            if (config.isCleanExpiredWarrantyOrders()) {
                statuses.add(RepairStatus.DELIVERED);
            }
            if (config.isCleanCancelledOrders()) {
                statuses.add(RepairStatus.CANCELLED);
                statuses.add(RepairStatus.RETURNED);
            }
            List<RepairOrder> candidates = repairOrderRepository
                    .findByStatusInAndIsDeletedFalseOrderByReceivedAtDesc(statuses)
                    .stream()
                    .filter(o -> !Boolean.TRUE.equals(o.getMediaCleanupExempt()))
                    .toList();

            if (!candidates.isEmpty()) {
                List<UUID> ids = candidates.stream().map(RepairOrder::getId).toList();
                Map<UUID, List<RepairDevice>> devicesByOrder = repairDeviceRepository.findByOrderIdIn(ids)
                        .stream().collect(Collectors.groupingBy(d -> d.getOrder().getId()));
                Map<UUID, RepairOrderConfirmation> confByOrder = confirmationRepository.findByOrderIdInAndIsDeletedFalse(ids)
                        .stream().collect(Collectors.toMap(RepairOrderConfirmation::getOrderId, c -> c, (a, b) -> a));

                for (RepairOrder order : candidates) {
                    WarrantyEvaluation eval = evaluateWarranty(
                            order,
                            devicesByOrder.getOrDefault(order.getId(), List.of()),
                            confByOrder.get(order.getId()),
                            config,
                            today
                    );
                    if (eval.isEligibleForAutoCleanup()) {
                        targetOrderIds.add(order.getId());
                    }
                }
            }
        }

        if (targetOrderIds.isEmpty()) {
            return List.of();
        }

        List<RepairImage> allImages = repairImageRepository.findByOrderIdInAndIsDeletedFalse(targetOrderIds);
        if (allImages.isEmpty()) {
            return List.of();
        }

        Map<UUID, List<RepairImage>> imgsByOrder = allImages.stream()
                .collect(Collectors.groupingBy(RepairImage::getOrderId));
        Set<String> urls = allImages.stream()
                .map(RepairImage::getImageUrl)
                .filter(StringUtils::hasText)
                .map(String::trim)
                .collect(Collectors.toSet());
        Map<String, MediaAsset> assetsByUrl = mediaAssetRepository.findByStorageUrlIn(urls)
                .stream()
                .filter(a -> a.getStorageUrl() != null)
                .collect(Collectors.toMap(a -> a.getStorageUrl().trim(), a -> a, (a, b) -> a));

        List<UUID> preparedOrders = new ArrayList<>();
        for (UUID orderId : targetOrderIds) {
            List<RepairImage> imgs = imgsByOrder.getOrDefault(orderId, List.of());
            boolean touched = false;
            for (RepairImage img : imgs) {
                if (!StringUtils.hasText(img.getImageUrl())) continue;
                MediaAsset asset = resolveOrMaterializeAsset(img, assetsByUrl);
                if (asset == null || asset.getStatus() != MediaAssetStatus.ACTIVE || asset.isCleanupExempt()) {
                    continue;
                }
                releaseReferenceForRepairImage(asset, img.getId().toString(), now);
                touched = true;
            }
            if (touched) {
                preparedOrders.add(orderId);
            }
        }
        return preparedOrders;
    }

    @Transactional
    public void markOrdersCleanedIfNoActiveMediaRemains(List<UUID> orderIds) {
        if (orderIds == null || orderIds.isEmpty()) {
            return;
        }
        List<RepairOrder> orders = repairOrderRepository.findByIdInAndIsDeletedFalse(orderIds);
        Map<UUID, List<RepairImage>> imgsByOrder = repairImageRepository.findByOrderIdInAndIsDeletedFalse(orderIds)
                .stream().collect(Collectors.groupingBy(RepairImage::getOrderId));
        Set<String> urls = imgsByOrder.values().stream()
                .flatMap(List::stream)
                .map(RepairImage::getImageUrl)
                .filter(StringUtils::hasText)
                .map(String::trim)
                .collect(Collectors.toSet());
        Map<String, MediaAsset> assetsByUrl = mediaAssetRepository.findByStorageUrlIn(urls)
                .stream()
                .filter(a -> a.getStorageUrl() != null)
                .collect(Collectors.toMap(a -> a.getStorageUrl().trim(), a -> a, (a, b) -> a));

        Instant now = Instant.now();
        for (RepairOrder order : orders) {
            List<RepairImage> imgs = imgsByOrder.getOrDefault(order.getId(), List.of());
            boolean hasRemainingActive = imgs.stream()
                    .map(RepairImage::getImageUrl)
                    .filter(StringUtils::hasText)
                    .map(u -> assetsByUrl.get(u.trim()))
                    .filter(Objects::nonNull)
                    .anyMatch(a -> a.getStatus() == MediaAssetStatus.ACTIVE && !a.isCleanupExempt());
            if (!hasRemainingActive) {
                order.setMediaCleanedAt(now);
                order.setMediaScheduledDeleteAt(null);
                repairOrderRepository.save(order);
            }
        }
    }

    /**
     * Đếm nhanh số đơn hết hạn bảo hành còn media & tổng dung lượng có thể giải phóng (dùng cho Dashboard Stats).
     */
    @Transactional(readOnly = true)
    public long[] computeExpiredWarrantySummary() {
        MediaCleanupScheduleConfig config = scheduleService.getConfig();
        LocalDate today = LocalDate.now(VN_ZONE);
        List<RepairOrder> closedOrders = repairOrderRepository
                .findByStatusInAndIsDeletedFalseOrderByReceivedAtDesc(CLOSED_STATUSES);
        if (closedOrders.isEmpty()) {
            return new long[]{0L, 0L};
        }
        List<ExpiredWarrantyOrderItem> items = buildOrderItems(closedOrders, config, today);
        long orderCount = 0L;
        long bytes = 0L;
        for (ExpiredWarrantyOrderItem item : items) {
            if (item.isWarrantyExpired() && !item.isMediaCleanupExempt() && item.getActiveMediaCount() > 0) {
                orderCount++;
                bytes += item.getTotalMediaBytes();
            }
        }
        return new long[]{orderCount, bytes};
    }

    private List<MediaAsset> releaseAndClaimOrderAssets(RepairOrder order, List<RepairImage> imgs, UUID jobId) {
        if (imgs.isEmpty()) {
            return List.of();
        }
        Set<String> urls = imgs.stream()
                .map(RepairImage::getImageUrl)
                .filter(StringUtils::hasText)
                .map(String::trim)
                .collect(Collectors.toSet());
        Map<String, MediaAsset> assetsByUrl = mediaAssetRepository.findByStorageUrlIn(urls)
                .stream()
                .filter(a -> a.getStorageUrl() != null)
                .collect(Collectors.toMap(a -> a.getStorageUrl().trim(), a -> a, (a, b) -> a));

        Instant now = Instant.now();
        Map<UUID, MediaAsset> claimed = new LinkedHashMap<>();
        for (RepairImage img : imgs) {
            if (!StringUtils.hasText(img.getImageUrl())) continue;
            MediaAsset asset = resolveOrMaterializeAsset(img, assetsByUrl);
            if (asset == null || asset.getStatus() != MediaAssetStatus.ACTIVE || asset.isCleanupExempt()) {
                continue;
            }
            releaseReferenceForRepairImage(asset, img.getId().toString(), now);
            asset.setStatus(MediaAssetStatus.CLEANUP_IN_PROGRESS);
            asset.setClaimedByJobId(jobId);
            asset.setClaimedAt(now);
            mediaAssetRepository.save(asset);
            claimed.put(asset.getId(), asset);
        }
        return new ArrayList<>(claimed.values());
    }

    /**
     * Tìm MediaAsset cho RepairImage; nếu là ảnh cũ chưa đồng bộ (UNSYNCED),
     * tự động lập chỉ mục từ MinIO vào media_assets ngay tại chỗ để xóa/hẹn lịch không bị bỏ sót.
     */
    private MediaAsset resolveOrMaterializeAsset(RepairImage img, Map<String, MediaAsset> assetsByUrl) {
        String normalizedUrl = img.getImageUrl().trim();
        MediaAsset existing = assetsByUrl.get(normalizedUrl);
        if (existing != null) {
            return existing;
        }
        String objectKey = MediaBackfillService.extractObjectKey(normalizedUrl, "/api/v1/repair-media/");
        if (!StringUtils.hasText(objectKey)) {
            return null;
        }
        String bucket = StringUtils.hasText(repairBucket) ? repairBucket : "repair-media";
        Optional<MediaAsset> byKey = mediaAssetRepository.findByBucketNameAndObjectKey(bucket, objectKey);
        if (byKey.isPresent()) {
            assetsByUrl.put(normalizedUrl, byKey.get());
            return byKey.get();
        }

        long detectedSize = 0L;
        String contentType = "application/octet-stream";
        if (objectStorageCleanupClient != null) {
            Optional<ObjectStorageCleanupClient.StorageObjectMetadata> metaOpt =
                    objectStorageCleanupClient.statObject(bucket, objectKey);
            if (metaOpt.isPresent()) {
                detectedSize = metaOpt.get().getSize();
                if (StringUtils.hasText(metaOpt.get().getContentType())) {
                    contentType = metaOpt.get().getContentType();
                }
            }
        }

        MediaAsset created = mediaAssetRepository.save(MediaAsset.builder()
                .bucketName(bucket)
                .objectKey(objectKey)
                .storageUrl(normalizedUrl)
                .originalFilename(objectKey)
                .contentType(contentType)
                .fileSize(detectedSize)
                .moduleSource(MediaModuleSource.REPAIR)
                .status(MediaAssetStatus.ACTIVE)
                .createdBy(img.getUploadedBy())
                .createdAt(img.getUploadedAt() != null ? img.getUploadedAt() : Instant.now())
                .build());
        assetsByUrl.put(normalizedUrl, created);
        return created;
    }

    private void releaseReferenceForRepairImage(MediaAsset asset, String repairImageId, Instant expiresAt) {
        mediaReferenceRepository
                .findByMediaIdAndReferenceTypeAndReferenceId(asset.getId(), MediaReferenceType.REPAIR_IMAGE, repairImageId)
                .ifPresent(ref -> {
                    if (ref.isActive()) {
                        ref.setActive(false);
                        ref.setReleasedAt(expiresAt);
                        mediaReferenceRepository.save(ref);
                    }
                });
        if (!mediaReferenceRepository.existsByMediaIdAndActiveTrue(asset.getId())) {
            asset.setExpiresAt(expiresAt);
            mediaAssetRepository.save(asset);
        }
    }

    private List<ExpiredWarrantyOrderItem> buildOrderItems(
            List<RepairOrder> orders,
            MediaCleanupScheduleConfig config,
            LocalDate today
    ) {
        List<UUID> orderIds = orders.stream().map(RepairOrder::getId).toList();
        Map<UUID, List<RepairDevice>> devicesByOrder = repairDeviceRepository.findByOrderIdIn(orderIds)
                .stream().collect(Collectors.groupingBy(d -> d.getOrder().getId()));
        Map<UUID, RepairOrderConfirmation> confByOrder = confirmationRepository.findByOrderIdInAndIsDeletedFalse(orderIds)
                .stream().collect(Collectors.toMap(RepairOrderConfirmation::getOrderId, c -> c, (a, b) -> a));
        Map<UUID, List<RepairImage>> imagesByOrder = repairImageRepository.findByOrderIdInAndIsDeletedFalse(orderIds)
                .stream().collect(Collectors.groupingBy(RepairImage::getOrderId));

        Set<String> allUrls = imagesByOrder.values().stream()
                .flatMap(List::stream)
                .map(RepairImage::getImageUrl)
                .filter(StringUtils::hasText)
                .map(String::trim)
                .collect(Collectors.toSet());

        Map<String, MediaAsset> assetsByUrl = allUrls.isEmpty()
                ? Map.of()
                : mediaAssetRepository.findByStorageUrlIn(allUrls)
                        .stream()
                        .filter(a -> a.getStorageUrl() != null)
                        .collect(Collectors.toMap(a -> a.getStorageUrl().trim(), a -> a, (a, b) -> a));

        List<ExpiredWarrantyOrderItem> items = new ArrayList<>(orders.size());
        for (RepairOrder order : orders) {
            WarrantyEvaluation eval = evaluateWarranty(
                    order,
                    devicesByOrder.getOrDefault(order.getId(), List.of()),
                    confByOrder.get(order.getId()),
                    config,
                    today
            );
            List<RepairImage> imgs = imagesByOrder.getOrDefault(order.getId(), List.of());
            int activeCount = 0;
            int softDeletedCount = 0;
            long totalBytes = 0L;
            List<OrderMediaPreview> previews = new ArrayList<>();

            for (RepairImage img : imgs) {
                MediaAsset asset = StringUtils.hasText(img.getImageUrl())
                        ? assetsByUrl.get(img.getImageUrl().trim())
                        : null;
                String assetStatus = asset != null ? asset.getStatus().name() : "UNSYNCED";
                long fileSize = asset != null ? asset.getFileSize() : 0L;
                boolean assetExempt = asset != null && asset.isCleanupExempt();

                if ("SOFT_DELETED".equals(assetStatus)) {
                    softDeletedCount++;
                } else {
                    activeCount++;
                    totalBytes += fileSize;
                }
                previews.add(OrderMediaPreview.builder()
                        .repairImageId(img.getId())
                        .mediaAssetId(asset != null ? asset.getId() : null)
                        .imageUrl(img.getImageUrl())
                        .mediaType(img.getMediaType() != null ? img.getMediaType().name() : "IMAGE")
                        .caption(img.getCaption())
                        .fileSize(fileSize)
                        .status(assetStatus)
                        .cleanupExempt(assetExempt)
                        .uploadedAt(img.getUploadedAt())
                        .build());
            }

            items.add(ExpiredWarrantyOrderItem.builder()
                    .orderId(order.getId())
                    .orderCode(order.getOrderCode())
                    .customerName(order.getCustomerName())
                    .customerPhone(order.getCustomerPhone())
                    .deviceName(order.getDeviceName())
                    .status(order.getStatus().name())
                    .receivedAt(order.getReceivedAt())
                    .completedAt(order.getCompletedAt())
                    .deliveredAt(order.getDeliveredAt())
                    .warrantyEndDate(eval.getWarrantyEndDate())
                    .warrantySource(eval.getWarrantySource())
                    .warrantyExpired(eval.isWarrantyExpired())
                    .eligibleForAutoCleanup(eval.isEligibleForAutoCleanup())
                    .daysPastExpiry(eval.getDaysPastExpiry())
                    .eligibleAfterDate(eval.getEligibleAfterDate())
                    .activeMediaCount(activeCount)
                    .softDeletedMediaCount(softDeletedCount)
                    .totalMediaBytes(totalBytes)
                    .mediaCleanupExempt(Boolean.TRUE.equals(order.getMediaCleanupExempt()))
                    .mediaScheduledDeleteAt(order.getMediaScheduledDeleteAt())
                    .mediaCleanedAt(order.getMediaCleanedAt())
                    .mediaItems(previews)
                    .build());
        }
        return items;
    }

    private boolean matchesFilterType(ExpiredWarrantyOrderItem item, String filterType) {
        return switch (filterType) {
            case "EXPIRED" -> item.isWarrantyExpired()
                    && "DELIVERED".equals(item.getStatus())
                    && !item.isMediaCleanupExempt();
            case "EXPIRING_SOON" -> "DELIVERED".equals(item.getStatus())
                    && !item.isWarrantyExpired()
                    && item.getDaysPastExpiry() >= -30;
            case "CANCELLED_RETURNED" -> ("CANCELLED".equals(item.getStatus()) || "RETURNED".equals(item.getStatus()))
                    && !item.isMediaCleanupExempt();
            case "SCHEDULED" -> item.getMediaScheduledDeleteAt() != null;
            case "EXEMPT" -> item.isMediaCleanupExempt();
            case "ALL_CLOSED" -> true;
            default -> item.isWarrantyExpired();
        };
    }

    private boolean matchesSearch(ExpiredWarrantyOrderItem item, String search) {
        if (search == null) return true;
        return (item.getOrderCode() != null && item.getOrderCode().toLowerCase(Locale.ROOT).contains(search))
                || (item.getCustomerName() != null && item.getCustomerName().toLowerCase(Locale.ROOT).contains(search))
                || (item.getCustomerPhone() != null && item.getCustomerPhone().toLowerCase(Locale.ROOT).contains(search))
                || (item.getDeviceName() != null && item.getDeviceName().toLowerCase(Locale.ROOT).contains(search));
    }

    private Comparator<ExpiredWarrantyOrderItem> buildComparator(String sortBy) {
        if ("totalMediaBytes".equalsIgnoreCase(sortBy)) {
            return Comparator.comparingLong(ExpiredWarrantyOrderItem::getTotalMediaBytes).reversed()
                    .thenComparing(ExpiredWarrantyOrderItem::getWarrantyEndDate, Comparator.nullsLast(Comparator.naturalOrder()));
        }
        if ("deliveredAt".equalsIgnoreCase(sortBy)) {
            return Comparator.comparing(ExpiredWarrantyOrderItem::getDeliveredAt, Comparator.nullsLast(Comparator.naturalOrder()));
        }
        return Comparator.comparing(ExpiredWarrantyOrderItem::getWarrantyEndDate, Comparator.nullsLast(Comparator.naturalOrder()))
                .thenComparingLong(ExpiredWarrantyOrderItem::getTotalMediaBytes).reversed();
    }

    private Instant resolveWarrantyStartInstant(RepairOrder order) {
        if (order.getDeliveredAt() != null) return order.getDeliveredAt();
        if (order.getCompletedAt() != null) return order.getCompletedAt();
        if (order.getUpdatedAt() != null) return order.getUpdatedAt();
        return order.getReceivedAt();
    }

    private LocalDate toLocalDate(Instant instant, LocalDate fallback) {
        if (instant == null) return fallback;
        return instant.atZone(VN_ZONE).toLocalDate();
    }
}
