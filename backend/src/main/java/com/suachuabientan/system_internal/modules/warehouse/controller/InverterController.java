package com.suachuabientan.system_internal.modules.warehouse.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.*;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterBatchCreateResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterCheckoutResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterItemResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterTransferRequestResponse;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterTransferStatus;
import com.suachuabientan.system_internal.modules.warehouse.service.InverterService;
import com.suachuabientan.system_internal.modules.warehouse.service.InverterTransferService;
import com.suachuabientan.system_internal.security.authorization.RoleExpressions;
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
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@Tag(name = "Warehouse Inverters", description = "Kho biến tần và quy trình duyệt chuyển biến tần từ đơn sửa chữa qua kho")
@RestController
@RequestMapping("/api/v1/inverters")
@RequiredArgsConstructor
public class InverterController {

    private final InverterService inverterService;
    private final InverterTransferService inverterTransferService;

    // ── Kho Biến Tần CRUD ─────────────────────────────────────────

    @Operation(summary = "Thêm biến tần vào kho (1 hoặc nhiều chiếc, mỗi chiếc có 1 mã QR riêng)")
    @PostMapping
    @PreAuthorize("hasAuthority('BOARD_CREATE') or hasAuthority('WAREHOUSE_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterBatchCreateResponse>> create(
            @Valid @RequestBody CreateInverterRequest request,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                inverterService.create(request, extractUserId(userDetails))
        ));
    }

    @Operation(summary = "Danh sách biến tần trong kho")
    @GetMapping
    @PreAuthorize(RoleExpressions.WAREHOUSE_VIEW)
    public ResponseEntity<ApiResponse<Page<InverterItemResponse>>> getAll(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) InverterStatus status,
            @RequestParam(required = false) InverterCondition conditionStatus,
            @RequestParam(required = false) String brand,
            @RequestParam(required = false) String location,
            @PageableDefault(size = 50) Pageable pageable
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterService.getAll(keyword, status, conditionStatus, brand, location, pageable)
        ));
    }

    @Operation(summary = "Chi tiết biến tần trong kho")
    @GetMapping("/{id}")
    @PreAuthorize(RoleExpressions.WAREHOUSE_VIEW)
    public ResponseEntity<ApiResponse<InverterItemResponse>> getById(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(inverterService.getById(id)));
    }

    @Operation(summary = "Quét mã QR biến tần trong kho (mã QR, S/N hoặc ID)")
    @GetMapping("/scan/{qrCode}")
    @PreAuthorize(RoleExpressions.WAREHOUSE_VIEW)
    public ResponseEntity<ApiResponse<InverterItemResponse>> scanQr(@PathVariable String qrCode) {
        return ResponseEntity.ok(ApiResponse.success(inverterService.scanQr(qrCode)));
    }

    @Operation(summary = "Cập nhật thông tin biến tần trong kho")
    @RequestMapping(value = "/{id}", method = {RequestMethod.PUT, RequestMethod.PATCH})
    @PreAuthorize("hasAuthority('BOARD_UPDATE') or hasAuthority('WAREHOUSE_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterItemResponse>> update(
            @PathVariable UUID id,
            @Valid @RequestBody UpdateInverterRequest request,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterService.update(id, request, extractUserId(userDetails))
        ));
    }

    @Operation(summary = "Xóa biến tần khỏi kho")
    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('BOARD_DELETE') or hasAuthority('WAREHOUSE_DELETE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> delete(
            @PathVariable UUID id,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        inverterService.delete(id, extractUserId(userDetails));
        return ResponseEntity.ok(ApiResponse.success(null, "Xóa biến tần thành công"));
    }

    @Operation(summary = "Xuất / mượn biến tần khỏi kho")
    @PostMapping("/{id}/checkout")
    @PreAuthorize("hasAuthority('BOARD_CHECKOUT') or hasAuthority('WAREHOUSE_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterCheckoutResponse>> checkout(
            @PathVariable UUID id,
            @RequestBody(required = false) InverterCheckoutRequest request,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        InverterCheckoutRequest req = request != null
                ? request
                : new InverterCheckoutRequest(null, null, null, null);
        return ResponseEntity.ok(ApiResponse.success(
                inverterService.checkout(id, req, extractUserId(userDetails)),
                "Xuất biến tần thành công"
        ));
    }

    @Operation(summary = "Trả biến tần về kho")
    @PatchMapping("/{id}/return")
    @PreAuthorize("hasAuthority('BOARD_RETURN') or hasAuthority('WAREHOUSE_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterCheckoutResponse>> returnInverter(
            @PathVariable UUID id,
            @RequestBody(required = false) InverterReturnRequest request,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        boolean isManager = userDetails instanceof CustomUserDetails custom && custom.isManagerOrAbove();
        InverterReturnRequest req = request != null
                ? request
                : new InverterReturnRequest(null, null, null, null, null);
        return ResponseEntity.ok(ApiResponse.success(
                inverterService.returnInverter(id, extractUserId(userDetails), isManager, req),
                "Trả biến tần về kho thành công"
        ));
    }

    @Operation(summary = "Lịch sử xuất / trả biến tần")
    @GetMapping("/{id}/history")
    @PreAuthorize(RoleExpressions.WAREHOUSE_VIEW)
    public ResponseEntity<ApiResponse<Page<InverterCheckoutResponse>>> getHistory(
            @PathVariable UUID id,
            @PageableDefault(size = 20) Pageable pageable
    ) {
        return ResponseEntity.ok(ApiResponse.success(inverterService.getHistory(id, pageable)));
    }

    // ── Yêu Cầu Chuyển Biến Tần Từ Đơn Sửa Chữa Qua Kho ──────────

    @Operation(summary = "Nhân viên tạo yêu cầu chuyển biến tần từ đơn sửa chữa qua kho (gửi thông báo Admin duyệt)")
    @PostMapping("/transfer-requests")
    @PreAuthorize("hasAnyAuthority('REPAIR_VIEW', 'REPAIR_UPDATE', 'REPAIR_STATUS_UPDATE', 'WAREHOUSE_MANAGE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterTransferRequestResponse>> createTransferRequest(
            @Valid @RequestBody CreateInverterTransferRequest request,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        InverterTransferRequestResponse created = inverterTransferService.createRequest(
                request, extractUserId(userDetails)
        );
        return ResponseEntity.status(201).body(ApiResponse.created(created));
    }

    @Operation(summary = "Danh sách yêu cầu chuyển biến tần qua kho")
    @GetMapping("/transfer-requests")
    @PreAuthorize("hasAnyAuthority('WAREHOUSE_VIEW', 'REPAIR_VIEW') or hasAnyRole('ADMIN', 'SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<InverterTransferRequestResponse>>> listTransferRequests(
            @RequestParam(required = false) InverterTransferStatus status,
            @PageableDefault(size = 50) Pageable pageable
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterTransferService.listRequests(status, pageable)
        ));
    }

    @Operation(summary = "Số lượng yêu cầu chuyển kho đang chờ Admin duyệt")
    @GetMapping("/transfer-requests/pending-count")
    @PreAuthorize("hasAnyAuthority('WAREHOUSE_VIEW', 'REPAIR_VIEW') or hasAnyRole('ADMIN', 'SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Map<String, Long>>> getPendingTransferCount() {
        return ResponseEntity.ok(ApiResponse.success(
                Map.of("pendingCount", inverterTransferService.countPending())
        ));
    }

    @Operation(summary = "Xem yêu cầu chuyển kho gần nhất của một đơn sửa chữa")
    @GetMapping("/transfer-requests/by-order/{repairOrderId}")
    @PreAuthorize("hasAnyAuthority('REPAIR_VIEW', 'WAREHOUSE_VIEW') or hasAnyRole('ADMIN', 'SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<InverterTransferRequestResponse>> getLatestTransferByOrder(
            @PathVariable UUID repairOrderId
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterTransferService.getLatestByOrderId(repairOrderId)
        ));
    }

    @Operation(summary = "Admin chấp nhận yêu cầu chuyển biến tần vào kho")
    @PostMapping("/transfer-requests/{id}/approve")
    @PreAuthorize(RoleExpressions.ADMIN_OR_ABOVE)
    public ResponseEntity<ApiResponse<InverterTransferRequestResponse>> approveTransferRequest(
            @PathVariable UUID id,
            @RequestBody(required = false) ReviewInverterTransferRequest review,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterTransferService.approve(id, review, extractUserId(userDetails)),
                "Đã chấp nhận chuyển biến tần vào Kho Biến Tần"
        ));
    }

    @Operation(summary = "Admin từ chối yêu cầu chuyển biến tần vào kho")
    @PostMapping("/transfer-requests/{id}/reject")
    @PreAuthorize(RoleExpressions.ADMIN_OR_ABOVE)
    public ResponseEntity<ApiResponse<InverterTransferRequestResponse>> rejectTransferRequest(
            @PathVariable UUID id,
            @RequestBody(required = false) ReviewInverterTransferRequest review,
            @AuthenticationPrincipal UserDetails userDetails
    ) {
        return ResponseEntity.ok(ApiResponse.success(
                inverterTransferService.reject(id, review, extractUserId(userDetails)),
                "Đã từ chối yêu cầu chuyển kho"
        ));
    }

    private UUID extractUserId(UserDetails userDetails) {
        if (userDetails instanceof CustomUserDetails customUserDetails) {
            return customUserDetails.getUserId();
        }
        throw new BusinessException("Người dùng chưa được xác thực hợp lệ", 401);
    }
}
