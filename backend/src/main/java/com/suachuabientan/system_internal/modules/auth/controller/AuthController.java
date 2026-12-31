package com.suachuabientan.system_internal.modules.auth.controller;


import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.auth.dto.request.AdminResetPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.BulkUpdateUserPermissionsRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.ChangePasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.DeleteAccountRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.ForgotPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.GoogleLoginRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.LinkGoogleAccountRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.LoginRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.RefreshTokenRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.RegisterRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.RequestPasswordResetOtpRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.SetPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.UpdateRolePermissionsRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.UpdateUserRoleRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.UpdateUserStatusRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.UpdateUserPermissionsRequest;
import com.suachuabientan.system_internal.modules.auth.dto.response.BulkUpdateUserPermissionsResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.RolePermissionMatrixResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.UserPermissionDetailResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.LoginResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse;
import com.suachuabientan.system_internal.modules.auth.service.AuthService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@Tag(name = "Auth", description = "Xác thực và quản lý tài khoản")
@RestController
@RequestMapping("/api/v1/auth")
@RequiredArgsConstructor
public class AuthController {
    private final AuthService authService;

    @GetMapping("/me")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<LoginResponse.UserInfo>> getMe(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(authService.getCurrentUser(userDetails.getUserId())));
    }

    // ── Public endpoints ──────────────────────────────────────────────────

    @Operation(summary = "Đăng ký tài khoản khách hàng mới — kích hoạt ngay (ACTIVE)")
    @PostMapping("/register")
    public ResponseEntity<ApiResponse<UserResponse>> register(
            @Valid @RequestBody RegisterRequest request) {
        return ResponseEntity.status(201)
                .body(ApiResponse.created(authService.register(request)));
    }

    @Operation(summary = "Đăng nhập — trả access token + refresh token")
    @PostMapping("/login")
    public ResponseEntity<ApiResponse<LoginResponse>> login(
            @Valid @RequestBody LoginRequest request) {
        return ResponseEntity.ok(ApiResponse.success(authService.login(request)));
    }

    @Operation(summary = "Đăng nhập / Tự động tạo tài khoản khách hàng bằng Google ID Token")
    @PostMapping("/google")
    public ResponseEntity<ApiResponse<LoginResponse>> loginWithGoogle(
            @Valid @RequestBody GoogleLoginRequest request) {
        return ResponseEntity.ok(ApiResponse.success(authService.loginWithGoogle(request)));
    }

    @Operation(summary = "Liên kết tài khoản Google vào tài khoản khách hàng hiện tại")
    @PostMapping("/google/link")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<LoginResponse.UserInfo>> linkGoogleAccount(
            @Valid @RequestBody LinkGoogleAccountRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.linkGoogleAccount(userDetails.getUserId(), request),
                "Liên kết tài khoản Google thành công"
        ));
    }

    @Operation(summary = "Thiết lập mật khẩu cho tài khoản đăng nhập Google chưa có mật khẩu")
    @PostMapping("/set-password")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<Void>> setPassword(
            @Valid @RequestBody SetPasswordRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.setPassword(userDetails.getUserId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Thiết lập mật khẩu thành công"));
    }

    @Operation(summary = "Làm mới access token bằng refresh token")
    @PostMapping("/refresh")
    public ResponseEntity<ApiResponse<LoginResponse>> refresh(
            @Valid @RequestBody RefreshTokenRequest request) {
        return ResponseEntity.ok(ApiResponse.success(authService.refreshToken(request)));
    }

    @Operation(summary = "Gửi mã OTP đặt lại mật khẩu qua thông báo đẩy của thiết bị")
    @PostMapping("/forgot-password/otp")
    public ResponseEntity<ApiResponse<Void>> requestForgotPasswordOtp(
            @Valid @RequestBody RequestPasswordResetOtpRequest request) {
        authService.requestPasswordResetOtp(request);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã gửi mã OTP"));
    }

    @Operation(summary = "Đặt lại mật khẩu sau khi xác minh OTP")
    @PostMapping("/forgot-password")
    public ResponseEntity<ApiResponse<Void>> forgotPassword(
            @Valid @RequestBody ForgotPasswordRequest request) {
        authService.forgotPassword(request);
        return ResponseEntity.ok(ApiResponse.success(null, "Đặt lại mật khẩu thành công"));
    }

    @Operation(summary = "Đăng xuất thiết bị hiện tại — revoke refresh token")
    @PostMapping("/logout")
    public ResponseEntity<ApiResponse<Void>> logout(
            @Valid @RequestBody RefreshTokenRequest request) {
        authService.logout(request.refreshToken());
        return ResponseEntity.ok(ApiResponse.success(null, "Đăng xuất thành công"));
    }

    @Operation(summary = "Đăng xuất tất cả thiết bị")
    @PostMapping("/logout-all")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<Void>> logoutAll(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.logoutAllDevices(userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(null, "Đã đăng xuất tất cả thiết bị"));
    }

    @Operation(summary = "Đổi mật khẩu tài khoản hiện tại")
    @PostMapping("/change-password")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<Void>> changePassword(
            @Valid @RequestBody ChangePasswordRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.changePassword(userDetails.getUserId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Đổi mật khẩu thành công"));
    }

    @Operation(summary = "Người dùng tự xóa hoặc vô hiệu hóa tài khoản của mình")
    @DeleteMapping("/me")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<Void>> deleteMyAccount(
            @Valid @RequestBody DeleteAccountRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.deleteMyAccount(userDetails.getUserId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Tài khoản của bạn đã được xóa và vô hiệu hóa thành công"));
    }

    @Operation(summary = "Người dùng tự xóa hoặc vô hiệu hóa tài khoản của mình (POST alias)")
    @PostMapping("/delete-account")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ApiResponse<Void>> deleteMyAccountPost(
            @Valid @RequestBody DeleteAccountRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.deleteMyAccount(userDetails.getUserId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Tài khoản của bạn đã được xóa và vô hiệu hóa thành công"));
    }

    @Operation(summary = "Xoá tài khoản nhân viên — soft delete")
    @DeleteMapping("/users/{userId}")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteUser(
            @PathVariable UUID userId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.deleteUser(userId, userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(null, "Xoá tài khoản thành công"));
    }

    // ── Quản lý tài khoản & phân quyền — chỉ ADMIN+ ─────────────────────

    @Operation(summary = "Tạo tài khoản hệ thống (nhân viên công ty) — kích hoạt ngay (ACTIVE)")
    @PostMapping("/users")
    @PreAuthorize("hasAuthority('ACCOUNT_CREATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<UserResponse>> createSystemUser(
            @Valid @RequestBody CreateSystemUserRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.status(201).body(ApiResponse.created(
                authService.createSystemUser(request, userDetails.getUserId())));
    }

    @Operation(summary = "Danh sách tất cả user (có filter keyword & role) — chỉ ADMIN+")
    @GetMapping("/users")
    @PreAuthorize("hasAnyAuthority('PERMISSION_VIEW', 'EMPLOYEE_STATUS_UPDATE', 'ACCOUNT_CREATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Page<UserResponse>>> getUsers(
            @RequestParam(required = false, defaultValue = "") String keyword,
            @RequestParam(required = false) String role,
            @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        return ResponseEntity.ok(ApiResponse.success(authService.getUsers(keyword, role, pageable)));
    }

    @Operation(summary = "Đổi role của user — chỉ SUPER_ADMIN")
    @PatchMapping("/users/{userId}/role")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<UserResponse>> updateUserRole(
            @PathVariable UUID userId,
            @Valid @RequestBody UpdateUserRoleRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.updateUserRole(userId, request.role(), userDetails.getUserId())));
    }

    @Operation(summary = "Đặt lại mật khẩu cho nhân viên — chỉ SUPER_ADMIN")
    @PostMapping("/users/{userId}/reset-password")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> adminResetPassword(
            @PathVariable UUID userId,
            @Valid @RequestBody AdminResetPasswordRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        authService.adminResetPassword(userId, request, userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(null, "Đặt lại mật khẩu cho nhân viên thành công"));
    }

    @Operation(summary = "Suspend hoặc Activate tài khoản — chỉ ADMIN+")
    @PatchMapping("/users/{userId}/status")
    @PreAuthorize("hasAuthority('EMPLOYEE_STATUS_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<UserResponse>> updateUserStatus(
            @PathVariable UUID userId,
            @Valid @RequestBody UpdateUserStatusRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.updateUserStatus(userId, request.action(), userDetails.getUserId())));
    }

    @Operation(summary = "Xem permissions chi tiết của user — chỉ ADMIN+")
    @GetMapping("/users/{userId}/permissions")
    @PreAuthorize("hasAuthority('PERMISSION_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<UserPermissionDetailResponse>>> getUserPermissions(
            @PathVariable UUID userId) {
        return ResponseEntity.ok(ApiResponse.success(authService.getUserPermissions(userId)));
    }

    @Operation(summary = "Cập nhật permission overrides của user — chỉ ADMIN+")
    @PutMapping("/users/{userId}/permissions")
    @PreAuthorize("hasAnyAuthority('PERMISSION_UPDATE','PERMISSION_RESET') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<UserPermissionDetailResponse>>> updateUserPermissions(
            @PathVariable UUID userId,
            @Valid @RequestBody UpdateUserPermissionsRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.updateUserPermissions(userId, request.overrides(), userDetails.getUserId())));
    }

    @Operation(summary = "Ma trận quyền mặc định theo từng vai trò (từ DB)")
    @GetMapping("/roles/permissions")
    @PreAuthorize("hasAuthority('PERMISSION_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RolePermissionMatrixResponse>> getRolePermissionMatrix() {
        return ResponseEntity.ok(ApiResponse.success(authService.getRolePermissionMatrix()));
    }

    @Operation(summary = "Cập nhật tập quyền mặc định cho một vai trò — chỉ SUPER_ADMIN")
    @PutMapping("/roles/{roleCode}/permissions")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<RolePermissionMatrixResponse>> updateRolePermissions(
            @PathVariable String roleCode,
            @Valid @RequestBody UpdateRolePermissionsRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.updateRolePermissions(roleCode, request.permissionCodes(), userDetails.getUserId()),
                "Đã cập nhật quyền mặc định cho vai trò " + roleCode.toUpperCase()));
    }

    @Operation(summary = "Phân quyền hàng loạt cho nhiều tài khoản (Cấp/Thu hồi/Reset/Sao chép từ mẫu)")
    @PutMapping("/users/permissions/bulk")
    @PreAuthorize("hasAnyAuthority('PERMISSION_UPDATE','PERMISSION_RESET') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<BulkUpdateUserPermissionsResponse>> bulkUpdateUserPermissions(
            @Valid @RequestBody BulkUpdateUserPermissionsRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        BulkUpdateUserPermissionsResponse result = authService.bulkUpdateUserPermissions(
                request, userDetails.getUserId());
        return ResponseEntity.ok(ApiResponse.success(
                result,
                "Đã cập nhật phân quyền cho " + result.updatedCount() + " tài khoản"));
    }
}
