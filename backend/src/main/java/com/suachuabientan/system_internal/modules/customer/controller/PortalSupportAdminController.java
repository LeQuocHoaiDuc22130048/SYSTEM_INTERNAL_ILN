package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpdateAboutUsRequest;
import com.suachuabientan.system_internal.modules.customer.dto.UpdatePortalSupportConfigRequest;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@Tag(name = "Portal Support Config Admin", description = "Quản lý kênh hỗ trợ & thông tin giới thiệu Cổng Khách Hàng")
@RestController
@RequestMapping("/api/v1/admin/portal-config")
@RequiredArgsConstructor
public class PortalSupportAdminController {

    private final PortalSupportConfigService service;

    @Operation(summary = "Lấy cấu hình kênh hỗ trợ Hotline, Zalo hiện tại")
    @GetMapping
    @PreAuthorize("hasAuthority('CUSTOMER_ACCOUNT_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> getSupportConfig() {
        return ResponseEntity.ok(ApiResponse.success(service.getSupportConfig()));
    }

    @Operation(summary = "Cập nhật cấu hình kênh hỗ trợ Hotline, Zalo cho Cổng Khách Hàng")
    @PutMapping
    @PreAuthorize("hasAuthority('CUSTOMER_ACCOUNT_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> updateSupportConfig(
            @Valid @RequestBody UpdatePortalSupportConfigRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                service.updateSupportConfig(request, userDetails != null ? userDetails.getUserId() : null)
        ));
    }

    @Operation(summary = "Lấy thông tin mục Giới thiệu về chúng tôi")
    @GetMapping("/about")
    @PreAuthorize("hasAnyAuthority('CUSTOMER_ACCOUNT_MANAGE', 'SERVICE_CATALOG_VIEW', 'BANNER_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> getAboutUsConfig() {
        return ResponseEntity.ok(ApiResponse.success(service.getSupportConfig()));
    }

    @Operation(summary = "Cập nhật thông tin mục Giới thiệu về chúng tôi (JSON)")
    @PutMapping(value = "/about", consumes = MediaType.APPLICATION_JSON_VALUE)
    @PreAuthorize("hasAnyAuthority('CUSTOMER_ACCOUNT_MANAGE', 'SERVICE_CATALOG_UPDATE', 'BANNER_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> updateAboutUsJson(
            @Valid @RequestBody UpdateAboutUsRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                service.updateAboutUs(request, null, userDetails != null ? userDetails.getUserId() : null)
        ));
    }

    @Operation(summary = "Cập nhật thông tin mục Giới thiệu về chúng tôi kèm ảnh bìa (Multipart)")
    @PutMapping(value = "/about", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAnyAuthority('CUSTOMER_ACCOUNT_MANAGE', 'SERVICE_CATALOG_UPDATE', 'BANNER_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> updateAboutUsMultipart(
            @Valid @RequestPart("data") UpdateAboutUsRequest request,
            @RequestPart(value = "image", required = false) MultipartFile image,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                service.updateAboutUs(request, image, userDetails != null ? userDetails.getUserId() : null)
        ));
    }
}
