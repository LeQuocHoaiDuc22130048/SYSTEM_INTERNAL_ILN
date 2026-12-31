package com.suachuabientan.system_internal.modules.servicecatalog.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceRequestResponse;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.UpdateServiceRequestStatusDto;
import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;
import com.suachuabientan.system_internal.modules.servicecatalog.service.ServiceRequestService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@Tag(name = "Service Requests Management", description = "Quản lý yêu cầu đặt lịch dịch vụ tách biệt khỏi đơn sửa chữa")
@RestController
@RequestMapping("/api/v1/service-requests")
@RequiredArgsConstructor
public class ServiceRequestController {

    private final ServiceRequestService serviceRequestService;

    @Operation(summary = "Danh sách yêu cầu đặt lịch dịch vụ từ khách hàng")
    @GetMapping
    @PreAuthorize("hasAnyAuthority('SERVICE_CATALOG_VIEW', 'CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<ServiceRequestResponse>>> search(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) ServiceRequestStatus status,
            @RequestParam(required = false) String serviceCode,
            @RequestParam(required = false) String priority,
            @RequestParam(required = false) UUID customerId,
            @PageableDefault(size = 50) Pageable pageable) {
        return ResponseEntity.ok(ApiResponse.success(
                serviceRequestService.searchRequests(keyword, status, serviceCode, priority, customerId, pageable)
        ));
    }

    @Operation(summary = "Thống kê số lượng yêu cầu dịch vụ theo trạng thái")
    @GetMapping("/summary")
    @PreAuthorize("hasAnyAuthority('SERVICE_CATALOG_VIEW', 'CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Map<String, Long>>> getSummary() {
        return ResponseEntity.ok(ApiResponse.success(serviceRequestService.getSummary()));
    }

    @Operation(summary = "Chi tiết một yêu cầu đặt lịch dịch vụ")
    @GetMapping("/{id}")
    @PreAuthorize("hasAnyAuthority('SERVICE_CATALOG_VIEW', 'CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<ServiceRequestResponse>> getById(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(serviceRequestService.getById(id)));
    }

    @Operation(summary = "Cập nhật trạng thái xử lý yêu cầu đặt lịch dịch vụ")
    @PatchMapping("/{id}/status")
    @PreAuthorize("hasAnyAuthority('SERVICE_CATALOG_UPDATE', 'CUSTOMER_REQUEST_REVIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<ServiceRequestResponse>> updateStatus(
            @PathVariable UUID id,
            @Valid @RequestBody UpdateServiceRequestStatusDto request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        ServiceRequestResponse updated = serviceRequestService.updateStatus(id, request, userDetails);
        return ResponseEntity.ok(ApiResponse.success(
                updated,
                "Đã cập nhật trạng thái yêu cầu dịch vụ " + updated.requestCode()
        ));
    }
}
