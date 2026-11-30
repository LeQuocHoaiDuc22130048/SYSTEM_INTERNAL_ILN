package com.suachuabientan.system_internal.modules.repair.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.repair.dto.request.ReorderWorkflowStepsRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.SaveRepairWorkflowStepRequest;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairWorkflowStepResponse;
import com.suachuabientan.system_internal.modules.repair.service.RepairWorkflowService;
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
import java.util.UUID;

@Tag(name = "Repair Workflow", description = "Cấu hình quy trình sửa chữa thiết bị")
@RestController
@RequestMapping("/api/v1/repair-workflow")
@RequiredArgsConstructor
public class RepairWorkflowController {

    private final RepairWorkflowService workflowService;

    @Operation(summary = "Danh sách các bước quy trình sửa chữa")
    @GetMapping("/steps")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<List<RepairWorkflowStepResponse>>> listSteps(
            @RequestParam(defaultValue = "false") boolean includeInactive) {
        return ResponseEntity.ok(ApiResponse.success(workflowService.listSteps(includeInactive)));
    }

    @Operation(summary = "Thêm bước mới vào quy trình sửa chữa")
    @PostMapping("/steps")
    @PreAuthorize("hasAuthority('REPAIR_MANAGE') or hasAnyRole('SUPER_ADMIN', 'ADMIN', 'MANAGER')")
    public ResponseEntity<ApiResponse<RepairWorkflowStepResponse>> createStep(
            @Valid @RequestBody SaveRepairWorkflowStepRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                workflowService.createStep(request, userDetails != null ? userDetails.getUserId() : null)));
    }

    @Operation(summary = "Cập nhật thông tin bước trong quy trình sửa chữa")
    @PutMapping("/steps/{id}")
    @PreAuthorize("hasAuthority('REPAIR_MANAGE') or hasAnyRole('SUPER_ADMIN', 'ADMIN', 'MANAGER')")
    public ResponseEntity<ApiResponse<RepairWorkflowStepResponse>> updateStep(
            @PathVariable UUID id,
            @Valid @RequestBody SaveRepairWorkflowStepRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                workflowService.updateStep(id, request, userDetails != null ? userDetails.getUserId() : null),
                "Đã cập nhật bước quy trình sửa chữa"));
    }

    @Operation(summary = "Sắp xếp lại thứ tự các bước quy trình sửa chữa")
    @PutMapping("/steps/reorder")
    @PreAuthorize("hasAuthority('REPAIR_MANAGE') or hasAnyRole('SUPER_ADMIN', 'ADMIN', 'MANAGER')")
    public ResponseEntity<ApiResponse<List<RepairWorkflowStepResponse>>> reorderSteps(
            @Valid @RequestBody ReorderWorkflowStepsRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                workflowService.reorderSteps(request, userDetails != null ? userDetails.getUserId() : null),
                "Đã lưu thứ tự quy trình sửa chữa"));
    }

    @Operation(summary = "Xóa bước khỏi quy trình sửa chữa")
    @DeleteMapping("/steps/{id}")
    @PreAuthorize("hasAuthority('REPAIR_MANAGE') or hasAnyRole('SUPER_ADMIN', 'ADMIN', 'MANAGER')")
    public ResponseEntity<ApiResponse<Void>> deleteStep(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        workflowService.deleteStep(id, userDetails != null ? userDetails.getUserId() : null);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa bước quy trình sửa chữa"));
    }
}
