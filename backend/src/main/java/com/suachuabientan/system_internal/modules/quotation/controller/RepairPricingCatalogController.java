package com.suachuabientan.system_internal.modules.quotation.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.modules.quotation.dto.*;
import com.suachuabientan.system_internal.modules.quotation.service.RepairPricingCatalogService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@Tag(name = "Repair Pricing Catalog", description = "Thiết lập bảng giá lỗi kỹ thuật, linh kiện và gói bảo hành sửa chữa")
@RestController
@RequestMapping("/api/v1/repair-pricing")
@RequiredArgsConstructor
public class RepairPricingCatalogController {

    private final RepairPricingCatalogService pricingService;
    private final PortalSupportConfigService portalSupportConfigService;

    @Operation(summary = "Danh sách bảng giá lỗi kỹ thuật & hạng mục sửa chữa")
    @GetMapping("/catalog")
    @PreAuthorize("hasAnyAuthority('REPAIR_VIEW', 'REPAIR_QUOTATION_MANAGE', 'REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<RepairServiceCatalogResponse>>> listCatalog(
            @RequestParam(defaultValue = "false") boolean includeInactive) {
        return ResponseEntity.ok(ApiResponse.success(pricingService.listCatalog(includeInactive)));
    }

    @Operation(summary = "Thêm mới lỗi kỹ thuật / hạng mục vào bảng giá chuẩn")
    @PostMapping("/catalog")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RepairServiceCatalogResponse>> createCatalogItem(
            @Valid @RequestBody RepairServiceCatalogRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                pricingService.createCatalogItem(request, userDetails != null ? userDetails.getUserId() : null)));
    }

    @Operation(summary = "Cập nhật đơn giá / thông tin hạng mục trong bảng giá chuẩn")
    @PutMapping("/catalog/{id}")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RepairServiceCatalogResponse>> updateCatalogItem(
            @PathVariable UUID id,
            @Valid @RequestBody RepairServiceCatalogRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                pricingService.updateCatalogItem(id, request, userDetails != null ? userDetails.getUserId() : null),
                "Đã cập nhật hạng mục bảng giá"));
    }

    @Operation(summary = "Xóa hạng mục khỏi bảng giá chuẩn")
    @DeleteMapping("/catalog/{id}")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteCatalogItem(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        pricingService.deleteCatalogItem(id, userDetails != null ? userDetails.getUserId() : null);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa hạng mục bảng giá"));
    }

    @Operation(summary = "Danh sách cấu hình các gói bảo hành")
    @GetMapping("/warranty-packages")
    @PreAuthorize("hasAnyAuthority('REPAIR_VIEW', 'REPAIR_QUOTATION_MANAGE', 'REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<RepairWarrantyPackageResponse>>> listWarrantyPackages(
            @RequestParam(defaultValue = "false") boolean includeInactive) {
        return ResponseEntity.ok(ApiResponse.success(pricingService.listWarrantyPackages(includeInactive)));
    }

    @Operation(summary = "Thêm mới gói bảo hành")
    @PostMapping("/warranty-packages")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RepairWarrantyPackageResponse>> createWarrantyPackage(
            @Valid @RequestBody RepairWarrantyPackageRequest request) {
        return ResponseEntity.status(201).body(ApiResponse.created(pricingService.createWarrantyPackage(request)));
    }

    @Operation(summary = "Cập nhật phí / thời hạn gói bảo hành")
    @PutMapping("/warranty-packages/{id}")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RepairWarrantyPackageResponse>> updateWarrantyPackage(
            @PathVariable UUID id,
            @Valid @RequestBody RepairWarrantyPackageRequest request) {
        return ResponseEntity.ok(ApiResponse.success(
                pricingService.updateWarrantyPackage(id, request), "Đã cập nhật gói bảo hành"));
    }

    @Operation(summary = "Xóa gói bảo hành")
    @DeleteMapping("/warranty-packages/{id}")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteWarrantyPackage(@PathVariable UUID id) {
        pricingService.deleteWarrantyPackage(id);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa gói bảo hành"));
    }

    @Operation(summary = "Lấy chính sách & điều khoản bảo hành chung của xưởng")
    @GetMapping("/warranty-policy")
    @PreAuthorize("hasAnyAuthority('REPAIR_VIEW', 'REPAIR_QUOTATION_MANAGE', 'REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Map<String, String>>> getWarrantyPolicy() {
        String policy = portalSupportConfigService.getSupportConfig().getWarrantyPolicy();
        return ResponseEntity.ok(ApiResponse.success(Map.of("warrantyPolicy", policy != null ? policy : "")));
    }

    @Operation(summary = "Cập nhật chính sách & điều khoản bảo hành chung của xưởng")
    @PutMapping("/warranty-policy")
    @PreAuthorize("hasAuthority('REPAIR_PRICING_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Map<String, String>>> updateWarrantyPolicy(
            @RequestBody Map<String, String> body,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String updated = portalSupportConfigService.updateWarrantyPolicy(
                body != null ? body.get("warrantyPolicy") : "",
                userDetails != null ? userDetails.getUserId() : null
        );
        return ResponseEntity.ok(ApiResponse.success(
                Map.of("warrantyPolicy", updated),
                "Đã lưu chính sách bảo hành thành công"
        ));
    }
}
