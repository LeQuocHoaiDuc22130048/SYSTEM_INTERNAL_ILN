package com.suachuabientan.system_internal.modules.update.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.update.dto.AppUpdateInfo;
import com.suachuabientan.system_internal.modules.update.entity.AppUpdate;
import com.suachuabientan.system_internal.modules.update.service.AppUpdateService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.net.MalformedURLException;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.List;
import java.util.UUID;

@Tag(name = "App Update", description = "Quản lý cập nhật tự động cho ứng dụng client")
@RestController
@RequestMapping("/api/v1/app-updates")
@RequiredArgsConstructor
public class AppUpdateController {

    private static final Logger log = LoggerFactory.getLogger(AppUpdateController.class);

    private final AppUpdateService appUpdateService;

    @Value("${app.update.latest-version:1.1.3}")
    private String latestVersion;

    @Value("${app.update.changelog:- Cập nhật giao diện mới\n- Sửa lỗi kết nối mạng}")
    private String changelog;

    @Value("${app.update.download-url:/api/v1/app-updates/download/system_internal_v1.1.3.apk}")
    private String downloadUrl;

    @Value("${app.update.mandatory:false}")
    private boolean mandatory;

    @Value("${app.update.release-dir:./releases}")
    private String releaseDir;

    @Value("${app.update.public-base-url:}")
    private String publicBaseUrl;

    @Value("${app.update.ios.bundle-id:com.suachuabientan.system}")
    private String iosBundleId;

    @Value("${app.update.ios.app-title:System Inverter Likenew}")
    private String iosAppTitle;

    @Value("${app.update.ios.app-store-url:https://apps.apple.com/us/app/inverter-like-new-system/id6809314317}")
    private String iosAppStoreUrl;

    @Operation(summary = "Kiểm tra phiên bản cập nhật")
    @GetMapping("/check")
    public ResponseEntity<ApiResponse<AppUpdateInfo>> checkUpdate(
            @RequestParam String version,
            @RequestParam(required = false, defaultValue = "android") String platform,
            @RequestParam(required = false, defaultValue = "PRODUCTION") String channel,
            HttpServletRequest request) {
        String normalizedPlatform = (platform != null && "ios".equalsIgnoreCase(platform.trim())) ? "IOS" : 
                ((platform != null && "web".equalsIgnoreCase(platform.trim())) ? "WEB" : "ANDROID");
        String normalizedChannel = (channel != null && !channel.isBlank()) ? channel.trim().toUpperCase() : "PRODUCTION";
        
        AppUpdate latest = appUpdateService.getLatestReleased(normalizedPlatform, normalizedChannel);
        
        String currentLatestVersion;
        String currentDownloadUrl;
        boolean currentMandatory;
        String currentChangelog;
        String sha256 = null;
        Long fileSize = null;
        String minSupportedVersion = null;

        if (latest != null) {
            currentLatestVersion = latest.getVersion();
            currentDownloadUrl = latest.getDownloadUrl();
            currentMandatory = appUpdateService.isMandatory(latest, version);
            currentChangelog = latest.getChangelog();
            sha256 = latest.getSha256();
            fileSize = latest.getFileSize();
            minSupportedVersion = latest.getMinSupportedVersion();
            normalizedChannel = latest.getChannel();
        } else {
            currentLatestVersion = latestVersion;
            currentMandatory = mandatory;
            currentChangelog = changelog;
            if ("IOS".equals(normalizedPlatform)) {
                currentDownloadUrl = (iosAppStoreUrl != null && !iosAppStoreUrl.isBlank())
                        ? iosAppStoreUrl
                        : "https://apps.apple.com/us/app/inverter-like-new-system/id6809314317";
            } else {
                currentDownloadUrl = downloadUrl;
            }
        }

        boolean updateAvailable = appUpdateService.isVersionNewer(currentLatestVersion, version);
        String formattedChangelog = currentChangelog != null ? currentChangelog.replace("\\n", "\n") : "";
        AppUpdateInfo updateInfo = new AppUpdateInfo(
            updateAvailable,
            currentLatestVersion,
            currentDownloadUrl,
            currentMandatory,
            formattedChangelog,
            sha256,
            fileSize,
            minSupportedVersion,
            normalizedChannel
        );
        return ResponseEntity.ok(ApiResponse.success(updateInfo));
    }

    @Operation(summary = "Lấy thông tin phiên bản Web hiện tại")
    @GetMapping("/web-version")
    public ResponseEntity<ApiResponse<AppUpdateInfo>> getWebVersion() {
        AppUpdate latest = appUpdateService.getLatestReleased("WEB", "PRODUCTION");
        String currentVersion = latest != null ? latest.getVersion() : latestVersion;
        String currentChangelog = latest != null ? latest.getChangelog() : changelog;
        return ResponseEntity.ok(ApiResponse.success(new AppUpdateInfo(
            false,
            currentVersion,
            "",
            false,
            currentChangelog != null ? currentChangelog.replace("\\n", "\n") : "",
            null,
            null,
            null,
            "PRODUCTION"
        )));
    }

    @Operation(summary = "Tải manifest.plist cho môi trường iOS")
    @GetMapping(value = "/ios/manifest.plist", produces = {"application/x-plist;charset=UTF-8", "text/xml;charset=UTF-8", MediaType.APPLICATION_XML_VALUE})
    public ResponseEntity<String> getIosManifest(
            @RequestParam(required = false) String version,
            @RequestParam(required = false, defaultValue = "PRODUCTION") String channel,
            HttpServletRequest request) {
        AppUpdate latest = appUpdateService.getLatestReleased("IOS", channel);
        String rawTargetVersion = (version != null && !version.isBlank())
                ? version.trim()
                : (latest != null && latest.getVersion() != null ? latest.getVersion().trim() : latestVersion);
        if (rawTargetVersion == null || !rawTargetVersion.matches("^[0-9]+(\\.[0-9]+){1,3}(\\+[0-9]+)?$")) {
            throw new com.suachuabientan.system_internal.common.exception.BusinessException("Phiên bản không hợp lệ", 400);
        }
        String targetVersion = rawTargetVersion;

        String baseUrl = getBaseUrl(request);
        String ipaUrl;
        if ((version == null || version.isBlank()) && latest != null
                && latest.getDownloadUrl() != null && latest.getDownloadUrl().toLowerCase().endsWith(".ipa")) {
            String rawUrl = latest.getDownloadUrl().trim();
            ipaUrl = rawUrl.startsWith("/") ? baseUrl + rawUrl : rawUrl;
        } else {
            String filename = appUpdateService.buildReleaseFilename("IOS", channel, targetVersion);
            ipaUrl = baseUrl + "/api/v1/app-updates/download/" + filename;
        }

        String plistXml = """
                <?xml version="1.0" encoding="UTF-8"?>
                <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
                <plist version="1.0">
                <dict>
                    <key>items</key>
                    <array>
                        <dict>
                            <key>assets</key>
                            <array>
                                <dict>
                                    <key>kind</key>
                                    <string>software-package</string>
                                    <key>url</key>
                                    <string>%s</string>
                                </dict>
                            </array>
                            <key>metadata</key>
                            <dict>
                                <key>bundle-identifier</key>
                                <string>%s</string>
                                <key>bundle-version</key>
                                <string>%s</string>
                                <key>kind</key>
                                <string>software</string>
                                <key>title</key>
                                <string>%s</string>
                            </dict>
                        </dict>
                    </array>
                </dict>
                </plist>
                """.formatted(
                escapeXml(ipaUrl),
                escapeXml(iosBundleId),
                escapeXml(targetVersion),
                escapeXml(iosAppTitle)
        );

        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("application/x-plist;charset=UTF-8"))
                .body(plistXml);
    }

    private String getBaseUrl(HttpServletRequest request) {
        if (publicBaseUrl != null && !publicBaseUrl.isBlank()) {
            return publicBaseUrl.replaceAll("/+$", "");
        }
        if (request == null) {
            return "https://localhost:8080";
        }
        String scheme = request.getHeader("X-Forwarded-Proto");
        if (scheme == null || (!"http".equalsIgnoreCase(scheme.trim()) && !"https".equalsIgnoreCase(scheme.trim()))) {
            scheme = request.getScheme();
        } else {
            scheme = scheme.trim().toLowerCase();
        }
        String host = request.getHeader("X-Forwarded-Host");
        if (host != null && host.contains(",")) {
            host = host.substring(0, host.indexOf(','));
        }
        if (host == null || !host.trim().matches("^[a-zA-Z0-9.-]+(:[0-9]{1,5})?$")) {
            String headerHost = request.getHeader("Host");
            if (headerHost != null && headerHost.trim().matches("^[a-zA-Z0-9.-]+(:[0-9]{1,5})?$")) {
                host = headerHost.trim();
            } else {
                int port = request.getServerPort();
                boolean isDefaultPort = ("http".equalsIgnoreCase(scheme) && port == 80)
                        || ("https".equalsIgnoreCase(scheme) && port == 443);
                host = request.getServerName() + (isDefaultPort ? "" : ":" + port);
            }
        } else {
            host = host.trim();
        }
        return scheme + "://" + host;
    }

    private static String escapeXml(String value) {
        if (value == null) return "";
        return value
                .replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&apos;");
    }

    @Operation(summary = "Lấy danh sách các bản cập nhật")
    @GetMapping
    @PreAuthorize("hasAuthority('APP_UPDATE_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<AppUpdate>>> getAllUpdates(
            @RequestParam(value = "platform", required = false) String platform,
            @RequestParam(value = "channel", required = false) String channel
    ) {
        return ResponseEntity.ok(ApiResponse.success(appUpdateService.getAllUpdates(platform, channel)));
    }

    @Operation(summary = "Tạo mới bản cập nhật")
    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('APP_UPDATE_UPLOAD') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<AppUpdate>> createUpdate(
            @RequestParam(value = "platform", defaultValue = "ANDROID") String platform,
            @RequestParam(value = "file", required = false) org.springframework.web.multipart.MultipartFile file,
            @RequestParam("version") String version,
            @RequestParam("changelog") String changelog,
            @RequestParam(value = "downloadUrl", required = false) String downloadUrl,
            @RequestParam(value = "mandatory", defaultValue = "false") boolean mandatory,
            @RequestParam(value = "status", defaultValue = "DRAFT") String status,
            @RequestParam(value = "minSupportedVersion", required = false) String minSupportedVersion,
            @RequestParam(value = "channel", defaultValue = "PRODUCTION") String channel,
            @RequestParam(value = "sha256", required = false) String sha256,
            @RequestParam(value = "fileSize", required = false) Long fileSize
    ) {
        AppUpdate created = appUpdateService.createUpdate(
            file,
            platform,
            version,
            changelog,
            downloadUrl,
            mandatory,
            status,
            minSupportedVersion,
            channel,
            sha256,
            fileSize
        );
        return ResponseEntity.ok(ApiResponse.success(created));
    }

    @Operation(summary = "Tải lên từng phân đoạn tệp cài đặt (tránh giới hạn dung lượng & timeout)")
    @PostMapping(value = "/upload-chunk", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('APP_UPDATE_UPLOAD') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<AppUpdateService.ChunkUploadResult>> uploadChunk(
            @RequestParam("uploadId") String uploadId,
            @RequestParam("chunkIndex") int chunkIndex,
            @RequestParam("totalChunks") int totalChunks,
            @RequestParam("chunk") org.springframework.web.multipart.MultipartFile chunk
    ) {
        AppUpdateService.ChunkUploadResult result =
                appUpdateService.saveUploadChunk(uploadId, chunkIndex, totalChunks, chunk);
        return ResponseEntity.ok(ApiResponse.success(result));
    }

    @Operation(summary = "Hoàn tất ghép tệp phân đoạn và tạo bản cập nhật")
    @PostMapping("/complete-chunked")
    @PreAuthorize("hasAuthority('APP_UPDATE_UPLOAD') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<AppUpdate>> completeChunkedUpload(
            @RequestParam("uploadId") String uploadId,
            @RequestParam("totalChunks") int totalChunks,
            @RequestParam("fileName") String fileName,
            @RequestParam(value = "platform", defaultValue = "ANDROID") String platform,
            @RequestParam("version") String version,
            @RequestParam("changelog") String changelog,
            @RequestParam(value = "mandatory", defaultValue = "false") boolean mandatory,
            @RequestParam(value = "status", defaultValue = "DRAFT") String status,
            @RequestParam(value = "minSupportedVersion", required = false) String minSupportedVersion,
            @RequestParam(value = "channel", defaultValue = "PRODUCTION") String channel
    ) {
        AppUpdate created = appUpdateService.completeChunkedUpload(
                uploadId,
                totalChunks,
                fileName,
                platform,
                version,
                changelog,
                mandatory,
                status,
                minSupportedVersion,
                channel
        );
        return ResponseEntity.ok(ApiResponse.success(created));
    }

    @Operation(summary = "Hủy phiên tải lên phân đoạn tạm thời")
    @DeleteMapping("/upload-chunk/{uploadId}")
    @PreAuthorize("hasAuthority('APP_UPDATE_UPLOAD') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> abortChunkedUpload(@PathVariable String uploadId) {
        appUpdateService.abortChunkedUpload(uploadId);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    @Operation(summary = "Phát hành bản cập nhật")
    @PostMapping("/{id}/release")
    @PreAuthorize("hasAuthority('APP_UPDATE_RELEASE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<AppUpdate>> releaseUpdate(@PathVariable UUID id) {
        AppUpdate released = appUpdateService.releaseUpdate(id);
        return ResponseEntity.ok(ApiResponse.success(released));
    }

    @Operation(summary = "Thu hồi bản cập nhật (Rollback)")
    @PostMapping("/{id}/rollback")
    @PreAuthorize("hasAuthority('APP_UPDATE_RELEASE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<AppUpdate>> rollbackUpdate(@PathVariable UUID id) {
        AppUpdate rolledBack = appUpdateService.rollbackUpdate(id);
        return ResponseEntity.ok(ApiResponse.success(rolledBack));
    }

    @Operation(summary = "Xóa bản cập nhật")
    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('APP_UPDATE_DELETE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteUpdate(@PathVariable UUID id) {
        appUpdateService.deleteUpdate(id);
        return ResponseEntity.ok(ApiResponse.success(null));
    }

    @Operation(summary = "Tải file cài đặt client")
    @GetMapping("/download/{filename:.+}")
    public ResponseEntity<Resource> downloadFile(@PathVariable String filename) {
        try {
            Path filePath = Paths.get(releaseDir).resolve(filename).normalize();
            // Prevent path traversal attacks
            if (!filePath.startsWith(Paths.get(releaseDir).normalize())) {
                log.warn("Path traversal attempt blocked: {}", filename);
                return ResponseEntity.status(403).build();
            }

            Resource resource = new UrlResource(filePath.toUri());

            if (resource.exists() && resource.isReadable()) {
                log.info("Downloading release file: {}", filename);
                return ResponseEntity.ok()
                    .contentType(MediaType.APPLICATION_OCTET_STREAM)
                    .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + resource.getFilename() + "\"")
                    .body(resource);
            } else {
                log.warn("Release file not found or not readable: {}", filename);
                return ResponseEntity.notFound().build();
            }
        } catch (MalformedURLException e) {
            log.error("Error path format: {}", filename, e);
            return ResponseEntity.badRequest().build();
        }
    }

    boolean isVersionNewer(String latest, String current) {
        return appUpdateService.isVersionNewer(latest, current);
    }
}
