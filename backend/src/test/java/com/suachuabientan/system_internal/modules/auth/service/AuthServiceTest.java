package com.suachuabientan.system_internal.modules.auth.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.util.EmployeeCodeGenerator;
import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.modules.auth.dto.request.AdminResetPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.DeleteAccountRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.ForgotPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.RequestPasswordResetOtpRequest;
import com.suachuabientan.system_internal.modules.auth.entity.PasswordResetOtp;
import com.suachuabientan.system_internal.modules.auth.entity.RefreshToken;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.mapper.UserMapper;
import com.suachuabientan.system_internal.modules.auth.repository.PasswordResetOtpRepository;
import com.suachuabientan.system_internal.modules.auth.repository.RefreshTokenRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRegistrationRequestRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {
    @Test
    void superAdminPermissionsCannotBeOverridden() {
        UserEntity root = new UserEntity();
        root.setId(UUID.randomUUID());
        root.setRole(com.suachuabientan.system_internal.modules.auth.enums.UserRole.SUPER_ADMIN);
        when(userRepository.findByIdAndIsDeletedFalse(root.getId())).thenReturn(Optional.of(root));
        assertThrows(BusinessException.class, () -> authService.updateUserPermissions(root.getId(), java.util.Map.of("REPAIR_VIEW", false), UUID.randomUUID()));
        verify(rbacService, never()).setUserPermissionOverrides(any(), any(), any());
    }

    @Test
    void permissionManagerCannotDelegateRightsTheyDoNotHave() {
        UserEntity actor = new UserEntity();
        actor.setId(UUID.randomUUID());
        actor.setRole(com.suachuabientan.system_internal.modules.auth.enums.UserRole.EMPLOYEE);
        user.setRole(com.suachuabientan.system_internal.modules.auth.enums.UserRole.EMPLOYEE);
        when(userRepository.findByIdAndIsDeletedFalse(user.getId())).thenReturn(Optional.of(user));
        when(userRepository.findByIdAndIsDeletedFalse(actor.getId())).thenReturn(Optional.of(actor));
        when(rbacService.getPermissionCodes(actor.getId())).thenReturn(java.util.List.of("PERMISSION_UPDATE"));
        assertThrows(BusinessException.class, () -> authService.updateUserPermissions(user.getId(), java.util.Map.of("EMPLOYEE_SECURITY_MANAGE", true), actor.getId()));
        verify(rbacService, never()).setUserPermissionOverrides(any(), any(), any());
    }
    @Mock private UserRepository userRepository;
    @Mock private PasswordEncoder passwordEncoder;
    @Mock private UserMapper userMapper;
    @Mock private EmployeeCodeGenerator employeeCodeGenerator;
    @Mock private AuthenticationManager authenticationManager;
    @Mock private JwtUtil jwtUtil;
    @Mock private RefreshTokenRepository refreshTokenRepository;
    @Mock private UserRegistrationRequestRepository userRegistrationRequestRepository;
    @Mock private NotificationService notificationService;
    @Mock private PasswordResetOtpRepository passwordResetOtpRepository;
    @Mock private PasswordResetOtpService passwordResetOtpService;
    @Mock private RbacService rbacService;

    private AuthService authService;
    private UserEntity user;

    @BeforeEach
    void setUp() {
        authService = new AuthService(
                userRepository,
                passwordEncoder,
                userMapper,
                employeeCodeGenerator,
                authenticationManager,
                jwtUtil,
                refreshTokenRepository,
                userRegistrationRequestRepository,
                notificationService,
                passwordResetOtpRepository,
                passwordResetOtpService,
                rbacService);
        user = new UserEntity();
        user.setId(UUID.randomUUID());
        user.setUsername("employee");
        user.setPhone("0123456789");
        user.setStatus(UserStatus.ACTIVE);
    }

    @Test
    void requestPasswordResetOtpStoresHashedChallengeAndSendsPush() {
        when(userRepository.findByUsernameAndIsDeletedFalse("employee"))
                .thenReturn(Optional.of(user));
        when(passwordEncoder.encode(anyString())).thenReturn("otp-hash");

        authService.requestPasswordResetOtp(
                new RequestPasswordResetOtpRequest("employee", "0123456789"));

        ArgumentCaptor<PasswordResetOtp> otpCaptor = ArgumentCaptor.forClass(PasswordResetOtp.class);
        verify(passwordResetOtpRepository).invalidateActiveForUser(user.getId());
        verify(passwordResetOtpRepository).save(otpCaptor.capture());
        assertEquals("otp-hash", otpCaptor.getValue().getCodeHash());
        verify(notificationService).sendToUser(
                eq(user.getId()),
                eq(NotificationType.PASSWORD_RESET_OTP),
                eq("Ma xac minh dat lai mat khau"),
                contains("Ma OTP cua ban la"),
                eq("PASSWORD_RESET"),
                eq(user.getId().toString()),
                eq(true));
    }

    @Test
    void forgotPasswordRequiresValidOtpBeforeChangingPassword() {
        when(userRepository.findByUsernameAndIsDeletedFalse("employee"))
                .thenReturn(Optional.of(user));
        PasswordResetOtp otp = PasswordResetOtp.builder()
                .userId(user.getId())
                .codeHash("otp-hash")
                .expiresAt(Instant.now().plusSeconds(300))
                .attempts(0)
                .used(false)
                .createdAt(Instant.now())
                .build();
        when(passwordResetOtpRepository.findFirstByUserIdAndUsedFalseOrderByCreatedAtDesc(user.getId()))
                .thenReturn(Optional.of(otp));
        when(passwordEncoder.matches("123456", "otp-hash")).thenReturn(true);
        when(passwordEncoder.encode("NewPassword123!")).thenReturn("new-hash");

        authService.forgotPassword(new ForgotPasswordRequest(
                "employee", "0123456789", "123456", "NewPassword123!", "NewPassword123!"));

        assertEquals("new-hash", user.getPasswordHash());
        assertEquals(true, otp.isUsed());
        verify(userRepository).save(user);
        verify(refreshTokenRepository).revokeAllByUserId(user.getId());
    }

    @Test
    void forgotPasswordRejectsIncorrectOtpWithoutChangingPassword() {
        when(userRepository.findByUsernameAndIsDeletedFalse("employee"))
                .thenReturn(Optional.of(user));
        UUID otpId = UUID.randomUUID();
        PasswordResetOtp otp = PasswordResetOtp.builder()
                .id(otpId)
                .userId(user.getId())
                .codeHash("otp-hash")
                .expiresAt(Instant.now().plusSeconds(300))
                .attempts(0)
                .used(false)
                .createdAt(Instant.now())
                .build();
        when(passwordResetOtpRepository.findFirstByUserIdAndUsedFalseOrderByCreatedAtDesc(user.getId()))
                .thenReturn(Optional.of(otp));
        when(passwordEncoder.matches("000000", "otp-hash")).thenReturn(false);

        assertThrows(BusinessException.class, () -> authService.forgotPassword(
                new ForgotPasswordRequest("employee", "0123456789", "000000",
                        "NewPassword123!", "NewPassword123!")));

        verify(passwordResetOtpService).recordFailedAttempt(otpId);
        verify(passwordResetOtpRepository, never()).save(any(PasswordResetOtp.class));
        verify(userRepository, never()).save(any(UserEntity.class));
    }

    @Test
    void logoutClearsPushDestinationForRevokedSession() {
        UUID userId = UUID.randomUUID();
        RefreshToken refreshToken = RefreshToken.builder()
                .id(UUID.randomUUID())
                .userId(userId)
                .tokenHash("refresh-hash")
                .expiresAt(Instant.now().plusSeconds(300))
                .revoked(false)
                .createdAt(Instant.now())
                .build();
        when(jwtUtil.hashToken("refresh-token")).thenReturn("refresh-hash");
        when(refreshTokenRepository.findByTokenHashAndRevokedFalse("refresh-hash"))
                .thenReturn(Optional.of(refreshToken));

        authService.logout("refresh-token");

        assertEquals(true, refreshToken.isRevoked());
        verify(refreshTokenRepository).save(refreshToken);
        verify(notificationService).clearDeviceToken(userId);
    }

    @Test
    void logoutAllClearsPushDestination() {
        UUID userId = UUID.randomUUID();

        authService.logoutAllDevices(userId);

        verify(refreshTokenRepository).revokeAllByUserId(userId);
        verify(notificationService).clearDeviceToken(userId);
    }

    @Test
    void deleteMyAccountSuccess() {
        UUID userId = UUID.randomUUID();
        UserEntity testUser = new UserEntity();
        testUser.setId(userId);
        testUser.setUsername("myuser");
        testUser.setRole(UserRole.EMPLOYEE);
        testUser.setStatus(UserStatus.ACTIVE);
        testUser.setPasswordHash("hashed-password");
        testUser.setFaceEnrolled(true);
        testUser.setFaceEncoding("[0.1, 0.2]");
        testUser.setDeviceToken("fcm-token");

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(testUser));
        when(passwordEncoder.matches("mypassword", "hashed-password")).thenReturn(true);

        authService.deleteMyAccount(userId, new DeleteAccountRequest("mypassword", "No longer work here"));

        assertTrue(testUser.getIsDeleted());
        assertEquals(UserStatus.DELETED, testUser.getStatus());
        assertNull(testUser.getDeviceToken());
        assertNull(testUser.getFaceEncoding());
        assertFalse(testUser.getFaceEnrolled());

        verify(userRepository).save(testUser);
        verify(refreshTokenRepository).revokeAllByUserId(userId);
    }

    @Test
    void deleteMyAccountFailsWhenPasswordIncorrect() {
        UUID userId = UUID.randomUUID();
        UserEntity testUser = new UserEntity();
        testUser.setId(userId);
        testUser.setRole(UserRole.EMPLOYEE);
        testUser.setPasswordHash("hashed-password");

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(testUser));
        when(passwordEncoder.matches("wrong-password", "hashed-password")).thenReturn(false);

        assertThrows(BusinessException.class, () ->
                authService.deleteMyAccount(userId, new DeleteAccountRequest("wrong-password", null)));

        verify(userRepository, never()).save(any());
        verify(refreshTokenRepository, never()).revokeAllByUserId(any());
    }

    @Test
    void deleteMyAccountFailsForSuperAdmin() {
        UUID userId = UUID.randomUUID();
        UserEntity testUser = new UserEntity();
        testUser.setId(userId);
        testUser.setRole(UserRole.SUPER_ADMIN);

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(testUser));

        assertThrows(BusinessException.class, () ->
                authService.deleteMyAccount(userId, new DeleteAccountRequest("mypassword", null)));

        verify(userRepository, never()).save(any());
    }

    @Test
    void loginWhenAccountLockedThrowsBusinessException403WithSuspendedMessage() {
        UserEntity suspendedUser = new UserEntity();
        suspendedUser.setId(UUID.randomUUID());
        suspendedUser.setUsername("maychamcong");
        suspendedUser.setStatus(UserStatus.SUSPENDED);

        when(authenticationManager.authenticate(any()))
                .thenThrow(new org.springframework.security.authentication.LockedException("User account is locked"));
        when(userRepository.findByUsernameAndIsDeletedFalse("maychamcong"))
                .thenReturn(Optional.of(suspendedUser));

        BusinessException ex = assertThrows(BusinessException.class, () ->
                authService.login(new com.suachuabientan.system_internal.modules.auth.dto.request.LoginRequest(
                        "maychamcong", "password123", "device-info")));

        assertEquals(403, ex.getStatusCode());
        assertTrue(ex.getMessage().contains("tạm khoá"));
    }

    @Test
    void loginWhenAccountPendingApprovalThrowsBusinessException403WithPendingMessage() {
        UserEntity pendingUser = new UserEntity();
        pendingUser.setId(UUID.randomUUID());
        pendingUser.setUsername("newuser");
        pendingUser.setStatus(UserStatus.PENDING_APPROVAL);

        when(authenticationManager.authenticate(any()))
                .thenThrow(new org.springframework.security.authentication.LockedException("User account is locked"));
        when(userRepository.findByUsernameAndIsDeletedFalse("newuser"))
                .thenReturn(Optional.of(pendingUser));

        BusinessException ex = assertThrows(BusinessException.class, () ->
                authService.login(new com.suachuabientan.system_internal.modules.auth.dto.request.LoginRequest(
                        "newuser", "password123", "device-info")));

        assertEquals(403, ex.getStatusCode());
        assertTrue(ex.getMessage().contains("chưa được duyệt"));
    }

    @Test
    void adminResetPasswordSuccess() {
        UUID targetUserId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();
        UserEntity targetUser = new UserEntity();
        targetUser.setId(targetUserId);
        targetUser.setUsername("testemployee");
        targetUser.setPasswordHash("old_hashed_password");

        when(userRepository.findByIdAndIsDeletedFalse(targetUserId)).thenReturn(Optional.of(targetUser));
        when(passwordEncoder.encode("NewPass123")).thenReturn("new_hashed_password");

        AdminResetPasswordRequest request = new AdminResetPasswordRequest("NewPass123", "NewPass123");
        authService.adminResetPassword(targetUserId, request, adminId);

        assertEquals("new_hashed_password", targetUser.getPasswordHash());
        verify(userRepository).save(targetUser);
        verify(refreshTokenRepository).revokeAllByUserId(targetUserId);
        verify(notificationService).clearDeviceToken(targetUserId);
    }

    @Test
    void adminResetPasswordMismatchThrowsException() {
        UUID targetUserId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();

        AdminResetPasswordRequest request = new AdminResetPasswordRequest("NewPass123", "DifferentPass123");
        assertThrows(BusinessException.class, () ->
                authService.adminResetPassword(targetUserId, request, adminId));

        verify(userRepository, never()).save(any());
        verify(refreshTokenRepository, never()).revokeAllByUserId(any());
    }

    @Test
    void adminResetPasswordUserNotFoundThrowsException() {
        UUID targetUserId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();

        when(userRepository.findByIdAndIsDeletedFalse(targetUserId)).thenReturn(Optional.empty());

        AdminResetPasswordRequest request = new AdminResetPasswordRequest("NewPass123", "NewPass123");
        assertThrows(com.suachuabientan.system_internal.common.exception.ResourceNotFoundException.class, () ->
                authService.adminResetPassword(targetUserId, request, adminId));

        verify(userRepository, never()).save(any());
    }

    @Test
    void updateUserRoleRejectsChangingCustomerToInternalRole() {
        UUID customerUserId = UUID.randomUUID();
        UUID superAdminId = UUID.randomUUID();
        UserEntity customerUser = new UserEntity();
        customerUser.setId(customerUserId);
        customerUser.setRole(UserRole.CUSTOMER);

        when(userRepository.findByIdAndIsDeletedFalse(customerUserId)).thenReturn(Optional.of(customerUser));

        BusinessException ex = assertThrows(BusinessException.class, () ->
                authService.updateUserRole(customerUserId, "SUPER_ADMIN", superAdminId));

        assertEquals(400, ex.getStatusCode());
        verify(rbacService, never()).updateRole(any(), any());
        verify(userRepository, never()).save(any());
    }

    @Test
    void updateUserRoleRejectsChangingInternalUserToCustomerRole() {
        UUID employeeUserId = UUID.randomUUID();
        UUID superAdminId = UUID.randomUUID();
        UserEntity employeeUser = new UserEntity();
        employeeUser.setId(employeeUserId);
        employeeUser.setRole(UserRole.EMPLOYEE);

        when(userRepository.findByIdAndIsDeletedFalse(employeeUserId)).thenReturn(Optional.of(employeeUser));

        BusinessException ex = assertThrows(BusinessException.class, () ->
                authService.updateUserRole(employeeUserId, "CUSTOMER", superAdminId));

        assertEquals(400, ex.getStatusCode());
        verify(rbacService, never()).updateRole(any(), any());
        verify(userRepository, never()).save(any());
    }

    @Test
    void customerSelfRegisterActivatesImmediatelyAndCreatesCustomerProfile() {
        var customerRepo = org.mockito.Mockito.mock(
                com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository.class);
        var customerAccountRepo = org.mockito.Mockito.mock(
                com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository.class);
        authService.setCustomerRepository(customerRepo);
        authService.setCustomerAccountRepository(customerAccountRepo);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.RegisterRequest(
                "khach_nguyenvana",
                "Secret123",
                "0912345678",
                "123 Quốc Lộ 1A, TP.HCM",
                "Nguyễn Văn A",
                null,
                null
        );
        when(userRepository.existsByUsername("khach_nguyenvana")).thenReturn(false);
        when(passwordEncoder.encode("Secret123")).thenReturn("hashed-secret");
        UUID createdUserId = UUID.randomUUID();
        when(userRepository.saveAndFlush(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            u.setId(createdUserId);
            return u;
        });
        UUID createdCustomerId = UUID.randomUUID();
        var customerCaptor = org.mockito.ArgumentCaptor.forClass(
                com.suachuabientan.system_internal.modules.customer.entity.Customer.class);
        when(customerRepo.save(any())).thenAnswer(inv -> {
            com.suachuabientan.system_internal.modules.customer.entity.Customer c = inv.getArgument(0);
            c.setId(createdCustomerId);
            return c;
        });
        when(userMapper.toResponse(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            return new com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse(
                    u.getId(), u.getUsername(), u.getFullName(), u.getEmployeeCode(),
                    u.getDepartment(), u.getPhone(), u.getRole().name(), u.getStatus().name(),
                    u.getAvatarUrl(), u.getFaceEnrolled(), u.getApprovedAt(), u.getCreatedAt()
            );
        });

        var response = authService.register(req);

        assertEquals(UserRole.CUSTOMER.name(), response.role());
        assertEquals(UserStatus.ACTIVE.name(), response.status());
        assertEquals("Nguyễn Văn A", response.fullName());
        verify(rbacService).ensurePrimaryRoleAssigned(createdUserId, UserRole.CUSTOMER);
        verify(customerRepo).save(customerCaptor.capture());
        assertEquals("Nguyễn Văn A", customerCaptor.getValue().getCustomerName());
        assertEquals(
                com.suachuabientan.system_internal.modules.customer.enums.CustomerType.INDIVIDUAL,
                customerCaptor.getValue().getType()
        );
        verify(customerAccountRepo).save(any());
    }

    @Test
    void createSystemUserBySuperAdminActivatesImmediatelyAndAutoGeneratesEmployeeCode() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "  tech.minh  ",
                "Secret123",
                "  Lê Văn Minh  ",
                "TECHNICIAN",
                "  Kỹ Thuật  ",
                "0912345678",
                "  456 Điện Biên Phủ, TP.HCM  ",
                null
        );

        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.existsByUsername("tech.minh")).thenReturn(false);
        when(employeeCodeGenerator.generate("Kỹ Thuật")).thenReturn("KyThuat-2026-001");
        when(passwordEncoder.encode("Secret123")).thenReturn("encoded-secret");

        UUID createdUserId = UUID.randomUUID();
        ArgumentCaptor<UserEntity> userCaptor = ArgumentCaptor.forClass(UserEntity.class);
        when(userRepository.saveAndFlush(userCaptor.capture())).thenAnswer(inv -> {
            UserEntity saved = inv.getArgument(0);
            saved.setId(createdUserId);
            return saved;
        });
        when(userMapper.toResponse(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            return new com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse(
                    u.getId(), u.getUsername(), u.getFullName(), u.getEmployeeCode(),
                    u.getDepartment(), u.getPhone(), u.getRole().name(), u.getStatus().name(),
                    u.getAvatarUrl(), u.getFaceEnrolled(), u.getApprovedAt(), u.getCreatedAt()
            );
        });

        var response = authService.createSystemUser(req, actorId);

        UserEntity saved = userCaptor.getValue();
        assertEquals("tech.minh", saved.getUsername());
        assertEquals("encoded-secret", saved.getPasswordHash());
        assertEquals("Lê Văn Minh", saved.getFullName());
        assertEquals("Kỹ Thuật", saved.getDepartment());
        assertEquals("KyThuat-2026-001", saved.getEmployeeCode());
        assertEquals("0912345678", saved.getPhone());
        assertEquals("456 Điện Biên Phủ, TP.HCM", saved.getAddress());
        assertEquals(UserRole.TECHNICIAN, saved.getRole());
        assertEquals(UserStatus.ACTIVE, saved.getStatus());
        assertEquals(actorId, saved.getApprovedBy());
        assertFalse(saved.getFaceEnrolled());
        assertEquals("KyThuat-2026-001", response.employeeCode());
        assertEquals("ACTIVE", response.status());
        verify(rbacService).ensurePrimaryRoleAssigned(createdUserId, UserRole.TECHNICIAN);
    }

    @Test
    void createSystemUserUsesCustomEmployeeCodeWhenProvided() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "kho.tuan",
                "Secret123",
                "Trần Anh Tuấn",
                "WAREHOUSE",
                "Kho",
                "",
                "",
                "  NV-KHO-09  "
        );

        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.existsByUsername("kho.tuan")).thenReturn(false);
        when(userRepository.existsByEmployeeCode("NV-KHO-09")).thenReturn(false);
        when(passwordEncoder.encode("Secret123")).thenReturn("encoded-secret");

        UUID createdUserId = UUID.randomUUID();
        ArgumentCaptor<UserEntity> userCaptor = ArgumentCaptor.forClass(UserEntity.class);
        when(userRepository.saveAndFlush(userCaptor.capture())).thenAnswer(inv -> {
            UserEntity saved = inv.getArgument(0);
            saved.setId(createdUserId);
            return saved;
        });
        when(userMapper.toResponse(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            return new com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse(
                    u.getId(), u.getUsername(), u.getFullName(), u.getEmployeeCode(),
                    u.getDepartment(), u.getPhone(), u.getRole().name(), u.getStatus().name(),
                    u.getAvatarUrl(), u.getFaceEnrolled(), u.getApprovedAt(), u.getCreatedAt()
            );
        });

        authService.createSystemUser(req, actorId);

        assertEquals("NV-KHO-09", userCaptor.getValue().getEmployeeCode());
        assertNull(userCaptor.getValue().getPhone());
        assertNull(userCaptor.getValue().getAddress());
        verify(employeeCodeGenerator, never()).generate(any());
        verify(rbacService).ensurePrimaryRoleAssigned(createdUserId, UserRole.WAREHOUSE);
    }

    @Test
    void createSystemUserRejectsCustomerRole() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "khach01", "Secret123", "Khách Hàng", "CUSTOMER", null, null, null, null
        );
        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(req, actorId));
        assertEquals(400, ex.getStatusCode());
        verify(userRepository, never()).saveAndFlush(any());
    }

    @Test
    void createSystemUserRejectsInvalidRole() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "user01", "Secret123", "User 01", "UNKNOWN_ROLE", null, null, null, null
        );
        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(req, actorId));
        assertEquals(400, ex.getStatusCode());
        verify(userRepository, never()).saveAndFlush(any());
    }

    @Test
    void createSystemUserRejectsDuplicateUsername() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "existing.user", "Secret123", "Trùng Tên", "EMPLOYEE", null, null, null, null
        );
        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.existsByUsername("existing.user")).thenReturn(true);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(req, actorId));
        assertEquals(409, ex.getStatusCode());
        verify(userRepository, never()).saveAndFlush(any());
    }

    @Test
    void createSystemUserRejectsDuplicateEmployeeCode() {
        UUID actorId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(actorId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "new.user", "Secret123", "Nhân Viên Mới", "EMPLOYEE", "Kỹ Thuật", null, null, "NV-001"
        );
        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.existsByUsername("new.user")).thenReturn(false);
        when(userRepository.existsByEmployeeCode("NV-001")).thenReturn(true);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(req, actorId));
        assertEquals(409, ex.getStatusCode());
        verify(userRepository, never()).saveAndFlush(any());
    }

    @Test
    void adminCannotCreateAdminOrSuperAdminAccount() {
        UUID actorId = UUID.randomUUID();
        UserEntity admin = new UserEntity();
        admin.setId(actorId);
        admin.setRole(UserRole.ADMIN);

        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(admin));

        var createAdminReq = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "new.admin", "Secret123", "Admin Mới", "ADMIN", null, null, null, null
        );
        BusinessException ex1 = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(createAdminReq, actorId));
        assertEquals(403, ex1.getStatusCode());

        var createSuperAdminReq = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "new.root", "Secret123", "Root Mới", "SUPER_ADMIN", null, null, null, null
        );
        BusinessException ex2 = assertThrows(BusinessException.class,
                () -> authService.createSystemUser(createSuperAdminReq, actorId));
        assertEquals(403, ex2.getStatusCode());

        verify(userRepository, never()).saveAndFlush(any());
    }

    @Test
    void adminCanCreateManagerOrStaffAccount() {
        UUID actorId = UUID.randomUUID();
        UserEntity admin = new UserEntity();
        admin.setId(actorId);
        admin.setRole(UserRole.ADMIN);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.CreateSystemUserRequest(
                "manager.lan", "Secret123", "Phạm Thị Lan", "MANAGER", "Điều Hành", null, null, null
        );
        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(admin));
        when(userRepository.existsByUsername("manager.lan")).thenReturn(false);
        when(employeeCodeGenerator.generate("Điều Hành")).thenReturn("DieuHanh-2026-001");
        when(passwordEncoder.encode("Secret123")).thenReturn("encoded-secret");

        UUID createdUserId = UUID.randomUUID();
        when(userRepository.saveAndFlush(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity saved = inv.getArgument(0);
            saved.setId(createdUserId);
            return saved;
        });
        when(userMapper.toResponse(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            return new com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse(
                    u.getId(), u.getUsername(), u.getFullName(), u.getEmployeeCode(),
                    u.getDepartment(), u.getPhone(), u.getRole().name(), u.getStatus().name(),
                    u.getAvatarUrl(), u.getFaceEnrolled(), u.getApprovedAt(), u.getCreatedAt()
            );
        });

        var response = authService.createSystemUser(req, actorId);

        assertEquals("MANAGER", response.role());
        assertEquals("ACTIVE", response.status());
        verify(rbacService).ensurePrimaryRoleAssigned(createdUserId, UserRole.MANAGER);
    }

    @Test
    void updateRolePermissionsBySuperAdminPersistsAndReturnsMatrix() {
        UUID superAdminId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(superAdminId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        when(userRepository.findByIdAndIsDeletedFalse(superAdminId)).thenReturn(Optional.of(superAdmin));
        when(rbacService.getAssignableInternalPermissions()).thenReturn(java.util.List.of(
                java.util.Map.of("code", "INVERTER_CREATE", "name", "Tạo biến tần kho", "module", "INVENTORY", "description", "Thêm mới biến tần")
        ));
        when(rbacService.getRolePermissionMatrix()).thenReturn(java.util.Map.of(
                "WAREHOUSE", java.util.List.of("INVERTER_CREATE")
        ));
        when(rbacService.getRoleUserCounts()).thenReturn(java.util.Map.of("WAREHOUSE", 3L));

        var matrix = authService.updateRolePermissions("warehouse", java.util.Set.of("INVERTER_CREATE"), superAdminId);

        verify(rbacService).setRolePermissions("WAREHOUSE", new java.util.LinkedHashSet<>(java.util.List.of("INVERTER_CREATE")));
        var warehouseRole = matrix.roles().stream().filter(r -> r.code().equals("WAREHOUSE")).findFirst().orElseThrow();
        assertTrue(warehouseRole.editable());
        assertEquals(3L, warehouseRole.userCount());
        assertEquals(java.util.List.of("INVERTER_CREATE"), warehouseRole.permissionCodes());
    }

    @Test
    void updateRolePermissionsRejectsNonSuperAdminAndProtectedRoles() {
        UUID adminId = UUID.randomUUID();
        UserEntity admin = new UserEntity();
        admin.setId(adminId);
        admin.setRole(UserRole.ADMIN);
        when(userRepository.findByIdAndIsDeletedFalse(adminId)).thenReturn(Optional.of(admin));

        BusinessException forbidden = assertThrows(BusinessException.class, () ->
                authService.updateRolePermissions("EMPLOYEE", java.util.Set.of("REPAIR_VIEW"), adminId));
        assertEquals(403, forbidden.getStatusCode());

        UUID superAdminId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(superAdminId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);
        when(userRepository.findByIdAndIsDeletedFalse(superAdminId)).thenReturn(Optional.of(superAdmin));

        BusinessException badRole = assertThrows(BusinessException.class, () ->
                authService.updateRolePermissions("SUPER_ADMIN", java.util.Set.of("REPAIR_VIEW"), superAdminId));
        assertEquals(400, badRole.getStatusCode());
        verify(rbacService, never()).setRolePermissions(any(), any());
    }

    @Test
    void bulkUpdateUserPermissionsOverrideAppliesToValidTargetsAndSkipsProtected() {
        UUID superAdminId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(superAdminId);
        superAdmin.setFullName("Root");
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        UUID emp1Id = UUID.randomUUID();
        UserEntity emp1 = new UserEntity();
        emp1.setId(emp1Id);
        emp1.setFullName("Nhân viên 1");
        emp1.setRole(UserRole.EMPLOYEE);

        UUID otherRootId = UUID.randomUUID();
        UserEntity otherRoot = new UserEntity();
        otherRoot.setId(otherRootId);
        otherRoot.setFullName("Root 2");
        otherRoot.setRole(UserRole.SUPER_ADMIN);

        when(userRepository.findByIdAndIsDeletedFalse(superAdminId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.findByIdAndIsDeletedFalse(emp1Id)).thenReturn(Optional.of(emp1));
        when(userRepository.findByIdAndIsDeletedFalse(otherRootId)).thenReturn(Optional.of(otherRoot));

        var overrides = new java.util.LinkedHashMap<String, Boolean>();
        overrides.put("INVERTER_TRANSFER_REVIEW", true);
        overrides.put("REPAIR_DELETE", false);

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.BulkUpdateUserPermissionsRequest(
                java.util.List.of(emp1Id, superAdminId, otherRootId),
                "OVERRIDE",
                overrides,
                null
        );

        var res = authService.bulkUpdateUserPermissions(req, superAdminId);

        assertEquals(1, res.updatedCount());
        assertEquals(2, res.skippedCount());
        assertEquals(java.util.List.of(emp1Id), res.updatedUserIds());
        verify(rbacService).setUserPermissionOverrides(emp1Id, overrides, superAdminId);
        verify(rbacService, never()).setUserPermissionOverrides(eq(otherRootId), any(), any());
    }

    @Test
    void bulkCopyFromUserComputesMinimalOverridesRelativeToTargetRole() {
        UUID superAdminId = UUID.randomUUID();
        UserEntity superAdmin = new UserEntity();
        superAdmin.setId(superAdminId);
        superAdmin.setRole(UserRole.SUPER_ADMIN);

        UUID sourceId = UUID.randomUUID();
        UserEntity source = new UserEntity();
        source.setId(sourceId);
        source.setFullName("Mẫu");
        source.setRole(UserRole.TECHNICIAN);

        UUID targetId = UUID.randomUUID();
        UserEntity target = new UserEntity();
        target.setId(targetId);
        target.setFullName("Mục tiêu");
        target.setRole(UserRole.EMPLOYEE);

        when(userRepository.findByIdAndIsDeletedFalse(superAdminId)).thenReturn(Optional.of(superAdmin));
        when(userRepository.findByIdAndIsDeletedFalse(sourceId)).thenReturn(Optional.of(source));
        when(userRepository.findByIdAndIsDeletedFalse(targetId)).thenReturn(Optional.of(target));
        when(rbacService.getAssignableInternalPermissions()).thenReturn(java.util.List.of(
                java.util.Map.of("code", "REPAIR_VIEW", "name", "Xem đơn", "module", "REPAIR", "description", ""),
                java.util.Map.of("code", "INVERTER_TRANSFER_REVIEW", "name", "Duyệt kho", "module", "INVENTORY", "description", ""),
                java.util.Map.of("code", "WAREHOUSE_VIEW", "name", "Xem kho", "module", "INVENTORY", "description", "")
        ));
        when(rbacService.getPermissionCodes(sourceId)).thenReturn(java.util.List.of("REPAIR_VIEW", "INVERTER_TRANSFER_REVIEW"));
        when(rbacService.getRolePermissionCodes("EMPLOYEE")).thenReturn(java.util.Set.of("REPAIR_VIEW", "WAREHOUSE_VIEW"));

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.BulkUpdateUserPermissionsRequest(
                java.util.List.of(targetId),
                "COPY_FROM_USER",
                null,
                sourceId
        );

        var res = authService.bulkUpdateUserPermissions(req, superAdminId);

        assertEquals(1, res.updatedCount());
        @SuppressWarnings("unchecked")
        ArgumentCaptor<java.util.Map<String, Boolean>> mapCaptor = ArgumentCaptor.forClass(java.util.Map.class);
        verify(rbacService).setUserPermissionOverrides(eq(targetId), mapCaptor.capture(), eq(superAdminId));
        assertNull(mapCaptor.getValue().get("REPAIR_VIEW")); // inherited match
        assertEquals(Boolean.TRUE, mapCaptor.getValue().get("INVERTER_TRANSFER_REVIEW")); // granted
        assertEquals(Boolean.FALSE, mapCaptor.getValue().get("WAREHOUSE_VIEW")); // denied
    }

    @Test
    void bulkUpdateRejectsEscalationByNonSuperAdmin() {
        UUID actorId = UUID.randomUUID();
        UserEntity actor = new UserEntity();
        actor.setId(actorId);
        actor.setRole(UserRole.ADMIN);

        when(userRepository.findByIdAndIsDeletedFalse(actorId)).thenReturn(Optional.of(actor));
        when(rbacService.getPermissionCodes(actorId)).thenReturn(java.util.List.of("PERMISSION_UPDATE", "REPAIR_VIEW"));

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.BulkUpdateUserPermissionsRequest(
                java.util.List.of(UUID.randomUUID()),
                "OVERRIDE",
                java.util.Map.of("SYSTEM_TERMINAL", true),
                null
        );

        BusinessException ex = assertThrows(BusinessException.class, () ->
                authService.bulkUpdateUserPermissions(req, actorId));
        assertEquals(403, ex.getStatusCode());
        verify(rbacService, never()).setUserPermissionOverrides(any(), any(), any());
    }
}
