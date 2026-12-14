package com.suachuabientan.system_internal.modules.mediacleanup.service;

import com.suachuabientan.system_internal.modules.customer.entity.RepairOrderConfirmation;
import com.suachuabientan.system_internal.modules.customer.repository.RepairOrderConfirmationRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupJob;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaCleanupScheduleConfig;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaReference;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.CleanupLogOutcome;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaCleanupJobRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaReferenceRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class WarrantyOrderCleanupServiceTest {

    private static final ZoneId VN = ZoneId.of("Asia/Ho_Chi_Minh");

    @Mock private RepairOrderRepository repairOrderRepository;
    @Mock private RepairDeviceRepository repairDeviceRepository;
    @Mock private RepairImageRepository repairImageRepository;
    @Mock private RepairOrderConfirmationRepository confirmationRepository;
    @Mock private MediaAssetRepository mediaAssetRepository;
    @Mock private MediaReferenceRepository mediaReferenceRepository;
    @Mock private MediaCleanupJobRepository mediaCleanupJobRepository;
    @Mock private MediaCleanupScheduleService scheduleService;
    @Mock private MediaCleanupBatchWorker batchWorker;

    private WarrantyOrderCleanupService service;

    @BeforeEach
    void setUp() {
        service = new WarrantyOrderCleanupService(
                repairOrderRepository,
                repairDeviceRepository,
                repairImageRepository,
                confirmationRepository,
                mediaAssetRepository,
                mediaReferenceRepository,
                mediaCleanupJobRepository,
                scheduleService,
                batchWorker
        );
    }

    @Test
    @DisplayName("Tính hạn bảo hành theo thứ tự ưu tiên: MAX(device.warrantyExpiry) > confirmation.warrantyMonths > defaultPolicy")
    void evaluateWarrantyShouldFollowPriorityOrderAndGraceDays() {
        MediaCleanupScheduleConfig cfg = MediaCleanupScheduleConfig.builder()
                .defaultWarrantyMonths(6)
                .warrantyGraceDays(30)
                .cancelledOrderTtlDays(15)
                .build();
        LocalDate today = LocalDate.of(2026, 12, 8);

        // Case 1: Có 2 thiết bị, lấy ngày muộn nhất (2026-12-20 -> chưa hết hạn dù thiết bị kia đã hết hạn)
        RepairOrder order1 = RepairOrder.builder()
                .orderCode("RO-1")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.of(2026, 1, 1).atStartOfDay(VN).toInstant())
                .build();
        RepairDevice d1 = RepairDevice.builder().warrantyExpiry(LocalDate.of(2026, 10, 1)).build();
        RepairDevice d2 = RepairDevice.builder().warrantyExpiry(LocalDate.of(2026, 12, 20)).build();

        var eval1 = service.evaluateWarranty(order1, List.of(d1, d2), null, cfg, today);
        assertThat(eval1.getWarrantySource()).isEqualTo("DEVICE_EXPIRY");
        assertThat(eval1.getWarrantyEndDate()).isEqualTo(LocalDate.of(2026, 12, 20));
        assertThat(eval1.isWarrantyExpired()).isFalse();
        assertThat(eval1.isEligibleForAutoCleanup()).isFalse();

        // Case 2: Không có warrantyExpiry trên thiết bị, có gói 12 tháng -> delivered 2025-10-01 + 12M = 2026-10-01 (> 30 ngày ân hạn -> đủ điều kiện auto cleanup)
        RepairOrder order2 = RepairOrder.builder()
                .orderCode("RO-2")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.of(2025, 10, 1).atStartOfDay(VN).toInstant())
                .build();
        RepairOrderConfirmation conf2 = RepairOrderConfirmation.builder().warrantyMonths(12).build();
        var eval2 = service.evaluateWarranty(order2, List.of(), conf2, cfg, today);
        assertThat(eval2.getWarrantySource()).isEqualTo("CONFIRMATION_PACKAGE_12M");
        assertThat(eval2.getWarrantyEndDate()).isEqualTo(LocalDate.of(2026, 10, 1));
        assertThat(eval2.isWarrantyExpired()).isTrue();
        assertThat(eval2.isEligibleForAutoCleanup()).isTrue();

        // Case 3: Mặc định 6 tháng, mới hết hạn 10 ngày (chưa qua 30 ngày ân hạn)
        RepairOrder order3 = RepairOrder.builder()
                .orderCode("RO-3")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.of(2026, 5, 28).atStartOfDay(VN).toInstant())
                .build();
        var eval3 = service.evaluateWarranty(order3, List.of(), null, cfg, today);
        assertThat(eval3.getWarrantySource()).isEqualTo("DEFAULT_POLICY_6M");
        assertThat(eval3.getWarrantyEndDate()).isEqualTo(LocalDate.of(2026, 11, 28));
        assertThat(eval3.isWarrantyExpired()).isTrue();
        assertThat(eval3.isEligibleForAutoCleanup()).isFalse();
    }

    @Test
    @DisplayName("Xóa chọn lọc: chặn đơn đang xử lý / ghim miễn xóa / còn bảo hành; xóa đúng đơn hết hạn và giữ nguyên đơn hàng")
    void deleteMediaForSelectedOrdersShouldRespectGuardrailsAndNeverDeleteRepairOrder() {
        MediaCleanupScheduleConfig cfg = MediaCleanupScheduleConfig.builder()
                .defaultWarrantyMonths(6)
                .warrantyGraceDays(0)
                .build();
        when(scheduleService.getConfig()).thenReturn(cfg);

        UUID expiredOrderId = UUID.randomUUID();
        UUID activeOrderId = UUID.randomUUID();
        UUID exemptOrderId = UUID.randomUUID();

        RepairOrder expiredOrder = RepairOrder.builder()
                .orderCode("RO-EXPIRED")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.now(VN).minusMonths(8).atStartOfDay(VN).toInstant())
                .mediaCleanupExempt(false)
                .build();
        expiredOrder.setId(expiredOrderId);

        RepairOrder activeOrder = RepairOrder.builder()
                .orderCode("RO-ACTIVE")
                .status(RepairStatus.IN_PROGRESS)
                .mediaCleanupExempt(false)
                .build();
        activeOrder.setId(activeOrderId);

        RepairOrder exemptOrder = RepairOrder.builder()
                .orderCode("RO-EXEMPT")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.now(VN).minusMonths(10).atStartOfDay(VN).toInstant())
                .mediaCleanupExempt(true)
                .build();
        exemptOrder.setId(exemptOrderId);

        UUID imgId = UUID.randomUUID();
        RepairImage img = RepairImage.builder()
                .orderId(expiredOrderId)
                .imageUrl("/api/v1/repair-media/test-1.jpg")
                .mediaType(RepairMediaType.IMAGE)
                .build();
        img.setId(imgId);

        UUID assetId = UUID.randomUUID();
        MediaAsset asset = MediaAsset.builder()
                .id(assetId)
                .bucketName("repair-media")
                .objectKey("test-1.jpg")
                .storageUrl("/api/v1/repair-media/test-1.jpg")
                .fileSize(5_000_000L)
                .status(MediaAssetStatus.ACTIVE)
                .cleanupExempt(false)
                .build();

        MediaReference ref = MediaReference.builder()
                .id(UUID.randomUUID())
                .mediaId(assetId)
                .referenceType(MediaReferenceType.REPAIR_IMAGE)
                .referenceId(imgId.toString())
                .active(true)
                .build();

        when(repairOrderRepository.findByIdInAndIsDeletedFalse(any()))
                .thenReturn(List.of(expiredOrder, activeOrder, exemptOrder));
        when(repairDeviceRepository.findByOrderIdIn(any())).thenReturn(List.of());
        when(confirmationRepository.findByOrderIdInAndIsDeletedFalse(any())).thenReturn(List.of());
        when(repairImageRepository.findByOrderIdInAndIsDeletedFalse(any())).thenReturn(List.of(img));
        when(mediaAssetRepository.findByStorageUrlIn(any())).thenReturn(List.of(asset));
        when(mediaReferenceRepository.findByMediaIdAndReferenceTypeAndReferenceId(
                assetId, MediaReferenceType.REPAIR_IMAGE, imgId.toString()))
                .thenReturn(Optional.of(ref));
        when(mediaReferenceRepository.existsByMediaIdAndActiveTrue(assetId)).thenReturn(false);
        when(mediaCleanupJobRepository.save(any(MediaCleanupJob.class))).thenAnswer(inv -> {
            MediaCleanupJob j = inv.getArgument(0);
            if (j.getId() == null) j.setId(UUID.randomUUID());
            return j;
        });
        when(batchWorker.processClaimedMedia(any(), eq(asset))).thenReturn(
                MediaCleanupBatchWorker.ItemProcessResult.builder()
                        .outcome(CleanupLogOutcome.SUCCESS)
                        .freedBytes(5_000_000L)
                        .build()
        );

        var res = service.deleteMediaForSelectedOrders(
                List.of(expiredOrderId, activeOrderId, exemptOrderId),
                false,
                "admin",
                "Dọn đơn hết bảo hành"
        );

        assertThat(res.getProcessedOrders()).isEqualTo(1);
        assertThat(res.getDeletedFiles()).isEqualTo(1);
        assertThat(res.getFreedBytes()).isEqualTo(5_000_000L);
        assertThat(res.getSkippedOrderReasons()).hasSize(2);
        assertThat(expiredOrder.getMediaCleanedAt()).isNotNull();
        assertThat(ref.isActive()).isFalse();

        // Đảm bảo tuyệt đối KHÔNG xóa vật lý đơn hàng
        verify(repairOrderRepository, never()).delete(any());
        verify(repairOrderRepository, never()).deleteById(any());
    }

    @Test
    @DisplayName("Ảnh cũ chưa đồng bộ (UNSYNCED) vẫn tự động được lập chỉ mục và xóa ngay không cần bấm Sync trước")
    void deleteMediaForSelectedOrdersShouldAutoMaterializeUnsyncedLegacyRepairImages() {
        ObjectStorageCleanupClient s3Client = mock(ObjectStorageCleanupClient.class);
        service.setObjectStorageCleanupClient(s3Client);

        MediaCleanupScheduleConfig cfg = MediaCleanupScheduleConfig.builder()
                .defaultWarrantyMonths(6)
                .warrantyGraceDays(0)
                .build();
        when(scheduleService.getConfig()).thenReturn(cfg);

        UUID orderId = UUID.randomUUID();
        RepairOrder legacyOrder = RepairOrder.builder()
                .orderCode("RO-LEGACY-01")
                .status(RepairStatus.DELIVERED)
                .deliveredAt(LocalDate.now(VN).minusMonths(9).atStartOfDay(VN).toInstant())
                .mediaCleanupExempt(false)
                .build();
        legacyOrder.setId(orderId);

        UUID imgId = UUID.randomUUID();
        RepairImage legacyImg = RepairImage.builder()
                .orderId(orderId)
                .imageUrl("/api/v1/repair-media/unsynced-photo.jpg")
                .mediaType(RepairMediaType.IMAGE)
                .uploadedAt(Instant.now())
                .build();
        legacyImg.setId(imgId);

        when(repairOrderRepository.findByIdInAndIsDeletedFalse(any())).thenReturn(List.of(legacyOrder));
        when(repairDeviceRepository.findByOrderIdIn(any())).thenReturn(List.of());
        when(confirmationRepository.findByOrderIdInAndIsDeletedFalse(any())).thenReturn(List.of());
        when(repairImageRepository.findByOrderIdInAndIsDeletedFalse(any())).thenReturn(List.of(legacyImg));
        when(mediaAssetRepository.findByStorageUrlIn(any())).thenReturn(List.of());
        when(mediaAssetRepository.findByBucketNameAndObjectKey("repair-media", "unsynced-photo.jpg"))
                .thenReturn(Optional.empty());
        when(s3Client.statObject("repair-media", "unsynced-photo.jpg")).thenReturn(Optional.of(
                ObjectStorageCleanupClient.StorageObjectMetadata.builder()
                        .bucketName("repair-media")
                        .objectKey("unsynced-photo.jpg")
                        .size(3_200_000L)
                        .contentType("image/jpeg")
                        .build()
        ));
        when(mediaAssetRepository.save(any(MediaAsset.class))).thenAnswer(inv -> {
            MediaAsset a = inv.getArgument(0);
            if (a.getId() == null) a.setId(UUID.randomUUID());
            return a;
        });
        when(mediaReferenceRepository.findByMediaIdAndReferenceTypeAndReferenceId(any(), any(), any()))
                .thenReturn(Optional.empty());
        when(mediaReferenceRepository.existsByMediaIdAndActiveTrue(any())).thenReturn(false);
        when(mediaCleanupJobRepository.save(any(MediaCleanupJob.class))).thenAnswer(inv -> {
            MediaCleanupJob j = inv.getArgument(0);
            if (j.getId() == null) j.setId(UUID.randomUUID());
            return j;
        });
        when(batchWorker.processClaimedMedia(any(), any(MediaAsset.class))).thenAnswer(inv -> {
            MediaAsset a = inv.getArgument(1);
            return MediaCleanupBatchWorker.ItemProcessResult.builder()
                    .outcome(CleanupLogOutcome.SUCCESS)
                    .freedBytes(a.getFileSize())
                    .build();
        });

        var res = service.deleteMediaForSelectedOrders(List.of(orderId), false, "admin", null);

        assertThat(res.getProcessedOrders()).isEqualTo(1);
        assertThat(res.getDeletedFiles()).isEqualTo(1);
        assertThat(res.getFreedBytes()).isEqualTo(3_200_000L);
        assertThat(legacyOrder.getMediaCleanedAt()).isNotNull();
    }
}
