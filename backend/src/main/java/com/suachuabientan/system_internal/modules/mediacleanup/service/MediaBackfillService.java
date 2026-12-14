package com.suachuabientan.system_internal.modules.mediacleanup.service;

import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaAsset;
import com.suachuabientan.system_internal.modules.mediacleanup.entity.MediaReference;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaAssetStatus;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaModuleSource;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaAssetRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.repository.MediaReferenceRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import lombok.Builder;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

@Slf4j
@Service
@RequiredArgsConstructor
public class MediaBackfillService {

    private static final String REPAIR_MEDIA_PREFIX = "/api/v1/repair-media/";
    private static final String MESSAGE_MEDIA_PREFIX = "/api/v1/message-media/";

    private final RepairImageRepository repairImageRepository;
    private final MediaAssetRepository mediaAssetRepository;
    private final MediaReferenceRepository mediaReferenceRepository;
    private final ObjectStorageCleanupClient objectStorageCleanupClient;

    @Value("${app.repair.minio.bucket:repair-media}")
    private String repairBucket;

    @Value("${app.messaging.minio.bucket:message-media}")
    private String messageBucket;

    @Getter
    @Builder
    public static class BackfillSummary {
        private final int scannedRepairImages;
        private final int createdAssets;
        private final int updatedSizes;
        private final int createdReferences;
        private final int unreferencedObjectsDiscovered;
        private final long totalTrackedBytes;
        private final Instant completedAt;
    }

    /**
     * Đồng bộ hóa an toàn (idempotent) các tệp media cũ trên MinIO và bảng repair_images
     * vào bảng media_assets & media_references. Không xóa bất kỳ tệp nào.
     */
    @Transactional
    public BackfillSummary syncLegacyMedia() {
        Map<String, ObjectStorageCleanupClient.StorageObjectMetadata> repairObjects = indexBucket(repairBucket);
        Map<String, ObjectStorageCleanupClient.StorageObjectMetadata> messageObjects = indexBucket(messageBucket);

        int scannedRepairImages = 0;
        int createdAssets = 0;
        int updatedSizes = 0;
        int createdReferences = 0;
        int unreferencedDiscovered = 0;

        List<RepairImage> repairImages = repairImageRepository.findByIsDeletedFalse();
        for (RepairImage img : repairImages) {
            scannedRepairImages++;
            String url = img.getImageUrl();
            String objectKey = extractObjectKey(url, REPAIR_MEDIA_PREFIX);
            if (!StringUtils.hasText(objectKey)) {
                continue;
            }

            ObjectStorageCleanupClient.StorageObjectMetadata s3Meta = repairObjects.get(objectKey);
            long detectedSize = s3Meta != null ? s3Meta.getSize() : 0L;

            Optional<MediaAsset> existingOpt = mediaAssetRepository.findByBucketNameAndObjectKey(repairBucket, objectKey);
            MediaAsset asset;
            if (existingOpt.isPresent()) {
                asset = existingOpt.get();
                if (asset.getFileSize() <= 0 && detectedSize > 0) {
                    asset.setFileSize(detectedSize);
                    asset = mediaAssetRepository.save(asset);
                    updatedSizes++;
                }
            } else {
                // Nếu object không còn trên MinIO thì đánh dấu SOFT_DELETED, nếu còn thì ACTIVE
                boolean existsOnStorage = s3Meta != null;
                asset = MediaAsset.builder()
                        .bucketName(repairBucket)
                        .objectKey(objectKey)
                        .storageUrl(url.trim())
                        .originalFilename(objectKey)
                        .contentType(guessContentType(objectKey))
                        .fileSize(detectedSize)
                        .moduleSource(MediaModuleSource.REPAIR)
                        .status(existsOnStorage ? MediaAssetStatus.ACTIVE : MediaAssetStatus.SOFT_DELETED)
                        .deletedAt(existsOnStorage ? null : Instant.now())
                        .expiresAt(null)
                        .createdBy(img.getUploadedBy())
                        .createdAt(img.getUploadedAt() != null ? img.getUploadedAt() : Instant.now())
                        .build();
                asset = mediaAssetRepository.save(asset);
                createdAssets++;
            }

            if (asset.getStatus() == MediaAssetStatus.ACTIVE) {
                String refId = img.getId().toString();
                Optional<MediaReference> refOpt = mediaReferenceRepository
                        .findByMediaIdAndReferenceTypeAndReferenceId(asset.getId(), MediaReferenceType.REPAIR_IMAGE, refId);
                if (refOpt.isEmpty()) {
                    mediaReferenceRepository.save(MediaReference.builder()
                            .mediaId(asset.getId())
                            .referenceType(MediaReferenceType.REPAIR_IMAGE)
                            .referenceId(refId)
                            .active(true)
                            .build());
                    createdReferences++;
                }
            }
        }

        // Đăng ký các object còn lại trên MinIO chưa có trong media_assets (không tự gán expiresAt để tránh xóa nhầm)
        unreferencedDiscovered += registerUntrackedBucketObjects(
                repairBucket, REPAIR_MEDIA_PREFIX, MediaModuleSource.REPAIR, repairObjects);
        unreferencedDiscovered += registerUntrackedBucketObjects(
                messageBucket, MESSAGE_MEDIA_PREFIX, MediaModuleSource.MESSAGING, messageObjects);

        long totalBytes = repairObjects.values().stream().mapToLong(ObjectStorageCleanupClient.StorageObjectMetadata::getSize).sum()
                + messageObjects.values().stream().mapToLong(ObjectStorageCleanupClient.StorageObjectMetadata::getSize).sum();

        log.info("Media backfill completed: scannedRepairImages={}, createdAssets={}, updatedSizes={}, createdRefs={}, untrackedMinio={}",
                scannedRepairImages, createdAssets, updatedSizes, createdReferences, unreferencedDiscovered);

        return BackfillSummary.builder()
                .scannedRepairImages(scannedRepairImages)
                .createdAssets(createdAssets)
                .updatedSizes(updatedSizes)
                .createdReferences(createdReferences)
                .unreferencedObjectsDiscovered(unreferencedDiscovered)
                .totalTrackedBytes(totalBytes)
                .completedAt(Instant.now())
                .build();
    }

    private int registerUntrackedBucketObjects(
            String bucketName,
            String urlPrefix,
            MediaModuleSource source,
            Map<String, ObjectStorageCleanupClient.StorageObjectMetadata> objects
    ) {
        int discovered = 0;
        for (ObjectStorageCleanupClient.StorageObjectMetadata meta : objects.values()) {
            String key = meta.getObjectKey();
            if (!StringUtils.hasText(key)) {
                continue;
            }
            Optional<MediaAsset> existingOpt = mediaAssetRepository.findByBucketNameAndObjectKey(bucketName, key);
            if (existingOpt.isPresent()) {
                MediaAsset asset = existingOpt.get();
                if (asset.getFileSize() <= 0 && meta.getSize() > 0) {
                    asset.setFileSize(meta.getSize());
                    mediaAssetRepository.save(asset);
                }
                continue;
            }
            MediaAsset created = MediaAsset.builder()
                    .bucketName(bucketName)
                    .objectKey(key)
                    .storageUrl(urlPrefix + key)
                    .originalFilename(key)
                    .contentType(guessContentType(key))
                    .fileSize(meta.getSize())
                    .moduleSource(source)
                    .status(MediaAssetStatus.ACTIVE)
                    .expiresAt(null)
                    .build();
            mediaAssetRepository.save(created);
            discovered++;
        }
        return discovered;
    }

    private Map<String, ObjectStorageCleanupClient.StorageObjectMetadata> indexBucket(String bucketName) {
        Map<String, ObjectStorageCleanupClient.StorageObjectMetadata> map = new HashMap<>();
        if (!StringUtils.hasText(bucketName)) {
            return map;
        }
        for (ObjectStorageCleanupClient.StorageObjectMetadata item : objectStorageCleanupClient.listObjects(bucketName)) {
            if (StringUtils.hasText(item.getObjectKey())) {
                map.put(item.getObjectKey(), item);
            }
        }
        return map;
    }

    public static String extractObjectKey(String url, String prefix) {
        if (!StringUtils.hasText(url)) {
            return null;
        }
        String trimmed = url.trim();
        int idx = trimmed.indexOf(prefix);
        if (idx < 0) {
            return null;
        }
        String key = trimmed.substring(idx + prefix.length());
        int queryIdx = key.indexOf('?');
        if (queryIdx >= 0) {
            key = key.substring(0, queryIdx);
        }
        return key.trim();
    }

    private String guessContentType(String key) {
        String lower = key.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
        if (lower.endsWith(".png")) return "image/png";
        if (lower.endsWith(".webp")) return "image/webp";
        if (lower.endsWith(".gif")) return "image/gif";
        if (lower.endsWith(".mp4")) return "video/mp4";
        if (lower.endsWith(".mov")) return "video/quicktime";
        if (lower.endsWith(".pdf")) return "application/pdf";
        if (lower.endsWith(".m4a") || lower.endsWith(".mp3") || lower.endsWith(".ogg")) return "audio/mpeg";
        return "application/octet-stream";
    }
}
