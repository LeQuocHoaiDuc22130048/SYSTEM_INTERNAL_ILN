package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.customer.dto.*;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerType;
import com.suachuabientan.system_internal.modules.customer.service.CustomerMergeService;
import com.suachuabientan.system_internal.modules.customer.service.CustomerService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import java.util.UUID;

@Tag(name = "Customers", description = "Hồ sơ khách hàng")
@RestController
@RequestMapping("/api/v1/customers")
@RequiredArgsConstructor
public class CustomerController {
    private final CustomerService service;

    private CustomerMergeService customerMergeService;

    @Autowired(required = false)
    public void setCustomerMergeService(CustomerMergeService customerMergeService) {
        this.customerMergeService = customerMergeService;
    }

    @GetMapping
    @PreAuthorize("hasAuthority('CUSTOMER_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerResponse>>> getAll(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Boolean active,
            @RequestParam(required = false) CustomerType type,
            @PageableDefault(size = 20) Pageable pageable) {
        return ResponseEntity.ok(ApiResponse.success(service.getAll(keyword, active, type, pageable)));
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('CUSTOMER_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerResponse>> getById(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(service.getById(id)));
    }

    @PostMapping
    @PreAuthorize("hasAuthority('CUSTOMER_CREATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerResponse>> create(@Valid @RequestBody CustomerRequest request) {
        return ResponseEntity.status(201).body(ApiResponse.created(service.create(request)));
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('CUSTOMER_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerResponse>> update(@PathVariable UUID id,
            @Valid @RequestBody CustomerRequest request) {
        return ResponseEntity.ok(ApiResponse.success(service.update(id, request)));
    }

    @PatchMapping("/{id}/status")
    @PreAuthorize("hasAuthority('CUSTOMER_STATUS_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerResponse>> setActive(@PathVariable UUID id,
            @Valid @RequestBody CustomerStatusRequest request) {
        return ResponseEntity.ok(ApiResponse.success(service.setActive(id, request.active())));
    }

    @Operation(summary = "Gộp hồ sơ khách hàng trùng vào hồ sơ đích này")
    @PostMapping("/{id}/merge")
    @PreAuthorize("hasAnyAuthority('CUSTOMER_UPDATE', 'CUSTOMER_ACCOUNT_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerMergeResponse>> merge(
            @PathVariable UUID id,
            @Valid @RequestBody MergeCustomerRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                customerMergeService.mergeCustomers(id, request.sourceCustomerId(), userDetails.getUserId()),
                "Đã gộp hồ sơ khách hàng thành công"
        ));
    }
}
