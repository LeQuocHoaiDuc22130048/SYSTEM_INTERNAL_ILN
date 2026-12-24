package com.suachuabientan.system_internal.modules.auth.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.util.EmployeeCodeGenerator;
import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.modules.auth.dto.request.DeleteAccountRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.GoogleLoginRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.LinkGoogleAccountRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.LoginRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.SetPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.response.LoginResponse;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.mapper.UserMapper;
import com.suachuabientan.system_internal.modules.auth.repository.PasswordResetOtpRepository;
import com.suachuabientan.system_internal.modules.auth.repository.RefreshTokenRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRegistrationRequestRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerType;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class GoogleAuthServiceTest {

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
    @Mock private CustomerRepository customerRepository;
    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private GoogleIdTokenVerifierService googleVerifier;

    private AuthService authService;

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
        authService.setCustomerRepository(customerRepository);
        authService.setCustomerAccountRepository(customerAccountRepository);
        authService.setGoogleIdTokenVerifierService(googleVerifier);

        lenient().when(jwtUtil.generateAccessToken(any(), anyString(), anyString(), anyList())).thenReturn("access-token");
        lenient().when(jwtUtil.generateRefreshToken(any())).thenReturn("refresh-token");
        lenient().when(jwtUtil.hashToken(anyString())).thenReturn("hashed-refresh");
        lenient().when(jwtUtil.getRefreshTokenExpiration()).thenReturn(86400000L);
        lenient().when(jwtUtil.getAccessTokenExpirationSeconds()).thenReturn(3600L);
        lenient().when(rbacService.getPermissionCodes(any())).thenReturn(List.of("CUSTOMER_PORTAL_VIEW"));
    }

    @Test
    void loginWithGoogle_brandNewCustomer_createsUserCustomerAndAccount() {
        var claims = new GoogleIdTokenVerifierService.GoogleUserClaims(
                "google-sub-1", "khachmoi@gmail.com", true, "Nguyen Van A", "https://avatar.example/a.png");
        when(googleVerifier.verify("valid-token")).thenReturn(claims);
        when(userRepository.findByGoogleSubAndIsDeletedFalse("google-sub-1")).thenReturn(Optional.empty());
        when(customerAccountRepository.findByEmailIgnoreCaseAndIsDeletedFalse("khachmoi@gmail.com")).thenReturn(List.of());
        when(customerRepository.findByEmailIgnoreCaseAndActiveTrueAndIsDeletedFalse("khachmoi@gmail.com")).thenReturn(List.of());
        when(userRepository.existsByUsername("khachmoi")).thenReturn(false);
        when(userRepository.saveAndFlush(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });
        when(customerRepository.save(any(Customer.class))).thenAnswer(inv -> {
            Customer c = inv.getArgument(0);
            c.setId(UUID.randomUUID());
            return c;
        });

        LoginResponse response = authService.loginWithGoogle(new GoogleLoginRequest("valid-token", "web"));

        assertEquals("access-token", response.accessToken());
        assertEquals("CUSTOMER", response.userInfo().role());
        assertEquals("khachmoi@gmail.com", response.userInfo().email());
        assertEquals(false, response.userInfo().hasPassword());
        assertEquals(true, response.userInfo().googleLinked());
        verify(rbacService).ensurePrimaryRoleAssigned(any(UUID.class), eq(UserRole.CUSTOMER));
        verify(customerRepository).save(any(Customer.class));
        verify(customerAccountRepository).save(any(CustomerAccount.class));
    }

    @Test
    void loginWithGoogle_matchesUniqueExistingCustomerAccount_autoLinksGoogleSub() {
        UUID userId = UUID.randomUUID();
        UUID customerId = UUID.randomUUID();
        UserEntity existingUser = UserEntity.builder()
                .username("cty_abc")
                .passwordHash("encoded-pw")
                .fullName("Cong Ty ABC")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .faceEnrolled(false)
                .build();
        existingUser.setId(userId);

        CustomerAccount existingAcc = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Cong Ty ABC")
                .email("abc@company.com")
                .active(true)
                .build();

        var claims = new GoogleIdTokenVerifierService.GoogleUserClaims(
                "google-sub-2", "abc@company.com", true, "ABC Rep", "https://avatar.example/abc.png");
        when(googleVerifier.verify("tok")).thenReturn(claims);
        when(userRepository.findByGoogleSubAndIsDeletedFalse("google-sub-2")).thenReturn(Optional.empty());
        when(customerAccountRepository.findByEmailIgnoreCaseAndIsDeletedFalse("abc@company.com"))
                .thenReturn(List.of(existingAcc));
        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(existingUser));

        LoginResponse response = authService.loginWithGoogle(new GoogleLoginRequest("tok", "flutter"));

        assertEquals(userId, response.userInfo().id());
        assertEquals("google-sub-2", existingUser.getGoogleSub());
        assertEquals(true, response.userInfo().hasPassword());
        assertEquals(true, response.userInfo().googleLinked());
        verify(customerRepository, never()).save(any());
    }

    @Test
    void loginWithGoogle_matchesUniqueExistingCustomerWithoutAccount_attachesToExistingCustomer() {
        UUID existingCustomerId = UUID.randomUUID();
        Customer existingCustomer = new Customer();
        existingCustomer.setId(existingCustomerId);
        existingCustomer.setCustomerCode("KH-OLD-01");
        existingCustomer.setCustomerName("Nha May Delta");
        existingCustomer.setType(CustomerType.COMPANY);
        existingCustomer.setPhone("0912345678");
        existingCustomer.setEmail("delta@factory.vn");
        existingCustomer.setActive(true);

        var claims = new GoogleIdTokenVerifierService.GoogleUserClaims(
                "google-sub-3", "delta@factory.vn", true, "Anh Delta", null);
        when(googleVerifier.verify("tok")).thenReturn(claims);
        when(userRepository.findByGoogleSubAndIsDeletedFalse("google-sub-3")).thenReturn(Optional.empty());
        when(customerAccountRepository.findByEmailIgnoreCaseAndIsDeletedFalse("delta@factory.vn")).thenReturn(List.of());
        when(customerRepository.findByEmailIgnoreCaseAndActiveTrueAndIsDeletedFalse("delta@factory.vn"))
                .thenReturn(List.of(existingCustomer));
        when(customerAccountRepository.existsByCustomerIdAndActiveTrueAndIsDeletedFalse(existingCustomerId)).thenReturn(false);
        when(userRepository.existsByUsername("delta")).thenReturn(false);
        when(userRepository.saveAndFlush(any(UserEntity.class))).thenAnswer(inv -> {
            UserEntity u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });

        authService.loginWithGoogle(new GoogleLoginRequest("tok", "web"));

        ArgumentCaptor<CustomerAccount> accCaptor = ArgumentCaptor.forClass(CustomerAccount.class);
        verify(customerAccountRepository).save(accCaptor.capture());
        assertEquals(existingCustomerId, accCaptor.getValue().getCustomerId());
        assertEquals("0912345678", accCaptor.getValue().getPhone());
        assertTrue(accCaptor.getValue().isPrimary());
        verify(customerRepository, never()).save(any());
    }

    @Test
    void loginWithGoogle_rejectsNonCustomerAccount() {
        UserEntity staff = UserEntity.builder()
                .username("tech01")
                .googleSub("staff-sub")
                .role(UserRole.TECHNICIAN)
                .status(UserStatus.ACTIVE)
                .build();
        staff.setId(UUID.randomUUID());

        when(googleVerifier.verify("tok")).thenReturn(new GoogleIdTokenVerifierService.GoogleUserClaims(
                "staff-sub", "tech@company.com", true, "Tech", null));
        when(userRepository.findByGoogleSubAndIsDeletedFalse("staff-sub")).thenReturn(Optional.of(staff));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.loginWithGoogle(new GoogleLoginRequest("tok", "web")));
        assertEquals(403, ex.getStatusCode());
    }

    @Test
    void passwordLogin_rejectsPasswordlessGoogleUserWithFriendlyMessage() {
        UserEntity googleUser = UserEntity.builder()
                .username("khachgg")
                .passwordHash(null)
                .googleSub("sub-gg")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .build();
        when(userRepository.findByUsernameAndIsDeletedFalse("khachgg")).thenReturn(Optional.of(googleUser));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> authService.login(new LoginRequest("khachgg", "AnyPass1!", "web")));
        assertEquals(400, ex.getStatusCode());
        assertTrue(ex.getMessage().contains("Google"));
        verify(authenticationManager, never()).authenticate(any());
    }

    @Test
    void linkGoogleAccount_linksToCustomerAndRejectsDuplicateSub() {
        UUID userId = UUID.randomUUID();
        UserEntity customer = UserEntity.builder()
                .username("khach_thuong")
                .passwordHash("hash")
                .fullName("Khach Thuong")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .build();
        customer.setId(userId);

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(customer));
        when(googleVerifier.verify("link-tok")).thenReturn(new GoogleIdTokenVerifierService.GoogleUserClaims(
                "sub-link", "thuong@gmail.com", true, "Khach Thuong", "https://pic"));
        when(userRepository.findByGoogleSubAndIsDeletedFalse("sub-link")).thenReturn(Optional.empty());
        when(customerAccountRepository.findByUserIdAndIsDeletedFalse(userId)).thenReturn(Optional.empty());

        LoginResponse.UserInfo info = authService.linkGoogleAccount(userId, new LinkGoogleAccountRequest("link-tok"));
        assertEquals(true, info.googleLinked());
        assertEquals("thuong@gmail.com", info.email());
        assertEquals("sub-link", customer.getGoogleSub());
    }

    @Test
    void setPassword_setsPasswordForGoogleOnlyUserAndRejectsWhenAlreadyHasPassword() {
        UUID userId = UUID.randomUUID();
        UserEntity googleUser = UserEntity.builder()
                .username("gguser")
                .passwordHash(null)
                .googleSub("sub-1")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .build();
        googleUser.setId(userId);

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(googleUser));
        when(passwordEncoder.encode("StrongPass1")).thenReturn("encoded-strong");

        authService.setPassword(userId, new SetPasswordRequest("StrongPass1", "StrongPass1"));
        assertEquals("encoded-strong", googleUser.getPasswordHash());

        assertThrows(BusinessException.class,
                () -> authService.setPassword(userId, new SetPasswordRequest("Another1A", "Another1A")));
    }

    @Test
    void deleteMyAccount_googleOnlyUser_requiresMatchingGoogleIdTokenAndDeactivatesCustomerAccount() {
        UUID userId = UUID.randomUUID();
        UserEntity googleUser = UserEntity.builder()
                .username("gguser")
                .passwordHash(null)
                .googleSub("sub-del")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .build();
        googleUser.setId(userId);

        CustomerAccount acc = CustomerAccount.builder()
                .userId(userId)
                .customerId(UUID.randomUUID())
                .active(true)
                .build();

        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(googleUser));
        when(customerAccountRepository.findByUserIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(acc));
        when(googleVerifier.verify("del-tok")).thenReturn(new GoogleIdTokenVerifierService.GoogleUserClaims(
                "sub-del", "del@gmail.com", true, "Del User", null));

        // Missing token rejected
        assertThrows(BusinessException.class,
                () -> authService.deleteMyAccount(userId, new DeleteAccountRequest(null, null, "bye")));

        // Valid Google token succeeds
        authService.deleteMyAccount(userId, new DeleteAccountRequest(null, "del-tok", "bye"));
        assertEquals(UserStatus.DELETED, googleUser.getStatus());
        assertFalse(acc.isActive());
        assertTrue(Boolean.TRUE.equals(acc.getIsDeleted()));
        verify(refreshTokenRepository).revokeAllByUserId(userId);
    }
}
