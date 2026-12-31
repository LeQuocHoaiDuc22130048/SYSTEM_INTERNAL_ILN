package com.suachuabientan.system_internal.modules.auth.service;

import com.suachuabientan.system_internal.modules.auth.enums.ApprovalAction;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.common.util.EmployeeCodeGenerator;
import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.modules.auth.entity.RefreshToken;
import com.suachuabientan.system_internal.modules.auth.entity.PasswordResetOtp;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.entity.UserRegistrationRequestEntity;
import com.suachuabientan.system_internal.modules.auth.dto.request.AdminResetPasswordRequest;
import com.suachuabientan.system_internal.modules.auth.dto.request.ApproveUserRequest;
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
import com.suachuabientan.system_internal.modules.auth.dto.response.BulkUpdateUserPermissionsResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.LoginResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.RolePermissionMatrixResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.UserResponse;
import com.suachuabientan.system_internal.modules.auth.dto.response.UserPermissionDetailResponse;
import com.suachuabientan.system_internal.modules.auth.mapper.UserMapper;
import com.suachuabientan.system_internal.modules.auth.repository.RefreshTokenRepository;
import com.suachuabientan.system_internal.modules.auth.repository.PasswordResetOtpRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRegistrationRequestRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerType;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import com.suachuabientan.system_internal.security.service.AuthCacheService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.security.SecureRandom;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {
    private static final SecureRandom OTP_RANDOM = new SecureRandom();

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final UserMapper userMapper;
    private final EmployeeCodeGenerator employeeCodeGenerator;
    private final AuthenticationManager authenticationManager;
    private final JwtUtil jwtUtil;
    private final RefreshTokenRepository refreshTokenRepository;
    private final UserRegistrationRequestRepository userRegistrationRequestRepository;
    private final NotificationService notificationService;
    private final PasswordResetOtpRepository passwordResetOtpRepository;
    private final PasswordResetOtpService passwordResetOtpService;
    private final RbacService rbacService;

    private CustomerRepository customerRepository;
    private CustomerAccountRepository customerAccountRepository;
    private AuthCacheService authCacheService;
    private GoogleIdTokenVerifierService googleIdTokenVerifierService;

    @Autowired(required = false)
    public void setCustomerRepository(CustomerRepository customerRepository) {
        this.customerRepository = customerRepository;
    }

    @Autowired(required = false)
    public void setCustomerAccountRepository(CustomerAccountRepository customerAccountRepository) {
        this.customerAccountRepository = customerAccountRepository;
    }

    @Autowired(required = false)
    public void setAuthCacheService(AuthCacheService authCacheService) {
        this.authCacheService = authCacheService;
    }

    @Autowired(required = false)
    public void setGoogleIdTokenVerifierService(GoogleIdTokenVerifierService googleIdTokenVerifierService) {
        this.googleIdTokenVerifierService = googleIdTokenVerifierService;
    }

    private void evictAuthCache(UserEntity user) {
        if (authCacheService != null && user != null) {
            authCacheService.evictUser(user.getId(), user.getUsername());
        }
    }

    /**
     * Khách hàng tự đăng ký tài khoản — kích hoạt ngay (ACTIVE, role CUSTOMER), không cần duyệt.
     * Nhân viên nội bộ do quản trị viên cấp tài khoản trực tiếp.
     */
    @Transactional
    public UserResponse register(RegisterRequest request) {
        String username = request.username().trim();
        if (userRepository.existsByUsername(username)) {
            throw new BusinessException("Tên đăng nhập '" + username + "' đã tồn tại", 409);
        }

        String fullName = request.fullName().trim();
        String companyName = StringUtils.hasText(request.companyName())
                ? request.companyName().trim()
                : null;
        String phone = request.phone().trim();
        String address = request.address().trim();

        UserEntity user = UserEntity.builder()
                .username(username)
                .passwordHash(passwordEncoder.encode(request.password()))
                .fullName(fullName)
                .phone(phone)
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .faceEnrolled(false)
                .build();

        UserEntity saved = userRepository.saveAndFlush(user);
        rbacService.ensurePrimaryRoleAssigned(saved.getId(), UserRole.CUSTOMER);

        if (customerRepository != null && customerAccountRepository != null) {
            Customer customer = new Customer();
            customer.setCustomerCode("KH-" + UUID.randomUUID().toString().replace("-", ""));
            customer.setCustomerName(companyName != null ? companyName : fullName);
            customer.setType(companyName != null ? CustomerType.COMPANY : CustomerType.INDIVIDUAL);
            customer.setPhone(phone);
            customer.setAddress(address);
            customer.setActive(true);
            Customer savedCustomer = customerRepository.save(customer);

            CustomerAccount account = CustomerAccount.builder()
                    .userId(saved.getId())
                    .customerId(savedCustomer.getId())
                    .contactName(fullName)
                    .phone(phone)
                    .isPrimary(true)
                    .mustChangePassword(false)
                    .active(true)
                    .build();
            customerAccountRepository.save(account);
        }

        log.info("Khách hàng tự đăng ký tài khoản thành công: username={}, fullName={}", saved.getUsername(), fullName);
        return userMapper.toResponse(saved);
    }

    /**
     * Đăng nhập — chỉ tài khoản ACTIVE mới được login (SEC-03).
     */
    @Transactional
    public LoginResponse login(LoginRequest request) {
        userRepository.findByUsernameAndIsDeletedFalse(request.username()).ifPresent(existing -> {
            if (existing.isGoogleLinked() && !existing.hasPassword()) {
                if (!existing.isActive()) {
                    throw new BusinessException(buildLoginBlockMessage(existing.getStatus()), 403);
                }
                throw new BusinessException(
                        "Tài khoản này đang đăng nhập bằng Google và chưa thiết lập mật khẩu. Vui lòng chọn Tiếp tục với Google.",
                        400
                );
            }
        });

        Authentication authentication;
        try {
            authentication = authenticationManager.authenticate(
                    new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(
                            request.username(), request.password()
                    )
            );
        } catch (org.springframework.security.authentication.AccountStatusException ex) {
            UserEntity blockedUser = userRepository.findByUsernameAndIsDeletedFalse(request.username()).orElse(null);
            if (blockedUser != null) {
                throw new BusinessException(buildLoginBlockMessage(blockedUser.getStatus()), 403);
            }
            throw new BusinessException("Tài khoản đã bị tạm khoá. Vui lòng liên hệ Admin.", 403);
        }

        UserEntity user = userRepository.findByUsernameAndIsDeletedFalse(request.username())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));

        if (!user.isActive()) {
            throw new BusinessException(buildLoginBlockMessage(user.getStatus()), 403);
        }

        List<String> permissions;
        if (authentication != null && authentication.getPrincipal() instanceof CustomUserDetails principal
                && principal.getUserId() != null && principal.getUserId().equals(user.getId())) {
            permissions = List.copyOf(principal.getPermissions());
        } else {
            permissions = permissionCodes(user);
        }
        String accessToken = jwtUtil.generateAccessToken(
                user.getId(), user.getUsername(), user.getRole().name(), permissions);
        String refreshToken = jwtUtil.generateRefreshToken(user.getId());
        saveRefreshToken(user.getId(), refreshToken, request.deviceInfo());

        log.info("Đăng nhập thành công: userId={}, role={}", user.getId(), user.getRole());

        return new LoginResponse(
                accessToken, refreshToken, "Bearer", resolveExpiresInSeconds(),
                toUserInfo(user, permissions)
        );
    }

    /**
     * Đăng nhập hoặc tự động tạo tài khoản khách hàng bằng Google ID Token.
     * Chỉ áp dụng cho tài khoản CUSTOMER; tài khoản nội bộ không được phép đăng nhập qua Google.
     */
    @Transactional
    public LoginResponse loginWithGoogle(GoogleLoginRequest request) {
        if (googleIdTokenVerifierService == null) {
            throw new BusinessException("Tính năng đăng nhập bằng Google chưa được kích hoạt trên máy chủ", 503);
        }

        GoogleIdTokenVerifierService.GoogleUserClaims claims = googleIdTokenVerifierService.verify(request.idToken());
        String googleSub = claims.sub();
        String email = claims.email();

        // 1) Đã từng liên kết google_sub
        UserEntity user = userRepository.findByGoogleSubAndIsDeletedFalse(googleSub).orElse(null);
        if (user != null) {
            if (user.getRole() != UserRole.CUSTOMER) {
                throw new BusinessException("Tính năng đăng nhập bằng Google chỉ dành cho tài khoản khách hàng", 403);
            }
            if (!user.isActive()) {
                throw new BusinessException(buildLoginBlockMessage(user.getStatus()), 403);
            }
            verifyOrProvisionCustomerAccountForGoogleUser(user, claims);
            backfillGoogleUserMetadata(user, claims);
            return issueLoginResponseForUser(user, request.deviceInfo());
        }

        // 2) Email khớp duy nhất 1 CustomerAccount (CUSTOMER)
        if (customerAccountRepository != null) {
            List<CustomerAccount> matchedAccounts = customerAccountRepository.findByEmailIgnoreCaseAndIsDeletedFalse(email);
            List<CustomerAccount> customerRoleAccounts = new java.util.ArrayList<>();
            Map<UUID, UserEntity> matchedUsers = new java.util.HashMap<>();
            for (CustomerAccount acc : matchedAccounts) {
                userRepository.findByIdAndIsDeletedFalse(acc.getUserId()).ifPresent(u -> {
                    if (u.getRole() == UserRole.CUSTOMER) {
                        customerRoleAccounts.add(acc);
                        matchedUsers.put(u.getId(), u);
                    }
                });
            }

            if (customerRoleAccounts.size() == 1) {
                CustomerAccount existingAccount = customerRoleAccounts.get(0);
                UserEntity existingUser = matchedUsers.get(existingAccount.getUserId());
                if (!existingAccount.isActive() || !existingUser.isActive()) {
                    throw new BusinessException("Tài khoản khách hàng đã bị khóa. Vui lòng liên hệ hỗ trợ.", 403);
                }
                if (existingUser.isGoogleLinked() && !googleSub.equals(existingUser.getGoogleSub())) {
                    throw new BusinessException("Email này đã được liên kết với một tài khoản Google khác", 409);
                }
                existingUser.setGoogleSub(googleSub);
                backfillGoogleUserMetadata(existingUser, claims);
                evictAuthCache(existingUser);
                log.info("Tự động liên kết tài khoản Google vào CustomerAccount sẵn có: userId={}, email={}",
                        existingUser.getId(), email);
                return issueLoginResponseForUser(existingUser, request.deviceInfo());
            }

            // 3) Chưa có CustomerAccount khớp, kiểm tra khớp duy nhất 1 hồ sơ Customer đang hoạt động
            if (customerRoleAccounts.isEmpty() && customerRepository != null) {
                List<Customer> matchedCustomers = customerRepository.findByEmailIgnoreCaseAndActiveTrueAndIsDeletedFalse(email);
                if (matchedCustomers.size() == 1) {
                    Customer existingCustomer = matchedCustomers.get(0);
                    UserEntity createdUser = createGoogleCustomerUser(claims, existingCustomer.getPhone());
                    boolean alreadyHasActive = customerAccountRepository
                            .existsByCustomerIdAndActiveTrueAndIsDeletedFalse(existingCustomer.getId());
                    CustomerAccount account = CustomerAccount.builder()
                            .userId(createdUser.getId())
                            .customerId(existingCustomer.getId())
                            .contactName(createdUser.getFullName())
                            .phone(existingCustomer.getPhone())
                            .email(email)
                            .isPrimary(!alreadyHasActive)
                            .mustChangePassword(false)
                            .active(true)
                            .build();
                    customerAccountRepository.save(account);
                    log.info("Tạo tài khoản Google gắn vào hồ sơ khách hàng sẵn có: userId={}, customerId={}, email={}",
                            createdUser.getId(), existingCustomer.getId(), email);
                    return issueLoginResponseForUser(createdUser, request.deviceInfo());
                }
            }
        }

        // 4) Không khớp (hoặc email trùng nhiều hồ sơ) -> tạo tài khoản & hồ sơ khách hàng mới độc lập
        UserEntity newUser = createGoogleCustomerUser(claims, null);
        if (customerRepository != null && customerAccountRepository != null) {
            Customer newCustomer = new Customer();
            newCustomer.setCustomerCode("KH-" + UUID.randomUUID().toString().replace("-", ""));
            newCustomer.setCustomerName(newUser.getFullName());
            newCustomer.setType(CustomerType.INDIVIDUAL);
            newCustomer.setEmail(email);
            newCustomer.setActive(true);
            Customer savedCustomer = customerRepository.save(newCustomer);

            CustomerAccount account = CustomerAccount.builder()
                    .userId(newUser.getId())
                    .customerId(savedCustomer.getId())
                    .contactName(newUser.getFullName())
                    .email(email)
                    .isPrimary(true)
                    .mustChangePassword(false)
                    .active(true)
                    .build();
            customerAccountRepository.save(account);
        }

        log.info("Tạo mới tài khoản khách hàng bằng Google thành công: userId={}, username={}, email={}",
                newUser.getId(), newUser.getUsername(), email);
        return issueLoginResponseForUser(newUser, request.deviceInfo());
    }

    /**
     * Liên kết tài khoản Google vào tài khoản khách hàng đang đăng nhập.
     */
    @Transactional
    public LoginResponse.UserInfo linkGoogleAccount(UUID userId, LinkGoogleAccountRequest request) {
        if (googleIdTokenVerifierService == null) {
            throw new BusinessException("Tính năng đăng nhập bằng Google chưa được kích hoạt trên máy chủ", 503);
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));

        if (user.getRole() != UserRole.CUSTOMER) {
            throw new BusinessException("Chỉ tài khoản khách hàng mới có thể liên kết đăng nhập Google", 403);
        }
        if (!user.isActive()) {
            throw new BusinessException(buildLoginBlockMessage(user.getStatus()), 403);
        }

        GoogleIdTokenVerifierService.GoogleUserClaims claims = googleIdTokenVerifierService.verify(request.idToken());
        if (user.isGoogleLinked()) {
            if (claims.sub().equals(user.getGoogleSub())) {
                return toUserInfo(user, permissionCodes(user));
            }
            throw new BusinessException("Tài khoản của bạn đã liên kết với một tài khoản Google khác", 409);
        }

        userRepository.findByGoogleSubAndIsDeletedFalse(claims.sub()).ifPresent(other -> {
            if (!other.getId().equals(userId)) {
                throw new BusinessException("Tài khoản Google này đã được liên kết với tài khoản khách hàng khác", 409);
            }
        });

        user.setGoogleSub(claims.sub());
        user.setEmail(claims.email());
        if (!StringUtils.hasText(user.getAvatarUrl()) && StringUtils.hasText(claims.avatarUrl())) {
            user.setAvatarUrl(claims.avatarUrl());
        }
        userRepository.save(user);
        evictAuthCache(user);

        if (customerAccountRepository != null) {
            customerAccountRepository.findByUserIdAndIsDeletedFalse(userId).ifPresent(acc -> {
                if (!StringUtils.hasText(acc.getEmail())) {
                    acc.setEmail(claims.email());
                    customerAccountRepository.save(acc);
                }
                if (customerRepository != null) {
                    customerRepository.findByIdAndIsDeletedFalse(acc.getCustomerId()).ifPresent(cust -> {
                        if (!StringUtils.hasText(cust.getEmail())) {
                            cust.setEmail(claims.email());
                            customerRepository.save(cust);
                        }
                    });
                }
            });
        }

        log.info("Khách hàng liên kết tài khoản Google thành công: userId={}, email={}", userId, claims.email());
        return toUserInfo(user, permissionCodes(user));
    }

    /**
     * Thiết lập mật khẩu lần đầu cho tài khoản đăng nhập Google chưa có mật khẩu.
     */
    @Transactional
    public void setPassword(UUID userId, SetPasswordRequest request) {
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw new BusinessException("Mật khẩu xác nhận không khớp", 400);
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));

        if (user.hasPassword()) {
            throw new BusinessException("Tài khoản đã có mật khẩu. Vui lòng sử dụng chức năng Đổi mật khẩu.", 400);
        }

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
        evictAuthCache(user);
        log.info("Đã thiết lập mật khẩu cho tài khoản Google: userId={}", userId);
    }

    private UserEntity createGoogleCustomerUser(GoogleIdTokenVerifierService.GoogleUserClaims claims, String phone) {
        String username = generateUniqueGoogleUsername(claims.email());
        String fullName = claims.fullName();
        if (fullName.length() > 100) {
            fullName = fullName.substring(0, 100);
        }

        UserEntity user = UserEntity.builder()
                .username(username)
                .passwordHash(null)
                .googleSub(claims.sub())
                .email(claims.email())
                .fullName(fullName)
                .phone(phone)
                .avatarUrl(claims.avatarUrl())
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .faceEnrolled(false)
                .build();

        UserEntity saved = userRepository.saveAndFlush(user);
        rbacService.ensurePrimaryRoleAssigned(saved.getId(), UserRole.CUSTOMER);
        return saved;
    }

    private String generateUniqueGoogleUsername(String email) {
        String localPart = email.contains("@") ? email.substring(0, email.indexOf('@')) : email;
        String base = localPart.toLowerCase(java.util.Locale.ROOT).replaceAll("[^a-z0-9._-]", "");
        if (base.isBlank()) {
            base = "khach";
        }
        if (base.length() > 38) {
            base = base.substring(0, 38);
        }
        if (!userRepository.existsByUsername(base)) {
            return base;
        }
        for (int i = 0; i < 10; i++) {
            String candidate = base + "_" + String.format("%04d", OTP_RANDOM.nextInt(10_000));
            if (!userRepository.existsByUsername(candidate)) {
                return candidate;
            }
        }
        return "gg_" + UUID.randomUUID().toString().replace("-", "").substring(0, 16);
    }

    private void verifyOrProvisionCustomerAccountForGoogleUser(
            UserEntity user,
            GoogleIdTokenVerifierService.GoogleUserClaims claims) {
        if (customerAccountRepository == null) {
            return;
        }
        CustomerAccount account = customerAccountRepository.findByUserIdAndIsDeletedFalse(user.getId()).orElse(null);
        if (account != null) {
            if (!account.isActive()) {
                throw new BusinessException("Tài khoản khách hàng đã bị khóa. Vui lòng liên hệ hỗ trợ.", 403);
            }
            if (!StringUtils.hasText(account.getEmail())) {
                account.setEmail(claims.email());
                customerAccountRepository.save(account);
            }
            return;
        }
        if (customerRepository != null) {
            Customer newCustomer = new Customer();
            newCustomer.setCustomerCode("KH-" + UUID.randomUUID().toString().replace("-", ""));
            newCustomer.setCustomerName(user.getFullName());
            newCustomer.setType(CustomerType.INDIVIDUAL);
            newCustomer.setPhone(user.getPhone());
            newCustomer.setEmail(claims.email());
            newCustomer.setActive(true);
            Customer savedCustomer = customerRepository.save(newCustomer);

            CustomerAccount created = CustomerAccount.builder()
                    .userId(user.getId())
                    .customerId(savedCustomer.getId())
                    .contactName(user.getFullName())
                    .phone(user.getPhone())
                    .email(claims.email())
                    .isPrimary(true)
                    .mustChangePassword(false)
                    .active(true)
                    .build();
            customerAccountRepository.save(created);
        }
    }

    private void backfillGoogleUserMetadata(UserEntity user, GoogleIdTokenVerifierService.GoogleUserClaims claims) {
        boolean changed = false;
        if (!StringUtils.hasText(user.getEmail())) {
            user.setEmail(claims.email());
            changed = true;
        }
        if (!StringUtils.hasText(user.getAvatarUrl()) && StringUtils.hasText(claims.avatarUrl())) {
            user.setAvatarUrl(claims.avatarUrl());
            changed = true;
        }
        if (changed) {
            userRepository.save(user);
        }
    }

    private LoginResponse issueLoginResponseForUser(UserEntity user, String deviceInfo) {
        List<String> permissions = permissionCodes(user);
        String accessToken = jwtUtil.generateAccessToken(
                user.getId(), user.getUsername(), user.getRole().name(), permissions);
        String refreshToken = jwtUtil.generateRefreshToken(user.getId());
        saveRefreshToken(user.getId(), refreshToken, StringUtils.hasText(deviceInfo) ? deviceInfo : "google-oauth");
        return new LoginResponse(
                accessToken,
                refreshToken,
                "Bearer",
                resolveExpiresInSeconds(),
                toUserInfo(user, permissions)
        );
    }

    /**
     * Refresh token — kiểm tra refresh token hợp lệ và chưa hết hạn, sau đó cấp mới access token (SEC-03).
     */
    @Transactional
    public LoginResponse refreshToken(RefreshTokenRequest request) {
        String rawToken = request.refreshToken();

        if (!jwtUtil.isTokenValid(rawToken) || !jwtUtil.isRefreshToken(rawToken))
            throw new BusinessException("Refresh token không hợp lệ hoặc đã hết hạn", 401);

        String tokenHash = jwtUtil.hashToken(rawToken);
        RefreshToken storedToken = refreshTokenRepository.findByTokenHashAndRevokedFalse(tokenHash)
                .orElseThrow(() -> new BusinessException("Refresh token không hợp lệ hoặc đã bị thu hồi", 401));

        if (!storedToken.isValid()) throw new BusinessException("Refresh token đã hết hạn", 401);

        UUID userId = jwtUtil.extractUserId(rawToken);

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));

        if (!user.isActive())
            throw new BusinessException("Tài khoản đã bị khóa", 403);

        storedToken.revoke();
        refreshTokenRepository.save(storedToken);

        List<String> permissions = permissionCodes(user);
        String newAccessToken = jwtUtil.generateAccessToken(
                user.getId(), user.getUsername(), user.getRole().name(), permissions);

        String newRefreshToken = jwtUtil.generateRefreshToken(user.getId());
        saveRefreshToken(user.getId(), newRefreshToken, storedToken.getDeviceInfo());

        return buildLoginResponse(newAccessToken, newRefreshToken, user);
    }

    @Transactional
    public void requestPasswordResetOtp(RequestPasswordResetOtpRequest request) {
        UserEntity user = findPasswordResetUser(request.username(), request.phone());
        passwordResetOtpRepository.invalidateActiveForUser(user.getId());

        String otpCode = String.format("%06d", OTP_RANDOM.nextInt(1_000_000));
        passwordResetOtpRepository.save(PasswordResetOtp.builder()
                .userId(user.getId())
                .codeHash(passwordEncoder.encode(otpCode))
                .expiresAt(Instant.now().plus(5, ChronoUnit.MINUTES))
                .attempts(0)
                .used(false)
                .createdAt(Instant.now())
                .build());

        notificationService.sendToUser(
                user.getId(),
                NotificationType.PASSWORD_RESET_OTP,
                "Ma xac minh dat lai mat khau",
                "Ma OTP cua ban la " + otpCode + ". Ma co hieu luc trong 5 phut.",
                "PASSWORD_RESET",
                user.getId().toString(),
                true);
        log.info("Password reset OTP issued for userId={}", user.getId());
    }

    @Transactional
    public void forgotPassword(ForgotPasswordRequest request) {
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw new BusinessException("Mat khau xac nhan khong khop", 400);
        }

        UserEntity user = findPasswordResetUser(request.username(), request.phone());
        PasswordResetOtp otp = passwordResetOtpRepository
                .findFirstByUserIdAndUsedFalseOrderByCreatedAtDesc(user.getId())
                .orElseThrow(() -> new BusinessException("Vui long yeu cau ma OTP moi", 400));

        if (!otp.isUsable()) {
            throw new BusinessException("Ma OTP khong con hieu luc. Vui long yeu cau ma moi", 400);
        }

        if (!passwordEncoder.matches(request.otp(), otp.getCodeHash())) {
            passwordResetOtpService.recordFailedAttempt(otp.getId());
            throw new BusinessException("Ma OTP khong dung", 400);
        }

        otp.setUsed(true);
        passwordResetOtpRepository.save(otp);
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
        refreshTokenRepository.revokeAllByUserId(user.getId());
        evictAuthCache(user);
        log.info("Forgot password: reset password and revoked sessions for userId={}", user.getId());
    }

    @Transactional
    public void changePassword(UUID userId, ChangePasswordRequest request) {
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw new BusinessException("Mat khau xac nhan khong khop", 400);
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Khong tim thay nguoi dung"));

        if (user.isGoogleLinked() && !user.hasPassword()) {
            throw new BusinessException("Tài khoản chưa thiết lập mật khẩu. Vui lòng sử dụng chức năng Thiết lập mật khẩu.", 400);
        }

        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw new BusinessException("Mat khau hien tai khong dung", 400);
        }

        if (passwordEncoder.matches(request.newPassword(), user.getPasswordHash())) {
            throw new BusinessException("Mat khau moi phai khac mat khau hien tai", 400);
        }

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
        refreshTokenRepository.revokeAllByUserId(user.getId());
        notificationService.clearDeviceToken(user.getId());
        evictAuthCache(user);
        log.info("Changed password and revoked sessions for userId={}", user.getId());
    }

    /**
     * Super Admin đặt lại mật khẩu cho nhân viên.
     */
    @Transactional
    public void adminResetPassword(UUID targetUserId, AdminResetPasswordRequest request, UUID performedByUserId) {
        if (!request.newPassword().equals(request.confirmPassword())) {
            throw new BusinessException("Mật khẩu xác nhận không khớp", 400);
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + targetUserId));

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);

        // Thu hồi toàn bộ refresh token và xóa device token để bắt buộc đăng nhập lại
        refreshTokenRepository.revokeAllByUserId(user.getId());
        notificationService.clearDeviceToken(user.getId());
        evictAuthCache(user);

        log.info("Super Admin đặt lại mật khẩu cho nhân viên thành công: targetUserId={}, username={}, performedBy={}",
                user.getId(), user.getUsername(), performedByUserId);
    }

    private UserEntity findPasswordResetUser(String username, String phone) {
        UserEntity user = userRepository.findByUsernameAndIsDeletedFalse(username)
                .orElseThrow(() -> new ResourceNotFoundException("Khong tim thay nguoi dung"));

        if (user.getStatus() != null && !user.isActive()) {
            throw new BusinessException("Tài khoản chưa được kích hoạt hoặc đang bị tạm khóa", 403);
        }

        if (user.isGoogleLinked() && !user.hasPassword()) {
            throw new BusinessException("Tài khoản này đang đăng nhập bằng Google và chưa có mật khẩu. Vui lòng đăng nhập bằng Google.", 400);
        }

        if (user.getPhone() == null || !user.getPhone().equals(phone)) {
            throw new BusinessException("So dien thoai xac minh khong dung", 400);
        }
        return user;
    }


    /**
     * Logout — revoke refresh token hiện tại.
     */
    @Transactional
    public void logout(String rawRefreshToken) {
        String tokenHash = jwtUtil.hashToken(rawRefreshToken);
        refreshTokenRepository.findByTokenHashAndRevokedFalse(tokenHash).
                ifPresent(t -> {
                    t.revoke();
                    refreshTokenRepository.save(t);
                    notificationService.clearDeviceToken(t.getUserId());
                    log.info("Logout: revoke tokenid={}", t.getId());
                });
    }

    /**
     * Logout tất cả thiết bị — revoke toàn bộ refresh token của user.
     */

    @Transactional
    public void logoutAllDevices(UUID userId) {
        refreshTokenRepository.revokeAllByUserId(userId);
        notificationService.clearDeviceToken(userId);
        log.info("Logout all devices: userId={}", userId);
    }

    // ── Approve / Reject ──────────────────────────────────────────────────

    /**
     * Duyệt hoặc từ chối tài khoản nhân viên.
     * Chỉ ADMIN và MANAGER mới có quyền — kiểm tra tại Controller qua @PreAuthorize.
     */
    @Transactional
    public UserResponse processUserApproval(UUID targetUserId, ApproveUserRequest request, UUID reviewerUserId) {
        UserEntity target = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng " + targetUserId));

        if (!target.isPending()) throw new BusinessException("Tài khoản không ở trạng thái chờ duyệt");

        boolean approved = request.action() == ApprovalAction.APPROVE;
        if (approved) {
            target.approve(reviewerUserId);
            rbacService.ensurePrimaryRoleAssigned(target.getId(), target.getRole());
            log.info("Process user approval: userId={}", targetUserId);
        } else {
            if (!StringUtils.hasText(request.note())) throw new BusinessException("Lý do từ chối không được để trống");

            target.reject(reviewerUserId, request.note());
            log.info("Từ chối tài khoản: userId={}, rejectedBy={}, reason={}", targetUserId, reviewerUserId, request.note());
        }

        //ghi vào history
        UserRegistrationRequestEntity history = UserRegistrationRequestEntity.builder()
                .userId(targetUserId)
                .action(request.action().name())
                .reviewedBy(reviewerUserId)
                .note(request.note())
                .reviewedAt(Instant.now())
                .build();

        userRegistrationRequestRepository.save(history);

        UserEntity saved = userRepository.save(target);
        evictAuthCache(saved);
        notifyAccountDecision(saved, approved);
        return userMapper.toResponse(saved);
    }

    // ── Query ─────────────────────────────────────────────────────────────

    /**
     * Danh sách tài khoản đang chờ duyệt — phân trang (SEC-03).
     */
    @Transactional(readOnly = true)
    public Page<UserResponse> getPendingUsers(Pageable pageable) {
        return userRepository.findByStatusAndIsDeletedFalse(UserStatus.PENDING_APPROVAL, pageable)
                .map(userMapper::toResponse);
    }

    @Transactional
    public void deleteMyAccount(UUID userId, DeleteAccountRequest request) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));

        // SUPER_ADMIN không được phép tự xóa trên app để tránh mất quyền quản trị tối cao
        if (UserRole.SUPER_ADMIN.equals(user.getRole())) {
            throw new BusinessException(
                    "Tài khoản Quản trị viên tối cao (SUPER_ADMIN) không thể tự xóa qua ứng dụng di động. Vui lòng liên hệ quản trị hệ thống.",
                    400
            );
        }

        if (user.isGoogleLinked() && !user.hasPassword()) {
            if (!StringUtils.hasText(request.googleIdToken()) || googleIdTokenVerifierService == null) {
                throw new BusinessException("Vui lòng xác thực lại bằng tài khoản Google đã liên kết để xóa tài khoản", 400);
            }
            GoogleIdTokenVerifierService.GoogleUserClaims claims = googleIdTokenVerifierService.verify(request.googleIdToken());
            if (!user.getGoogleSub().equals(claims.sub())) {
                throw new BusinessException("Tài khoản Google xác thực không khớp với tài khoản hiện tại", 403);
            }
        } else {
            boolean verifiedByPassword = StringUtils.hasText(request.password())
                    && passwordEncoder.matches(request.password(), user.getPasswordHash());
            boolean verifiedByGoogle = !verifiedByPassword
                    && user.isGoogleLinked()
                    && StringUtils.hasText(request.googleIdToken())
                    && googleIdTokenVerifierService != null
                    && user.getGoogleSub().equals(googleIdTokenVerifierService.verify(request.googleIdToken()).sub());
            if (!verifiedByPassword && !verifiedByGoogle) {
                throw new BusinessException("Mật khẩu xác nhận không chính xác", 400);
            }
        }

        // Thực hiện quy trình bảo mật: soft-delete, thu hồi token, xóa dữ liệu nhạy cảm
        user.softDelete(userId);
        user.setStatus(UserStatus.DELETED);
        user.setDeviceToken(null);
        user.setFaceEncoding(null);
        user.setFaceEnrolled(false);
        user.setFaceVerifiedBy(null);
        userRepository.save(user);

        if (customerAccountRepository != null) {
            customerAccountRepository.findByUserIdAndIsDeletedFalse(userId).ifPresent(acc -> {
                acc.setActive(false);
                acc.softDelete(userId);
                customerAccountRepository.save(acc);
            });
        }

        refreshTokenRepository.revokeAllByUserId(user.getId());
        evictAuthCache(user);

        log.warn("Tài khoản đã tự yêu cầu xóa và vô hiệu hóa thành công: userId={}, username={}, reason={}",
                user.getId(), user.getUsername(), request.reason());
    }

    @Transactional
    public void deleteUser(UUID targetUserId, UUID performedByUserId) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException(STR."Không tìm thấy nhân viên: \{targetUserId}"));

        // Soft delete — không xóa thật (DB rules)
        user.softDelete(performedByUserId);
        user.setStatus(UserStatus.DELETED);
        user.setDeviceToken(null);
        user.setFaceEncoding(null);
        user.setFaceEnrolled(false);
        user.setFaceVerifiedBy(null);
        userRepository.save(user);

        refreshTokenRepository.revokeAllByUserId(targetUserId);
        evictAuthCache(user);
        log.info("Xoá tài khoản (soft): userId={}, by={}", targetUserId, performedByUserId);
    }

    // ── User management ───────────────────────────────────────────────────

    /**
     * Tạo tài khoản hệ thống cho người dùng nội bộ (nhân viên công ty) — kích hoạt ngay (ACTIVE).
     * Chỉ SUPER_ADMIN và ADMIN được thực hiện; chỉ SUPER_ADMIN được tạo vai trò ADMIN / SUPER_ADMIN.
     */
    @Transactional
    public UserResponse createSystemUser(CreateSystemUserRequest request, UUID performedByUserId) {
        UserEntity actor = userRepository.findByIdAndIsDeletedFalse(performedByUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người thực hiện"));

        if (actor.getRole() != UserRole.SUPER_ADMIN
                && actor.getRole() != UserRole.ADMIN
                && !rbacService.getPermissionCodes(performedByUserId).contains("ACCOUNT_CREATE")) {
            throw new BusinessException("Bạn không có quyền tạo tài khoản hệ thống", 403);
        }

        UserRole targetRole;
        try {
            targetRole = UserRole.valueOf(request.role().trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BusinessException("Vai trò không hợp lệ: " + request.role(), 400);
        }

        if (targetRole == UserRole.CUSTOMER) {
            throw new BusinessException(
                    "Không thể tạo tài khoản khách hàng (CUSTOMER) tại đây. Vui lòng sử dụng mục quản lý khách hàng.",
                    400
            );
        }

        if (actor.getRole() != UserRole.SUPER_ADMIN
                && (targetRole == UserRole.SUPER_ADMIN || targetRole == UserRole.ADMIN)) {
            throw new BusinessException(
                    "Chỉ SUPER_ADMIN mới có quyền tạo tài khoản với vai trò " + targetRole.name(),
                    403
            );
        }

        String username = request.username().trim();
        if (userRepository.existsByUsername(username)) {
            throw new BusinessException("Tên đăng nhập '" + username + "' đã tồn tại", 409);
        }

        String fullName = request.fullName().trim();
        String department = trimToNull(request.department());
        String phone = trimToNull(request.phone());
        String address = trimToNull(request.address());
        String customEmployeeCode = trimToNull(request.employeeCode());

        String employeeCode;
        if (customEmployeeCode != null) {
            if (userRepository.existsByEmployeeCode(customEmployeeCode)) {
                throw new BusinessException("Mã nhân viên '" + customEmployeeCode + "' đã tồn tại", 409);
            }
            employeeCode = customEmployeeCode;
        } else {
            employeeCode = employeeCodeGenerator.generate(department);
        }

        UserEntity user = UserEntity.builder()
                .username(username)
                .passwordHash(passwordEncoder.encode(request.password()))
                .fullName(fullName)
                .employeeCode(employeeCode)
                .department(department)
                .phone(phone)
                .address(address)
                .role(targetRole)
                .status(UserStatus.ACTIVE)
                .approvedBy(performedByUserId)
                .approvedAt(Instant.now())
                .faceEnrolled(false)
                .build();

        UserEntity saved = userRepository.saveAndFlush(user);
        rbacService.ensurePrimaryRoleAssigned(saved.getId(), targetRole);

        log.info("Tạo tài khoản hệ thống thành công: userId={}, username={}, employeeCode={}, role={}, by={}",
                saved.getId(), saved.getUsername(), employeeCode, targetRole, performedByUserId);
        return userMapper.toResponse(saved);
    }

    private String trimToNull(String value) {
        if (!StringUtils.hasText(value)) {
            return null;
        }
        return value.trim();
    }

    /**
     * Danh sách tất cả user (có filter keyword & role) — chỉ ADMIN+ mới được xem.
     */
    @Transactional(readOnly = true)
    public Page<UserResponse> getUsers(String keyword, Pageable pageable) {
        return getUsers(keyword, null, pageable);
    }

    @Transactional(readOnly = true)
    public Page<UserResponse> getUsers(String keyword, String role, Pageable pageable) {
        if (StringUtils.hasText(role)) {
            return userRepository.searchAccountsByRole(keyword, role.trim(), pageable).map(userMapper::toResponse);
        }
        return userRepository.searchAccounts(keyword, pageable).map(userMapper::toResponse);
    }

    /**
     * Đổi role của user — chỉ SUPER_ADMIN mới có quyền.
     */
    @Transactional
    public UserResponse updateUserRole(UUID targetUserId, String newRoleStr, UUID performedByUserId) {
        UserRole newRole;
        try {
            newRole = UserRole.valueOf(newRoleStr.toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BusinessException("Role không hợp lệ: " + newRoleStr, 400);
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + targetUserId));

        if (targetUserId.equals(performedByUserId)) {
            throw new BusinessException("Không thể tự đổi role của bản thân", 400);
        }

        if (user.getRole() == UserRole.CUSTOMER || newRole == UserRole.CUSTOMER) {
            throw new BusinessException("Không thể chuyển đổi giữa tài khoản khách hàng (CUSTOMER) và tài khoản nội bộ", 400);
        }

        user.setRole(newRole);
        rbacService.updateRole(targetUserId, newRole);
        UserEntity saved = userRepository.save(user);
        evictAuthCache(saved);
        log.info("Cập nhật role: userId={}, newRole={}, by={}", targetUserId, newRole, performedByUserId);
        return userMapper.toResponse(saved);
    }

    /**
     * Suspend hoặc Activate tài khoản — ADMIN+ mới có quyền.
     */
    @Transactional
    public UserResponse updateUserStatus(UUID targetUserId, String action, UUID performedByUserId) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + targetUserId));

        if (targetUserId.equals(performedByUserId)) {
            throw new BusinessException("Không thể tự thay đổi trạng thái tài khoản của bản thân", 400);
        }
        if (user.getRole() == UserRole.SUPER_ADMIN) {
            throw new BusinessException("Không thể thay đổi trạng thái SUPER_ADMIN", 403);
        }

        switch (action.toUpperCase()) {
            case "SUSPEND" -> {
                user.suspend();
                refreshTokenRepository.revokeAllByUserId(user.getId());
                if (notificationService != null) {
                    notificationService.clearDeviceToken(user.getId());
                }
                log.info("Tạm khóa tài khoản: userId={}, by={}", targetUserId, performedByUserId);
            }
            case "ACTIVATE" -> {
                user.activate();
                log.info("Kích hoạt tài khoản: userId={}, by={}", targetUserId, performedByUserId);
            }
            default -> throw new BusinessException("Action không hợp lệ: " + action + ". Dùng SUSPEND hoặc ACTIVATE", 400);
        }

        UserEntity saved = userRepository.save(user);
        evictAuthCache(saved);
        return userMapper.toResponse(saved);
    }

    /**
     * Lấy chi tiết permissions của user (từng quyền, nguồn gốc, override).
     */
    @Transactional(readOnly = true)
    public List<UserPermissionDetailResponse> getUserPermissions(UUID targetUserId) {
        UserEntity target = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + targetUserId));

        return rbacService.getUserPermissionDetails(targetUserId).stream()
                .filter(row -> target.getRole() == UserRole.CUSTOMER
                        || !"CUSTOMER_PORTAL_VIEW".equals(row.get("code")))
                .map(row -> {
                    boolean fromRole = Boolean.TRUE.equals(row.get("from_role"));
                    Boolean overrideGranted = (Boolean) row.get("override_granted");

                    boolean effective;
                    if (target.getRole() == UserRole.SUPER_ADMIN) {
                        effective = true;
                        fromRole = true;
                        overrideGranted = null;
                    } else if (overrideGranted != null) {
                        effective = overrideGranted;
                    } else {
                        effective = fromRole;
                    }

                    return new UserPermissionDetailResponse(
                            (String) row.get("code"),
                            (String) row.get("name"),
                            (String) row.get("module"),
                            (String) row.get("description"),
                            fromRole,
                            overrideGranted,
                            effective
                    );
                })
                .toList();
    }

    /**
     * Cập nhật permission overrides của user.
     */
    @Transactional
    public List<UserPermissionDetailResponse> updateUserPermissions(
            UUID targetUserId,
            Map<String, Boolean> overrides,
            UUID performedByUserId) {

        UserEntity target = userRepository.findByIdAndIsDeletedFalse(targetUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + targetUserId));

        if (targetUserId.equals(performedByUserId)) {
            throw new BusinessException("Không thể tự thay đổi quyền của bản thân", 400);
        }

        if (target.getRole() == UserRole.SUPER_ADMIN) {
            throw new BusinessException("Không thể thay đổi quyền của SUPER_ADMIN", 403);
        }
        if (target.getRole() != UserRole.CUSTOMER
                && Boolean.TRUE.equals(overrides.get("CUSTOMER_PORTAL_VIEW"))) {
            throw new BusinessException("Quyền CUSTOMER_PORTAL_VIEW chỉ áp dụng cho tài khoản khách hàng", 400);
        }
        UserEntity actor = userRepository.findByIdAndIsDeletedFalse(performedByUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người thực hiện"));
        if (actor.getRole() != UserRole.SUPER_ADMIN) {
            var actorPermissions = rbacService.getPermissionCodes(performedByUserId);
            if (!actorPermissions.contains(overrides.isEmpty() ? "PERMISSION_RESET" : "PERMISSION_UPDATE")) {
                throw new BusinessException("Bạn không có quyền quản trị phân quyền", 403);
            }
            for (var entry : overrides.entrySet()) {
                if (Boolean.TRUE.equals(entry.getValue()) &&
                        (!actorPermissions.contains(entry.getKey()) || java.util.Set.of("PERMISSION_UPDATE", "PERMISSION_RESET").contains(entry.getKey()))) {
                    throw new BusinessException("Không thể cấp quyền vượt quá quyền của người thực hiện", 403);
                }
            }
        }

        var previousPermissions = new java.util.HashSet<>(rbacService.getPermissionCodes(targetUserId));
        rbacService.setUserPermissionOverrides(targetUserId, overrides, performedByUserId);
        var effectivePermissions = rbacService.getPermissionCodes(targetUserId);
        if (actor.getRole() != UserRole.SUPER_ADMIN) {
            var gained = new java.util.HashSet<>(effectivePermissions);
            gained.removeAll(previousPermissions);
            if ((gained.contains("PERMISSION_UPDATE") || gained.contains("PERMISSION_RESET")) || !rbacService.getPermissionCodes(performedByUserId).containsAll(gained)) {
                throw new BusinessException("Không thể khôi phục quyền vượt quá quyền của người thực hiện", 403);
            }
        }
        log.info("Cập nhật permissions: userId={}, overrides={}, before={}, after={}, by={}",
                targetUserId, overrides, previousPermissions, effectivePermissions, performedByUserId);

        return getUserPermissions(targetUserId);
    }

    /**
     * Ma trận quyền mặc định của các vai trò nội bộ (đọc trực tiếp từ DB).
     */
    @Transactional(readOnly = true)
    public RolePermissionMatrixResponse getRolePermissionMatrix() {
        List<RolePermissionMatrixResponse.PermissionCatalogItem> catalog = rbacService
                .getAssignableInternalPermissions()
                .stream()
                .map(row -> new RolePermissionMatrixResponse.PermissionCatalogItem(
                        (String) row.get("code"),
                        (String) row.get("name"),
                        (String) row.get("module"),
                        (String) row.get("description")
                ))
                .toList();

        List<String> allCodes = catalog.stream()
                .map(RolePermissionMatrixResponse.PermissionCatalogItem::code)
                .toList();
        Map<String, List<String>> rolePerms = rbacService.getRolePermissionMatrix();
        Map<String, Long> userCounts = rbacService.getRoleUserCounts();

        List<UserRole> internalRoles = List.of(
                UserRole.SUPER_ADMIN,
                UserRole.ADMIN,
                UserRole.MANAGER,
                UserRole.TECHNICIAN,
                UserRole.WAREHOUSE,
                UserRole.EMPLOYEE,
                UserRole.ATTENDANCE
        );

        List<RolePermissionMatrixResponse.RolePermissionEntry> roles = internalRoles.stream()
                .map(role -> {
                    String code = role.name();
                    List<String> codes = role == UserRole.SUPER_ADMIN
                            ? allCodes
                            : rolePerms.getOrDefault(code, List.of());
                    return new RolePermissionMatrixResponse.RolePermissionEntry(
                            code,
                            code,
                            role != UserRole.SUPER_ADMIN,
                            userCounts.getOrDefault(code, 0L),
                            codes
                    );
                })
                .toList();

        return new RolePermissionMatrixResponse(catalog, roles);
    }

    /**
     * Cập nhật tập quyền mặc định theo Role — chỉ SUPER_ADMIN.
     * Tất cả tài khoản thuộc Role sẽ tự động kế thừa (vẫn giữ nguyên override riêng của từng user).
     */
    @Transactional
    public RolePermissionMatrixResponse updateRolePermissions(
            String roleCodeRaw,
            java.util.Set<String> permissionCodes,
            UUID performedByUserId) {
        UserEntity actor = userRepository.findByIdAndIsDeletedFalse(performedByUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người thực hiện"));
        if (actor.getRole() != UserRole.SUPER_ADMIN) {
            throw new BusinessException("Chỉ SUPER_ADMIN mới được sửa quyền mặc định theo vai trò", 403);
        }

        UserRole targetRole;
        try {
            targetRole = UserRole.valueOf(roleCodeRaw.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BusinessException("Vai trò không hợp lệ: " + roleCodeRaw, 400);
        }

        if (targetRole == UserRole.SUPER_ADMIN || targetRole == UserRole.CUSTOMER) {
            throw new BusinessException("Không thể chỉnh sửa quyền mặc định của vai trò " + targetRole.name(), 400);
        }

        java.util.Set<String> cleanedCodes = permissionCodes == null
                ? java.util.Set.of()
                : permissionCodes.stream()
                        .filter(StringUtils::hasText)
                        .map(String::trim)
                        .collect(java.util.stream.Collectors.toCollection(java.util.LinkedHashSet::new));

        rbacService.setRolePermissions(targetRole.name(), cleanedCodes);
        log.info("Cập nhật quyền mặc định cho role {}: count={}, by={}",
                targetRole.name(), cleanedCodes.size(), performedByUserId);

        return getRolePermissionMatrix();
    }

    /**
     * Phân quyền hàng loạt cho nhiều tài khoản nội bộ trong một giao dịch:
     *  - OVERRIDE: áp dụng cùng một tập GRANT/DENY/INHERIT overrides cho tất cả tài khoản đã chọn.
     *  - RESET_ALL: xóa toàn bộ override riêng, đưa tất cả tài khoản đã chọn về mặc định theo Role.
     *  - COPY_FROM_USER: sao chép tập quyền hiệu lực từ 1 tài khoản mẫu sang tất cả tài khoản đã chọn.
     */
    @Transactional
    public BulkUpdateUserPermissionsResponse bulkUpdateUserPermissions(
            BulkUpdateUserPermissionsRequest request,
            UUID performedByUserId) {
        UserEntity actor = userRepository.findByIdAndIsDeletedFalse(performedByUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người thực hiện"));

        String mode = request.mode() == null ? "" : request.mode().trim().toUpperCase();
        if (!java.util.Set.of("OVERRIDE", "RESET_ALL", "COPY_FROM_USER").contains(mode)) {
            throw new BusinessException("Chế độ phân quyền không hợp lệ: " + request.mode(), 400);
        }

        boolean isSuperAdmin = actor.getRole() == UserRole.SUPER_ADMIN;
        List<String> actorPermissions = isSuperAdmin ? List.of() : rbacService.getPermissionCodes(performedByUserId);
        if (!isSuperAdmin) {
            String requiredPerm = "RESET_ALL".equals(mode) ? "PERMISSION_RESET" : "PERMISSION_UPDATE";
            if (!actorPermissions.contains(requiredPerm)) {
                throw new BusinessException("Bạn không có quyền quản trị phân quyền hàng loạt", 403);
            }
        }

        Map<String, Boolean> overridePayload = request.overrides();
        if ("OVERRIDE".equals(mode)) {
            if (overridePayload == null || overridePayload.isEmpty()) {
                throw new BusinessException("Vui lòng chọn ít nhất một quyền để áp dụng hàng loạt", 400);
            }
            if (Boolean.TRUE.equals(overridePayload.get("CUSTOMER_PORTAL_VIEW"))) {
                throw new BusinessException("Quyền CUSTOMER_PORTAL_VIEW chỉ áp dụng cho tài khoản khách hàng", 400);
            }
            if (!isSuperAdmin) {
                for (var entry : overridePayload.entrySet()) {
                    if (Boolean.TRUE.equals(entry.getValue())
                            && (!actorPermissions.contains(entry.getKey())
                            || java.util.Set.of("PERMISSION_UPDATE", "PERMISSION_RESET").contains(entry.getKey()))) {
                        throw new BusinessException("Không thể cấp quyền vượt quá quyền của người thực hiện", 403);
                    }
                }
            }
        }

        java.util.Set<String> sourceEffective = null;
        List<String> allAssignableCodes = null;
        Map<String, java.util.Set<String>> roleDefaultsCache = new java.util.HashMap<>();
        if ("COPY_FROM_USER".equals(mode)) {
            if (request.sourceUserId() == null) {
                throw new BusinessException("Vui lòng chọn tài khoản mẫu để sao chép quyền", 400);
            }
            UserEntity sourceUser = userRepository.findByIdAndIsDeletedFalse(request.sourceUserId())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy tài khoản mẫu"));
            if (sourceUser.getRole() == UserRole.CUSTOMER) {
                throw new BusinessException("Không thể sao chép quyền từ tài khoản khách hàng", 400);
            }
            allAssignableCodes = rbacService.getAssignableInternalPermissions().stream()
                    .map(row -> (String) row.get("code"))
                    .toList();
            sourceEffective = sourceUser.getRole() == UserRole.SUPER_ADMIN
                    ? new java.util.LinkedHashSet<>(allAssignableCodes)
                    : rbacService.getPermissionCodes(sourceUser.getId()).stream()
                            .filter(c -> !"CUSTOMER_PORTAL_VIEW".equals(c))
                            .collect(java.util.stream.Collectors.toCollection(java.util.LinkedHashSet::new));
        }

        List<UUID> uniqueUserIds = request.userIds().stream().distinct().toList();
        List<UUID> updatedIds = new java.util.ArrayList<>();
        List<BulkUpdateUserPermissionsResponse.SkippedUserItem> skipped = new java.util.ArrayList<>();

        for (UUID targetUserId : uniqueUserIds) {
            if (targetUserId == null) {
                continue;
            }
            UserEntity target = userRepository.findByIdAndIsDeletedFalse(targetUserId).orElse(null);
            if (target == null) {
                skipped.add(new BulkUpdateUserPermissionsResponse.SkippedUserItem(
                        targetUserId, "Không xác định", "Tài khoản không tồn tại"));
                continue;
            }
            if (targetUserId.equals(performedByUserId)) {
                skipped.add(new BulkUpdateUserPermissionsResponse.SkippedUserItem(
                        targetUserId, target.getFullName(), "Không thể tự thay đổi quyền của bản thân"));
                continue;
            }
            if (target.getRole() == UserRole.SUPER_ADMIN) {
                skipped.add(new BulkUpdateUserPermissionsResponse.SkippedUserItem(
                        targetUserId, target.getFullName(), "Không thể thay đổi quyền SUPER_ADMIN"));
                continue;
            }
            if (target.getRole() == UserRole.CUSTOMER) {
                skipped.add(new BulkUpdateUserPermissionsResponse.SkippedUserItem(
                        targetUserId, target.getFullName(), "Tài khoản khách hàng không áp dụng phân quyền nội bộ"));
                continue;
            }
            if ("COPY_FROM_USER".equals(mode) && targetUserId.equals(request.sourceUserId())) {
                skipped.add(new BulkUpdateUserPermissionsResponse.SkippedUserItem(
                        targetUserId, target.getFullName(), "Là tài khoản mẫu đang sao chép"));
                continue;
            }

            var previousPermissions = isSuperAdmin
                    ? java.util.Set.<String>of()
                    : new java.util.HashSet<>(rbacService.getPermissionCodes(targetUserId));

            if ("RESET_ALL".equals(mode)) {
                rbacService.clearUserPermissionOverrides(targetUserId);
            } else if ("OVERRIDE".equals(mode)) {
                rbacService.setUserPermissionOverrides(targetUserId, overridePayload, performedByUserId);
            } else {
                java.util.Set<String> targetRolePerms = roleDefaultsCache.computeIfAbsent(
                        target.getRole().name(),
                        rbacService::getRolePermissionCodes
                );
                Map<String, Boolean> computedOverrides = new java.util.LinkedHashMap<>();
                for (String code : allAssignableCodes) {
                    boolean want = sourceEffective.contains(code);
                    boolean fromRole = targetRolePerms.contains(code);
                    if (want == fromRole) {
                        computedOverrides.put(code, null);
                    } else {
                        computedOverrides.put(code, want);
                    }
                }
                rbacService.setUserPermissionOverrides(targetUserId, computedOverrides, performedByUserId);
            }

            if (!isSuperAdmin) {
                var gained = new java.util.HashSet<>(rbacService.getPermissionCodes(targetUserId));
                gained.removeAll(previousPermissions);
                if (gained.contains("PERMISSION_UPDATE")
                        || gained.contains("PERMISSION_RESET")
                        || !actorPermissions.containsAll(gained)) {
                    throw new BusinessException(
                            "Không thể cấp hoặc khôi phục quyền vượt quá quyền của người thực hiện cho " + target.getFullName(),
                            403);
                }
            }

            updatedIds.add(targetUserId);
        }

        if (updatedIds.isEmpty() && !skipped.isEmpty()) {
            throw new BusinessException(skipped.get(0).reason(), 400);
        }

        log.info("Phân quyền hàng loạt mode={}: updated={}, skipped={}, by={}",
                mode, updatedIds.size(), skipped.size(), performedByUserId);

        return new BulkUpdateUserPermissionsResponse(
                updatedIds.size(),
                skipped.size(),
                updatedIds,
                skipped
        );
    }

    // ── Helpers ───────────────────────────────────────────────────────────
    @Transactional(readOnly = true)
    public LoginResponse.UserInfo getCurrentUser(UUID userId) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng"));
        return toUserInfo(user, permissionCodes(user));
    }

    private LoginResponse.UserInfo toUserInfo(UserEntity user, List<String> permissions) {
        return new LoginResponse.UserInfo(
                user.getId(),
                user.getUsername(),
                user.getFullName(),
                user.getRole().name(),
                user.getStatus().name(),
                user.getAvatarUrl(),
                user.getDepartment(),
                permissions,
                user.getEmail(),
                user.hasPassword(),
                user.isGoogleLinked()
        );
    }

    private String buildLoginBlockMessage(UserStatus status) {
        return switch (status) {
            case PENDING_APPROVAL -> "Tài khoản chưa được duyệt. Vui lòng liên hệ quản lý.";
            case SUSPENDED -> "Tài khoản đã bị tạm khoá. Vui lòng liên hệ Admin.";
            case DELETED -> "Tài khoản không tồn tại.";
            case REGISTERED -> "Tài khoản chưa hoàn tất đăng ký.";
            default -> "Không thể đăng nhập. Vui lòng liên hệ hỗ trợ.";
        };
    }

    private void saveRefreshToken(UUID id, String newRefreshToken, String deviceInfo) {
        RefreshToken token = RefreshToken.builder()
                .userId(id)
                .tokenHash(jwtUtil.hashToken(newRefreshToken))
                .expiresAt(Instant.now().plusMillis(jwtUtil.getRefreshTokenExpiration()))
                .revoked(false)
                .deviceInfo(deviceInfo)
                .createdAt(Instant.now())
                .build();
        refreshTokenRepository.save(token);
    }

    private long resolveExpiresInSeconds() {
        long seconds = jwtUtil.getAccessTokenExpirationSeconds();
        return seconds > 0 ? seconds : 86400L;
    }

    private LoginResponse buildLoginResponse(String newAccessToken, String newRefreshToken, UserEntity user) {
        return new LoginResponse(
                newAccessToken,
                newRefreshToken,
                "Bearer",
                resolveExpiresInSeconds(),
                toUserInfo(user, permissionCodes(user))
        );
    }

    private List<String> permissionCodes(UserEntity user) {
        List<String> permissions = rbacService.getPermissionCodes(user.getId());
        return permissions != null ? permissions : List.of();
    }

    private void notifyAccountPending(UserEntity user) {
        notificationService.sendToRoles(
                managerRoles(),
                NotificationType.ACCOUNT_PENDING,
                "Tài khoản mới cho duyệt",
                STR."\{user.getFullName()} vừa đăng ký tài khoản và đang chờ duyệt.",
                "USER",
                user.getId().toString(),
                false);
    }

    private void notifyAccountDecision(UserEntity user, boolean approved) {
        notificationService.sendToUser(
                user.getId(),
                approved ? NotificationType.ACCOUNT_APPROVED : NotificationType.ACCOUNT_REJECTED,
                approved ? "Tài khoản đã được duyệt" : "Tài khoản bị từ chối",
                approved
                       ? "Tài khoản của bạn đã được duyệt. Bạn có thể đăng nhập hệ thống."
                        : STR."Tài khoản của bạn bị từ chối. Lý do: \{user.getRejectionReason()}",
                "USER",
                user.getId().toString(),
                true);
    }

    private List<UserRole> managerRoles() {
        return List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER);
    }
}
