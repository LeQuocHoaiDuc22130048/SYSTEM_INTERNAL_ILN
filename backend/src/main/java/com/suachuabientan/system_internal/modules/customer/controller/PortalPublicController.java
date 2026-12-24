package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerOrderDetailResponse;
import com.suachuabientan.system_internal.modules.customer.dto.PortalTrackRequest;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.dto.PublicInverterLookupResponse;
import com.suachuabientan.system_internal.modules.customer.service.CustomerPortalService;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairWorkflowStepResponse;
import com.suachuabientan.system_internal.modules.repair.service.RepairWorkflowService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.nio.file.Files;
import java.util.List;
import java.util.concurrent.TimeUnit;

@Tag(name = "Portal Public", description = "Cổng tra cứu công khai cho khách hàng")
@RestController
@RequestMapping("/api/v1/portal")
@RequiredArgsConstructor
public class PortalPublicController {

    private final CustomerPortalService portalService;
    private final PortalSupportConfigService supportConfigService;
    private final RepairWorkflowService repairWorkflowService;

    @Operation(summary = "Tra cứu nhanh tiến độ đơn hàng bằng mã đơn và số điện thoại")
    @PostMapping("/track")
    public ResponseEntity<ApiResponse<CustomerOrderDetailResponse>> trackOrder(
            @Valid @RequestBody PortalTrackRequest request) {
        return ResponseEntity.ok(ApiResponse.success(portalService.trackOrder(request)));
    }

    @Operation(summary = "Tra cứu toàn bộ thông tin biến tần công khai bằng số S/N (khi khách hàng quét mã QR)")
    @GetMapping("/inverter/{serialNumber}")
    public ResponseEntity<ApiResponse<PublicInverterLookupResponse>> lookupInverterBySerial(
            @PathVariable String serialNumber) {
        return ResponseEntity.ok(ApiResponse.success(portalService.lookupInverterBySerial(serialNumber)));
    }

    @Operation(summary = "Lấy thông tin kênh hỗ trợ (Hotline, Zalo, giờ làm việc, Giới thiệu về chúng tôi)")
    @GetMapping("/support-info")
    public ResponseEntity<ApiResponse<PortalSupportConfigResponse>> getSupportInfo() {
        return ResponseEntity.ok(ApiResponse.success(supportConfigService.getSupportConfig()));
    }

    @Operation(summary = "Tải ảnh bìa mục Giới thiệu về chúng tôi (công khai)")
    @GetMapping("/about-images/{filename:.+}")
    public ResponseEntity<Resource> getAboutImage(@PathVariable String filename) {
        Resource resource = supportConfigService.getAboutImageResource(filename);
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

    @Operation(summary = "Lấy quy trình sửa chữa đang áp dụng")
    @GetMapping("/repair-workflow/steps")
    public ResponseEntity<ApiResponse<List<RepairWorkflowStepResponse>>> getWorkflowSteps() {
        return ResponseEntity.ok(ApiResponse.success(repairWorkflowService.listSteps(false)));
    }
}
