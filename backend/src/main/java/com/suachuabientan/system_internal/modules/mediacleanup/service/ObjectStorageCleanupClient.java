package com.suachuabientan.system_internal.modules.mediacleanup.service;

import io.minio.BucketExistsArgs;
import io.minio.ListObjectsArgs;
import io.minio.MinioClient;
import io.minio.RemoveObjectArgs;
import io.minio.Result;
import io.minio.StatObjectArgs;
import io.minio.StatObjectResponse;
import io.minio.errors.ErrorResponseException;
import io.minio.messages.Item;
import lombok.Builder;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

@Slf4j
@Component
@RequiredArgsConstructor
public class ObjectStorageCleanupClient {

    private final MinioClient minioClient;

    @Getter
    @Builder
    public static class StorageDeleteResult {
        private final boolean success;
        private final boolean alreadyAbsent;
        private final long durationMs;
        private final String errorCode;
        private final String errorMessage;
    }

    @Getter
    @Builder
    public static class StorageObjectMetadata {
        private final String bucketName;
        private final String objectKey;
        private final long size;
        private final String contentType;
    }

    public Optional<StorageObjectMetadata> statObject(String bucketName, String objectKey) {
        try {
            StatObjectResponse stat = minioClient.statObject(
                    StatObjectArgs.builder()
                            .bucket(bucketName)
                            .object(objectKey)
                            .build()
            );
            return Optional.of(StorageObjectMetadata.builder()
                    .bucketName(bucketName)
                    .objectKey(objectKey)
                    .size(stat.size())
                    .contentType(stat.contentType())
                    .build());
        } catch (ErrorResponseException ex) {
            String code = ex.errorResponse() != null ? ex.errorResponse().code() : "";
            if ("NoSuchKey".equalsIgnoreCase(code)
                    || "NoSuchObject".equalsIgnoreCase(code)
                    || "NoSuchBucket".equalsIgnoreCase(code)) {
                return Optional.empty();
            }
            log.warn("S3 statObject error (bucket={}, key={}, code={}): {}", bucketName, objectKey, code, ex.getMessage());
            return Optional.empty();
        } catch (Exception ex) {
            log.warn("S3 statObject failed (bucket={}, key={}): {}", bucketName, objectKey, ex.getMessage());
            return Optional.empty();
        }
    }

    public List<StorageObjectMetadata> listObjects(String bucketName) {
        List<StorageObjectMetadata> results = new ArrayList<>();
        try {
            boolean exists = minioClient.bucketExists(BucketExistsArgs.builder().bucket(bucketName).build());
            if (!exists) {
                return results;
            }
            Iterable<Result<Item>> objects = minioClient.listObjects(
                    ListObjectsArgs.builder()
                            .bucket(bucketName)
                            .recursive(true)
                            .build()
            );
            for (Result<Item> r : objects) {
                Item item = r.get();
                if (item != null && !item.isDir()) {
                    results.add(StorageObjectMetadata.builder()
                            .bucketName(bucketName)
                            .objectKey(item.objectName())
                            .size(item.size())
                            .contentType(null)
                            .build());
                }
            }
        } catch (Exception ex) {
            log.warn("Failed to list objects in bucket {}: {}", bucketName, ex.getMessage());
        }
        return results;
    }

    /**
     * Thực hiện xóa đối tượng trên S3 / S3-compatible Object Storage (MinIO).
     * Thao tác đảm bảo tính Idempotent: nếu object hoặc bucket đã không tồn tại (NoSuchKey / NoSuchObject / NoSuchBucket),
     * vẫn trả về success = true để PostgreSQL tiến hành cập nhật trạng thái SOFT_DELETED.
     */
    public StorageDeleteResult deleteObject(String bucketName, String objectKey) {
        long startNanos = System.nanoTime();
        try {
            minioClient.removeObject(
                    RemoveObjectArgs.builder()
                            .bucket(bucketName)
                            .object(objectKey)
                            .build()
            );
            long durationMs = (System.nanoTime() - startNanos) / 1_000_000L;
            return StorageDeleteResult.builder()
                    .success(true)
                    .alreadyAbsent(false)
                    .durationMs(durationMs)
                    .build();
        } catch (ErrorResponseException ex) {
            long durationMs = (System.nanoTime() - startNanos) / 1_000_000L;
            String code = ex.errorResponse() != null ? ex.errorResponse().code() : "S3_ERROR";
            if ("NoSuchKey".equalsIgnoreCase(code)
                    || "NoSuchObject".equalsIgnoreCase(code)
                    || "NoSuchBucket".equalsIgnoreCase(code)) {
                log.debug("Object already absent on S3 storage (bucket={}, key={}, code={})", bucketName, objectKey, code);
                return StorageDeleteResult.builder()
                        .success(true)
                        .alreadyAbsent(true)
                        .durationMs(durationMs)
                        .build();
            }
            log.warn("S3 error deleting object (bucket={}, key={}, code={}): {}", bucketName, objectKey, code, ex.getMessage());
            return StorageDeleteResult.builder()
                    .success(false)
                    .alreadyAbsent(false)
                    .durationMs(durationMs)
                    .errorCode(code)
                    .errorMessage(ex.getMessage())
                    .build();
        } catch (Exception ex) {
            long durationMs = (System.nanoTime() - startNanos) / 1_000_000L;
            String errorCode = ex.getClass().getSimpleName();
            log.warn("Failed to delete object from S3 storage (bucket={}, key={}): {}", bucketName, objectKey, ex.getMessage());
            return StorageDeleteResult.builder()
                    .success(false)
                    .alreadyAbsent(false)
                    .durationMs(durationMs)
                    .errorCode(errorCode)
                    .errorMessage(ex.getMessage())
                    .build();
        }
    }
}

