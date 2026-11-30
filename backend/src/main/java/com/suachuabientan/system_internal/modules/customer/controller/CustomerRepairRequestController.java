package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerRepairRequestResponse;
import com.suachuabientan.system_internal.modules.customer.dto.ReviewCustomerRepairRequestDto;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerRepairRequestStatus;
import com.suachuabientan.system_internal.modules.customer.service.CustomerRepairRequestService;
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

@Tag(name = "Customer Repair Requests Management", description = "Quản lý và duyệt yêu cầu sửa chữa mới từ khách hàng")
@RestController
@RequestMapping("/api/v1/customers/repair-requests")
@RequiredArgsConstructor
public class CustomerRepairRequestController {

    private final CustomerRepairRequestService requestService;

    @Operation(summary = "Danh sách yêu cầu sửa chữa mới từ khách hàng")
    @GetMapping
    @PreAuthorize("hasAnyAuthority('CUSTOMER_VIEW', 'REPAIR_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerRepairRequestResponse>>> search(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) CustomerRepairRequestStatus status,
            @RequestParam(required = false) String priority,
            @RequestParam(required = false) UUID customerId,
            @PageableDefault(size = 50) Pageable pageable) {
        return ResponseEntity.ok(ApiResponse.success(
                requestService.searchRequests(keyword, status, priority, customerId, pageable)
        ));
    }

    @Operation(summary = "Thống kê số lượng yêu cầu sửa chữa theo trạng thái")
    @GetMapping("/summary")
    @PreAuthorize("hasAnyAuthority('CUSTOMER_VIEW', 'REPAIR_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Map<String, Long>>> getSummary() {
        return ResponseEntity.ok(ApiResponse.success(requestService.getSummary()));
    }

    @Operation(summary = "Chi tiết một yêu cầu sửa chữa từ khách hàng")
    @GetMapping("/{id}")
    @PreAuthorize("hasAnyAuthority('CUSTOMER_VIEW', 'REPAIR_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerRepairRequestResponse>> getById(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(requestService.getById(id)));
    }

    @Operation(summary = "Duyệt (tạo đơn sửa chữa) hoặc từ chối yêu cầu sửa chữa của khách hàng")
    @PostMapping("/{id}/review")
    @PreAuthorize("hasAnyRole('SUPER_ADMIN', 'ADMIN', 'MANAGER') or hasAuthority('CUSTOMER_MANAGE')")
    public ResponseEntity<ApiResponse<CustomerRepairRequestResponse>> review(
            @PathVariable UUID id,
            @Valid @RequestBody ReviewCustomerRepairRequestDto request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        CustomerRepairRequestResponse reviewed = requestService.reviewRequest(id, request, userDetails);
        String msg = Boolean.TRUE.equals(request.approved())
                ? "Đã duyệt yêu cầu và tạo đơn sửa chữa " + reviewed.linkedOrderCode()
                : "Đã từ chối yêu cầu sửa chữa";
        return ResponseEntity.ok(ApiResponse.success(reviewed, msg));
    }
}
