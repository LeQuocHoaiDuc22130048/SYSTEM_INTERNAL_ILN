package com.suachuabientan.system_internal.modules.mediacleanup.service;

import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaReference;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaReferenceRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MediaBackfillServiceTest {

    @Mock private RepairImageRepository repairImageRepository;
    @Mock private MediaAssetRepository mediaAssetRepository;
    @Mock private MediaReferenceRepository mediaReferenceRepository;
    @Mock private ObjectStorageCleanupClient objectStorageCleanupClient;

    private MediaBackfillService service;

    @BeforeEach
    void setUp() {
        service = new MediaBackfillService(
                repairImageRepository,
                mediaAssetRepository,
                mediaReferenceRepository,
                objectStorageCleanupClient
        );
        ReflectionTestUtils.setField(service, "repairBucket", "repair-media");
        ReflectionTestUtils.setField(service, "messageBucket", "message-media");
    }

    @Test
    @DisplayName("Đồng bộ legacy repair_images và MinIO objects vào media_assets mà không gán expiresAt hay xóa dữ liệu")
    void syncLegacyMediaShouldBackfillMissingAssetsAndReferencesSafely() {
        UUID imgId = UUID.randomUUID();
        RepairImage img = RepairImage.builder()
                .orderId(UUID.randomUUID())
                .imageUrl("/api/v1/repair-media/legacy-01.jpg")
                .mediaType(RepairMediaType.IMAGE)
                .uploadedAt(Instant.now())
                .build();
        img.setId(imgId);

        ObjectStorageCleanupClient.StorageObjectMetadata s3Obj1 =
                ObjectStorageCleanupClient.StorageObjectMetadata.builder()
                        .bucketName("repair-media")
                        .objectKey("legacy-01.jpg")
                        .size(2_500_000L)
                        .build();
        ObjectStorageCleanupClient.StorageObjectMetadata s3Orphan =
                ObjectStorageCleanupClient.StorageObjectMetadata.builder()
                        .bucketName("repair-media")
                        .objectKey("orphan-02.mp4")
                        .size(10_000_000L)
                        .build();

        when(objectStorageCleanupClient.listObjects("repair-media")).thenReturn(List.of(s3Obj1, s3Orphan));
        when(objectStorageCleanupClient.listObjects("message-media")).thenReturn(List.of());
        when(repairImageRepository.findByIsDeletedFalse()).thenReturn(List.of(img));

        UUID createdAssetId = UUID.randomUUID();
        when(mediaAssetRepository.findByBucketNameAndObjectKey("repair-media", "legacy-01.jpg"))
                .thenReturn(Optional.empty())
                .thenReturn(Optional.of(MediaAsset.builder()
                        .id(createdAssetId)
                        .bucketName("repair-media")
                        .objectKey("legacy-01.jpg")
                        .fileSize(2_500_000L)
                        .status(MediaAssetStatus.ACTIVE)
                        .build()));
        when(mediaAssetRepository.findByBucketNameAndObjectKey("repair-media", "orphan-02.mp4"))
                .thenReturn(Optional.empty());
        when(mediaAssetRepository.save(any(MediaAsset.class))).thenAnswer(inv -> {
            MediaAsset a = inv.getArgument(0);
            if (a.getId() == null) a.setId(createdAssetId);
            assertThat(a.getExpiresAt()).isNull();
            return a;
        });
        when(mediaReferenceRepository.findByMediaIdAndReferenceTypeAndReferenceId(
                createdAssetId, MediaReferenceType.REPAIR_IMAGE, imgId.toString()))
                .thenReturn(Optional.empty());

        var summary = service.syncLegacyMedia();

        assertThat(summary.getScannedRepairImages()).isEqualTo(1);
        assertThat(summary.getCreatedAssets()).isEqualTo(1);
        assertThat(summary.getCreatedReferences()).isEqualTo(1);
        assertThat(summary.getUnreferencedObjectsDiscovered()).isEqualTo(1);
        assertThat(summary.getTotalTrackedBytes()).isEqualTo(12_500_000L);
        verify(mediaReferenceRepository).save(any(MediaReference.class));
        verify(objectStorageCleanupClient, never()).deleteObject(any(), any());
    }
}
