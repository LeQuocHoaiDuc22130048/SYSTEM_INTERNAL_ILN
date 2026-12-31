package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.auth.dto.request.ChangePasswordRequest;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerOrderDetailResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerOrderResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerResponse;
import com.suachuabientan.system_internal.modules.customer.service.CustomerPortalService;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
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
import com.suachuabientan.system_internal.modules.customer.dto.CustomerAccountProfileResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerWarrantyDeviceResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpdateCustomerAccountProfileRequest;
import org.springframework.http.MediaType;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;
import com.suachuabientan.system_internal.modules.customer.dto.CreateCustomerFeedbackRequest;
import com.suachuabientan.system_internal.modules.customer.dto.CreateCustomerRepairRequestDto;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerFeedbackResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerRepairRequestResponse;
import com.suachuabientan.system_internal.modules.customer.service.CustomerFeedbackService;
import com.suachuabientan.system_internal.modules.customer.service.CustomerRepairRequestService;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.CreateServiceRequestDto;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceRequestResponse;
import com.suachuabientan.system_internal.modules.servicecatalog.service.ServiceRequestService;
import org.springframework.beans.factory.annotation.Autowired;

@Tag(name = "Customer Portal", description = "Các API dành riêng cho khách hàng theo dõi đơn hàng")
@RestController
@RequestMapping("/api/v1/customer")
@RequiredArgsConstructor
public class CustomerPortalController {

    private final CustomerPortalService portalService;

    @Operation(summary = "Lấy thông tin tài khoản và avatar của khách hàng hiện tại")
    @GetMapping("/account-profile")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerAccountProfileResponse>> getAccountProfile(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(portalService.getAccountProfile(userDetails.getUserId())));
    }

    @Operation(summary = "Cập nhật thông tin cá nhân của tài khoản khách hàng")
    @PutMapping("/account-profile")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerAccountProfileResponse>> updateAccountProfile(
            @Valid @RequestBody UpdateCustomerAccountProfileRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                portalService.updateAccountProfile(userDetails.getUserId(), request),
                "Cập nhật thông tin thành công"
        ));
    }

    @Operation(summary = "Cập nhật ảnh đại diện (avatar) của khách hàng")
    @PostMapping(value = "/avatar", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerAccountProfileResponse>> updateAvatar(
            @RequestParam("file") MultipartFile file,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                portalService.updateAvatar(userDetails.getUserId(), file),
                "Cập nhật ảnh đại diện thành công"
        ));
    }

    @Operation(summary = "Lấy thông tin hồ sơ của khách hàng hiện tại")
    @GetMapping("/me")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerResponse>> getMyProfile(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(portalService.getMyProfile(userDetails.getUserId())));
    }

    @Operation(summary = "Lấy danh sách các đơn sửa chữa của khách hàng")
    @GetMapping("/orders")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerOrderResponse>>> getMyOrders(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) RepairStatus status,
            @PageableDefault(size = 20) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                portalService.getMyOrders(userDetails.getUserId(), keyword, status, pageable)
        ));
    }

    @Operation(summary = "Xem chi tiết một đơn sửa chữa của khách hàng")
    @GetMapping("/orders/{orderId}")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerOrderDetailResponse>> getMyOrderDetail(
            @PathVariable UUID orderId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                portalService.getMyOrderDetail(userDetails.getUserId(), orderId)
        ));
    }

    @Operation(summary = "Danh sách các máy/thiết bị còn thời hạn bảo hành của khách hàng")
    @GetMapping("/warranties")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<java.util.List<CustomerWarrantyDeviceResponse>>> getMyActiveWarranties(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                portalService.getMyActiveWarranties(userDetails.getUserId())
        ));
    }

    private final PortalSupportConfigService supportConfigService;
    private final CustomerFeedbackService feedbackService;
    private CustomerRepairRequestService repairRequestService;
    private ServiceRequestService serviceRequestService;

    @Autowired(required = false)
    public void setRepairRequestService(CustomerRepairRequestService repairRequestService) {
        this.repairRequestService = repairRequestService;
    }

    @Autowired(required = false)
    public void setServiceRequestService(ServiceRequestService serviceRequestService) {
        this.serviceRequestService = serviceRequestService;
    }

    @Operation(summary = "Khách hàng gửi yêu cầu đặt lịch dịch vụ")
    @PostMapping("/service-requests")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<ServiceRequestResponse>> createServiceRequest(
            @Valid @RequestBody CreateServiceRequestDto request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.success(
                serviceRequestService.createRequest(userDetails.getUserId(), request),
                "Đã gửi yêu cầu đặt dịch vụ thành công. Bộ phận kỹ thuật sẽ liên hệ xác nhận lịch sớm nhất."
        ));
    }

    @Operation(summary = "Khách hàng xem danh sách yêu cầu dịch vụ đã đặt")
    @GetMapping("/service-requests")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<ServiceRequestResponse>>> getMyServiceRequests(
            @PageableDefault(size = 20) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                serviceRequestService.getMyRequests(userDetails.getUserId(), pageable)
        ));
    }

    @Operation(summary = "Khách hàng hủy yêu cầu dịch vụ đang chờ tiếp nhận")
    @PostMapping("/service-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<ServiceRequestResponse>> cancelMyServiceRequest(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                serviceRequestService.cancelMyRequest(userDetails.getUserId(), id),
                "Đã hủy yêu cầu dịch vụ"
        ));
    }

    @Operation(summary = "Khách hàng gửi yêu cầu sửa chữa mới")
    @PostMapping("/repair-requests")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerRepairRequestResponse>> createRepairRequest(
            @Valid @RequestBody CreateCustomerRepairRequestDto request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.success(
                repairRequestService.createRequest(userDetails.getUserId(), request),
                "Đã gửi yêu cầu sửa chữa thành công. Quản lý sẽ xem xét và tiếp nhận sớm nhất."
        ));
    }

    @Operation(summary = "Khách hàng xem danh sách yêu cầu sửa chữa đã gửi")
    @GetMapping("/repair-requests")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerRepairRequestResponse>>> getMyRepairRequests(
            @PageableDefault(size = 20) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                repairRequestService.getMyRequests(userDetails.getUserId(), pageable)
        ));
    }

    @Operation(summary = "Khách hàng hủy yêu cầu sửa chữa đang chờ duyệt")
    @PostMapping("/repair-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerRepairRequestResponse>> cancelMyRepairRequest(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                repairRequestService.cancelMyRequest(userDetails.getUserId(), id),
                "Đã hủy yêu cầu sửa chữa"
        ));
    }

    @Operation(summary = "Khách hàng tải ảnh minh họa cho yêu cầu sửa chữa")
    @PostMapping(value = "/repair-requests/upload-image", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<java.util.Map<String, String>>> uploadRepairRequestImage(
            @RequestParam("file") MultipartFile file,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String imageUrl = portalService.uploadFeedbackImage(userDetails.getUserId(), file);
        return ResponseEntity.status(201).body(ApiResponse.created(java.util.Map.of("imageUrl", imageUrl)));
    }

    @Operation(summary = "Khách hàng gửi đánh giá hoặc khiếu nại bảo hành")
    @PostMapping("/feedbacks")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<CustomerFeedbackResponse>> createFeedback(
            @Valid @RequestBody CreateCustomerFeedbackRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                feedbackService.createFeedback(userDetails.getUserId(), request)
        ));
    }

    @Operation(summary = "Khách hàng xem lịch sử phản hồi đã gửi")
    @GetMapping("/feedbacks")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<CustomerFeedbackResponse>>> getMyFeedbacks(
            @PageableDefault(size = 20) Pageable pageable,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                feedbackService.getMyFeedbacks(userDetails.getUserId(), pageable)
        ));
    }

    @Operation(summary = "Xem thông tin kênh hỗ trợ kỹ thuật (Hotline, Zalo)")
    @GetMapping("/support-info")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse>> getSupportInfo() {
        return ResponseEntity.ok(ApiResponse.success(supportConfigService.getSupportConfig()));
    }

    @Operation(summary = "Khách hàng tải ảnh minh họa cho đánh giá hoặc khiếu nại bảo hành")
    @PostMapping(value = "/feedbacks/upload-image", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<java.util.Map<String, String>>> uploadFeedbackImage(
            @RequestParam("file") MultipartFile file,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String imageUrl = portalService.uploadFeedbackImage(userDetails.getUserId(), file);
        return ResponseEntity.status(201).body(ApiResponse.created(java.util.Map.of("imageUrl", imageUrl)));
    }

    @Operation(summary = "Khách hàng đổi mật khẩu tài khoản của mình")
    @PostMapping("/change-password")
    @PreAuthorize("hasAuthority('CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> changePassword(
            @Valid @RequestBody ChangePasswordRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        portalService.changePassword(userDetails.getUserId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Đổi mật khẩu thành công"));
    }
}

