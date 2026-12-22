package com.suachuabientan.system_internal.modules.servicecatalog.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.UpsertServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.service.ServiceCatalogService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Tag(name = "Service Catalog", description = "Quản lý danh mục & chi tiết dịch vụ hiển thị trên ứng dụng khách hàng")
@RestController
@RequiredArgsConstructor
public class ServiceCatalogController {

    private final ServiceCatalogService serviceCatalogService;

    // ─── PUBLIC ENDPOINTS (không cần đăng nhập, nằm dưới /api/v1/portal/**) ───

    @Operation(summary = "Lấy danh sách dịch vụ đang hoạt động (công khai cho khách & app)")
    @GetMapping("/api/v1/portal/services")
    public ResponseEntity<ApiResponse<List<ServiceCatalogItemDto>>> getPublicActiveServices() {
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.getActiveServices()));
    }

    @Operation(summary = "Lấy chi tiết 1 dịch vụ theo ID hoặc mã code (công khai)")
    @GetMapping("/api/v1/portal/services/{idOrCode}")
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> getPublicServiceDetail(
            @PathVariable String idOrCode) {
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.getServiceByIdOrCode(idOrCode)));
    }

    @Operation(summary = "Tải ảnh minh họa dịch vụ (công khai)")
    @GetMapping("/api/v1/portal/services/images/{filename:.+}")
    public ResponseEntity<Resource> getServiceImage(@PathVariable String filename) {
        Resource resource = serviceCatalogService.getImageResource(filename);
        MediaType mediaType = MediaType.APPLICATION_OCTET_STREAM;
        try {
            String probe = Files.probeContentType(resource.getFile().toPath());
            if (probe != null) {
                mediaType = MediaType.parseMediaType(probe);
            }
        } catch (IOException ignored) {
            String lower = filename.toLowerCase();
            if (lower.endsWith(".png")) mediaType = MediaType.IMAGE_PNG;
            else if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) mediaType = MediaType.IMAGE_JPEG;
            else if (lower.endsWith(".webp")) mediaType = MediaType.parseMediaType("image/webp");
            else if (lower.endsWith(".svg")) mediaType = MediaType.parseMediaType("image/svg+xml");
        }

        return ResponseEntity.ok()
                .contentType(mediaType)
                .cacheControl(CacheControl.maxAge(30, TimeUnit.DAYS).cachePublic())
                .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=\"" + filename + "\"")
                .body(resource);
    }

    // ─── ADMIN ENDPOINTS (quản lý trên Website Admin) ───

    @Operation(summary = "Lấy tất cả dịch vụ cho trang quản trị website")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_VIEW') or hasRole('SUPER_ADMIN')")
    @GetMapping("/api/v1/services/all")
    public ResponseEntity<ApiResponse<List<ServiceCatalogItemDto>>> getAllServicesAdmin() {
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.getAllServices()));
    }

    @Operation(summary = "Tạo mới dịch vụ (JSON)")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_CREATE') or hasRole('SUPER_ADMIN')")
    @PostMapping(value = "/api/v1/services", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> createServiceJson(
            @RequestBody @Valid UpsertServiceCatalogItemDto dto,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.created(serviceCatalogService.createService(dto, null, userId)));
    }

    @Operation(summary = "Tạo mới dịch vụ kèm ảnh minh họa (Multipart)")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_CREATE') or hasRole('SUPER_ADMIN')")
    @PostMapping(value = "/api/v1/services", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> createServiceMultipart(
            @RequestParam("title") String title,
            @RequestParam(value = "code", required = false) String code,
            @RequestParam(value = "subtitle", required = false) String subtitle,
            @RequestParam(value = "description", required = false) String description,
            @RequestParam(value = "highlightsJson", required = false) String highlightsJson,
            @RequestParam(value = "processingTime", required = false) String processingTime,
            @RequestParam(value = "iconKey", required = false) String iconKey,
            @RequestParam(value = "imageUrl", required = false) String imageUrl,
            @RequestParam(value = "primaryCtaLabel", required = false) String primaryCtaLabel,
            @RequestParam(value = "secondaryCtaLabel", required = false) String secondaryCtaLabel,
            @RequestParam(value = "displayOrder", required = false) Integer displayOrder,
            @RequestParam(value = "isActive", required = false) Boolean isActive,
            @RequestParam(value = "image", required = false) MultipartFile image,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UpsertServiceCatalogItemDto dto = UpsertServiceCatalogItemDto.builder()
                .code(code)
                .title(title)
                .subtitle(subtitle)
                .description(description)
                .highlightsJson(highlightsJson)
                .processingTime(processingTime)
                .iconKey(iconKey)
                .imageUrl(imageUrl)
                .primaryCtaLabel(primaryCtaLabel)
                .secondaryCtaLabel(secondaryCtaLabel)
                .displayOrder(displayOrder)
                .isActive(isActive)
                .build();
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.created(serviceCatalogService.createService(dto, image, userId)));
    }

    @Operation(summary = "Cập nhật chi tiết dịch vụ (JSON)")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_UPDATE') or hasRole('SUPER_ADMIN')")
    @PutMapping(value = "/api/v1/services/{id}", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> updateServiceJson(
            @PathVariable UUID id,
            @RequestBody @Valid UpsertServiceCatalogItemDto dto,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.updateService(id, dto, null, userId)));
    }

    @Operation(summary = "Cập nhật chi tiết dịch vụ kèm ảnh (Multipart)")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_UPDATE') or hasRole('SUPER_ADMIN')")
    @PutMapping(value = "/api/v1/services/{id}", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> updateServiceMultipart(
            @PathVariable UUID id,
            @RequestParam("title") String title,
            @RequestParam(value = "code", required = false) String code,
            @RequestParam(value = "subtitle", required = false) String subtitle,
            @RequestParam(value = "description", required = false) String description,
            @RequestParam(value = "highlightsJson", required = false) String highlightsJson,
            @RequestParam(value = "processingTime", required = false) String processingTime,
            @RequestParam(value = "iconKey", required = false) String iconKey,
            @RequestParam(value = "imageUrl", required = false) String imageUrl,
            @RequestParam(value = "primaryCtaLabel", required = false) String primaryCtaLabel,
            @RequestParam(value = "secondaryCtaLabel", required = false) String secondaryCtaLabel,
            @RequestParam(value = "displayOrder", required = false) Integer displayOrder,
            @RequestParam(value = "isActive", required = false) Boolean isActive,
            @RequestParam(value = "image", required = false) MultipartFile image,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UpsertServiceCatalogItemDto dto = UpsertServiceCatalogItemDto.builder()
                .code(code)
                .title(title)
                .subtitle(subtitle)
                .description(description)
                .highlightsJson(highlightsJson)
                .processingTime(processingTime)
                .iconKey(iconKey)
                .imageUrl(imageUrl)
                .primaryCtaLabel(primaryCtaLabel)
                .secondaryCtaLabel(secondaryCtaLabel)
                .displayOrder(displayOrder)
                .isActive(isActive)
                .build();
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.updateService(id, dto, image, userId)));
    }

    @Operation(summary = "Bật/tắt hiển thị dịch vụ")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_UPDATE') or hasRole('SUPER_ADMIN')")
    @PatchMapping("/api/v1/services/{id}/toggle")
    public ResponseEntity<ApiResponse<ServiceCatalogItemDto>> toggleService(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(serviceCatalogService.toggleActive(id, userId)));
    }

    @Operation(summary = "Xóa dịch vụ (soft delete)")
    @PreAuthorize("hasAuthority('SERVICE_CATALOG_DELETE') or hasRole('SUPER_ADMIN')")
    @DeleteMapping("/api/v1/services/{id}")
    public ResponseEntity<ApiResponse<Void>> deleteService(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        serviceCatalogService.deleteService(id, userId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa dịch vụ"));
    }
}
