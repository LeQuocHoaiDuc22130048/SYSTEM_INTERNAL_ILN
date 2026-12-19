package com.suachuabientan.system_internal.modules.repair.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaModuleSource;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import io.minio.BucketExistsArgs;
import io.minio.GetObjectArgs;
import io.minio.GetObjectResponse;
import io.minio.MakeBucketArgs;
import io.minio.MinioClient;
import io.minio.PutObjectArgs;
import io.minio.StatObjectArgs;
import io.minio.StatObjectResponse;
import io.minio.errors.ErrorResponseException;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Service
public class RepairMediaStorageService {
    private static final long MAX_IMAGE_BYTES = 10L * 1024 * 1024;
    private static final Set<String> IMAGE_EXTENSIONS = Set.of("jpg", "jpeg", "png", "gif", "webp", "heic", "heif");
    private static final Set<String> VIDEO_EXTENSIONS = Set.of("mp4", "mov", "m4v", "webm", "avi", "mkv", "3gp");
    private static final Set<String> DOCUMENT_EXTENSIONS = Set.of("pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "zip", "rar", "7z", "csv");

    private final MinioClient minioClient;
    private final String bucket;
    private final long maxFileSize;
    private MediaLifecycleService mediaLifecycleService;

    public RepairMediaStorageService(
            MinioClient minioClient,
            @Value("${app.repair.minio.bucket:repair-media}") String bucket,
            @Value("${app.repair.max-file-size:157286400}") long maxFileSize) {
        this.minioClient = minioClient;
        this.bucket = bucket;
        this.maxFileSize = maxFileSize;
    }

    @Autowired(required = false)
    public void setMediaLifecycleService(MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }

    public RepairMediaType resolveStatusMediaType(MultipartFile file, RepairMediaType requestedType) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Vui lòng chọn tệp ảnh hoặc video hợp lệ", 400);
        }
        if (requestedType != null) {
            if (requestedType != RepairMediaType.IMAGE && requestedType != RepairMediaType.VIDEO) {
                throw new BusinessException("Chỉ hỗ trợ tải lên ảnh hoặc video khi cập nhật trạng thái", 400);
            }
            return requestedType;
        }
        String originalName = StringUtils.cleanPath(
                StringUtils.hasText(file.getOriginalFilename()) ? file.getOriginalFilename() : "");
        String extension = extensionOf(originalName);
        String normalizedContentType = file.getContentType() == null
                ? ""
                : file.getContentType().toLowerCase(Locale.ROOT);

        if (normalizedContentType.startsWith("video/") || VIDEO_EXTENSIONS.contains(extension)) {
            return RepairMediaType.VIDEO;
        }
        if (normalizedContentType.startsWith("image/") || IMAGE_EXTENSIONS.contains(extension)) {
            return RepairMediaType.IMAGE;
        }
        throw new BusinessException("Chỉ hỗ trợ tải lên tệp hình ảnh hoặc video khi cập nhật trạng thái", 400);
    }

    public StoredMedia store(MultipartFile file, RepairMediaType mediaType) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Tep tai len khong duoc de trong");
        }
        if (file.getSize() > maxFileSize
                || (mediaType == RepairMediaType.IMAGE && file.getSize() > MAX_IMAGE_BYTES)) {
            long maxMb = Math.max(1L, maxFileSize / (1024L * 1024L));
            throw new BusinessException(mediaType == RepairMediaType.IMAGE
                    ? "Ảnh không được vượt quá 10 MB"
                    : mediaType == RepairMediaType.VIDEO ? "Video không được vượt quá " + maxMb + " MB"
                    : "Tài liệu không được vượt quá " + maxMb + " MB");
        }

        String originalName = StringUtils.cleanPath(
                StringUtils.hasText(file.getOriginalFilename()) ? file.getOriginalFilename() : "attachment");
        if (originalName.contains("..")) {
            throw new BusinessException("Ten tep khong hop le");
        }
        String extension = extensionOf(originalName);
        validateMediaType(mediaType, file.getContentType(), extension);

        String storedName = UUID.randomUUID() + (extension.isEmpty() ? "" : "." + extension);
        String contentType = StringUtils.hasText(file.getContentType())
                ? file.getContentType()
                : "application/octet-stream";
        try {
            ensureBucket();
            minioClient.putObject(PutObjectArgs.builder()
                    .bucket(bucket)
                    .object(storedName)
                    .contentType(contentType)
                    .stream(file.getInputStream(), file.getSize(), -1)
                    .build());
        } catch (Exception exception) {
            throw new BusinessException("Khong the luu tep dinh kem cua don");
        }
        String storageUrl = "/api/v1/repair-media/" + storedName;
        if (mediaLifecycleService != null) {
            mediaLifecycleService.registerUploadedMedia(
                    bucket,
                    storedName,
                    storageUrl,
                    originalName,
                    contentType,
                    file.getSize(),
                    MediaModuleSource.REPAIR,
                    null,
                    null);
        }
        return new StoredMedia(storageUrl, originalName);
    }

    public DownloadedMedia load(String storedName) {
        if (!StringUtils.hasText(storedName) || storedName.contains("..")
                || storedName.contains("/") || storedName.contains("\\")) {
            throw new BusinessException("Duong dan tep khong hop le");
        }
        if (mediaLifecycleService != null && mediaLifecycleService.isSoftDeleted(bucket, storedName)) {
            throw new BusinessException("Tệp đính kèm đã hết thời hạn lưu trữ", 410);
        }
        try {
            StatObjectResponse metadata = minioClient.statObject(StatObjectArgs.builder()
                    .bucket(bucket)
                    .object(storedName)
                    .build());
            GetObjectResponse stream = minioClient.getObject(GetObjectArgs.builder()
                    .bucket(bucket)
                    .object(storedName)
                    .build());
            return new DownloadedMedia(stream, metadata.contentType(), metadata.size());
        } catch (ErrorResponseException exception) {
            String code = exception.errorResponse().code();
            if ("NoSuchKey".equals(code) || "NoSuchObject".equals(code) || "NoSuchBucket".equals(code)) {
                throw new BusinessException("Khong tim thay tep dinh kem", 404);
            }
            throw new BusinessException("Khong the tai tep dinh kem", 502);
        } catch (Exception exception) {
            throw new BusinessException("Khong the tai tep dinh kem", 502);
        }
    }

    private void ensureBucket() throws Exception {
        if (!minioClient.bucketExists(BucketExistsArgs.builder().bucket(bucket).build())) {
            minioClient.makeBucket(MakeBucketArgs.builder().bucket(bucket).build());
        }
    }

    private void validateMediaType(RepairMediaType mediaType, String contentType, String extension) {
        String normalizedContentType = contentType == null ? "" : contentType.toLowerCase(Locale.ROOT);
        if (mediaType == RepairMediaType.IMAGE
                && !normalizedContentType.startsWith("image/")
                && !IMAGE_EXTENSIONS.contains(extension)) {
            throw new BusinessException("Tep duoc chon khong phai hinh anh");
        }
        if (mediaType == RepairMediaType.VIDEO
                && !normalizedContentType.startsWith("video/")
                && !VIDEO_EXTENSIONS.contains(extension)) {
            throw new BusinessException("Tep duoc chon khong phai video");
        }
        if (mediaType == RepairMediaType.DOCUMENT
                && !normalizedContentType.startsWith("application/")
                && !normalizedContentType.startsWith("text/")
                && !DOCUMENT_EXTENSIONS.contains(extension)) {
            throw new BusinessException("Tep duoc chon khong phai tai lieu hop le");
        }
    }

    private String extensionOf(String fileName) {
        int separator = fileName.lastIndexOf('.');
        if (separator < 0 || separator == fileName.length() - 1) {
            return "";
        }
        String extension = fileName.substring(separator + 1).toLowerCase(Locale.ROOT);
        return extension.matches("[a-z0-9]{1,10}") ? extension : "";
    }

    public record StoredMedia(String publicUrl, String originalFileName) {
    }

    public record DownloadedMedia(GetObjectResponse stream, String contentType, long size) {
    }
}
