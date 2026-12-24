package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerAccountProfileResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerMergeResponse;
import com.suachuabientan.system_internal.modules.customer.dto.LinkExistingCustomerProfileRequest;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerType;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.repository.*;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import com.suachuabientan.system_internal.modules.auth.service.AuthService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.jdbc.core.JdbcTemplate;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class CustomerLinkAndMergeServiceTest {

    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private RepairOrderRepository repairOrderRepository;
    @Mock private RepairDeviceRepository repairDeviceRepository;
    @Mock private RepairCustomerUpdateRepository repairCustomerUpdateRepository;
    @Mock private RepairCustomerMediaRepository repairCustomerMediaRepository;
    @Mock private RepairImageRepository repairImageRepository;
    @Mock private RepairTimelineRepository repairTimelineRepository;
    @Mock private AuthService authService;
    @Mock private UserRepository userRepository;
    @Mock private RepairMediaStorageService repairMediaStorageService;
    @Mock private NotificationService notificationService;
    @Mock private JdbcTemplate jdbcTemplate;

    private CustomerPortalService portalService;
    private CustomerMergeService mergeService;

    @BeforeEach
    void setUp() {
        mergeService = new CustomerMergeService(
                customerRepository,
                customerAccountRepository,
                userRepository,
                jdbcTemplate
        );
        portalService = new CustomerPortalService(
                customerAccountRepository,
                customerRepository,
                repairOrderRepository,
                repairDeviceRepository,
                repairCustomerUpdateRepository,
                repairCustomerMediaRepository,
                repairImageRepository,
                repairTimelineRepository,
                authService,
                userRepository,
                repairMediaStorageService
        );
        portalService.setNotificationService(notificationService);
        portalService.setCustomerMergeService(mergeService);
    }

    @Test
    void linkExistingProfile_verifiesPhoneAndOrderCode_movesAccountArchivesTempAndNotifies() {
        UUID userId = UUID.randomUUID();
        UUID tempCustomerId = UUID.randomUUID();
        UUID oldCustomerId = UUID.randomUUID();
        UUID existingOwnerUserId = UUID.randomUUID();

        UserEntity googleUser = UserEntity.builder()
                .username("khachgg")
                .email("khachgg@gmail.com")
                .googleSub("sub-123")
                .fullName("Anh Minh")
                .role(UserRole.CUSTOMER)
                .status(UserStatus.ACTIVE)
                .build();
        googleUser.setId(userId);

        Customer tempCustomer = new Customer();
        tempCustomer.setId(tempCustomerId);
        tempCustomer.setCustomerCode("KH-TEMP");
        tempCustomer.setCustomerName("Anh Minh");
        tempCustomer.setType(CustomerType.INDIVIDUAL);
        tempCustomer.setEmail("khachgg@gmail.com");
        tempCustomer.setActive(true);

        Customer oldCustomer = new Customer();
        oldCustomer.setId(oldCustomerId);
        oldCustomer.setCustomerCode("KH-OLD-88");
        oldCustomer.setCustomerName("Cong Ty Minh Phat");
        oldCustomer.setType(CustomerType.COMPANY);
        oldCustomer.setPhone("0912345678");
        oldCustomer.setActive(true);

        CustomerAccount currentAcc = CustomerAccount.builder()
                .userId(userId)
                .customerId(tempCustomerId)
                .contactName("Anh Minh")
                .email("khachgg@gmail.com")
                .isPrimary(true)
                .active(true)
                .build();
        currentAcc.setId(UUID.randomUUID());

        CustomerAccount existingAcc = CustomerAccount.builder()
                .userId(existingOwnerUserId)
                .customerId(oldCustomerId)
                .contactName("Giam Doc Minh")
                .isPrimary(true)
                .active(true)
                .build();
        existingAcc.setId(UUID.randomUUID());

        RepairOrder order = RepairOrder.builder()
                .orderCode("RO-20261201-009")
                .customerId(oldCustomerId)
                .customerPhone("0912 345 678")
                .build();

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(currentAcc));
        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(googleUser));
        when(repairOrderRepository.findByOrderCodeIgnoreCaseAndIsDeletedFalse("RO-20261201-009"))
                .thenReturn(Optional.of(order));
        when(customerRepository.findByIdAndIsDeletedFalse(oldCustomerId)).thenReturn(Optional.of(oldCustomer));
        when(customerRepository.findByIdAndIsDeletedFalse(tempCustomerId)).thenReturn(Optional.of(tempCustomer));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(oldCustomerId))
                .thenReturn(List.of(existingAcc));
        when(customerAccountRepository.countByCustomerIdAndIsDeletedFalseAndIdNot(tempCustomerId, currentAcc.getId()))
                .thenReturn(0L);
        when(jdbcTemplate.update(anyString(), eq(oldCustomerId), eq(tempCustomerId))).thenReturn(0);

        CustomerAccountProfileResponse profile = portalService.linkExistingProfile(
                userId,
                new LinkExistingCustomerProfileRequest("+84 912 345 678", "RO-20261201-009")
        );

        assertEquals(oldCustomerId, currentAcc.getCustomerId());
        assertFalse(currentAcc.isPrimary());
        assertEquals("KH-OLD-88", profile.customerCode());
        assertEquals("khachgg@gmail.com", oldCustomer.getEmail());
        assertFalse(tempCustomer.isActive());
        assertTrue(Boolean.TRUE.equals(tempCustomer.getIsDeleted()));
        verify(notificationService).sendToUser(eq(existingOwnerUserId), any(), anyString(), anyString(), eq("CUSTOMER"), eq(oldCustomerId.toString()), eq(true));
        verify(notificationService).sendToRoles(anyList(), any(), anyString(), anyString(), eq("CUSTOMER"), eq(oldCustomerId.toString()), eq(false));
    }

    @Test
    void linkExistingProfile_rateLimitsAfterFiveFailedAttempts() {
        UUID userId = UUID.randomUUID();
        CustomerAccount currentAcc = CustomerAccount.builder()
                .userId(userId)
                .customerId(UUID.randomUUID())
                .active(true)
                .build();
        UserEntity user = UserEntity.builder().username("u").role(UserRole.CUSTOMER).status(UserStatus.ACTIVE).build();
        user.setId(userId);

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(currentAcc));
        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(user));
        when(repairOrderRepository.findByOrderCodeIgnoreCaseAndIsDeletedFalse(anyString())).thenReturn(Optional.empty());

        for (int i = 0; i < 5; i++) {
            final int attempt = i;
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> portalService.linkExistingProfile(userId, new LinkExistingCustomerProfileRequest("0901234567", "RO-BAD-" + attempt)));
            assertEquals(400, ex.getStatusCode());
        }

        BusinessException blocked = assertThrows(BusinessException.class,
                () -> portalService.linkExistingProfile(userId, new LinkExistingCustomerProfileRequest("0901234567", "RO-BAD-6")));
        assertEquals(429, blocked.getStatusCode());
    }

    @Test
    void mergeCustomers_movesAllReferencesBackfillsFieldsAndSoftDeletesSource() {
        UUID targetId = UUID.randomUUID();
        UUID sourceId = UUID.randomUUID();
        UUID actorId = UUID.randomUUID();

        Customer target = new Customer();
        target.setId(targetId);
        target.setCustomerCode("KH-MAIN");
        target.setCustomerName("Cong Ty Chinh");
        target.setType(CustomerType.COMPANY);
        target.setPhone("0901111111");
        target.setActive(true);

        Customer source = new Customer();
        source.setId(sourceId);
        source.setCustomerCode("KH-DUP");
        source.setCustomerName("Anh Nam");
        source.setType(CustomerType.INDIVIDUAL);
        source.setEmail("nam@gmail.com");
        source.setAddress("123 Le Loi");
        source.setActive(true);

        CustomerAccount dupAcc = CustomerAccount.builder()
                .userId(UUID.randomUUID())
                .customerId(sourceId)
                .isPrimary(true)
                .active(true)
                .build();

        when(customerRepository.findByIdAndIsDeletedFalse(targetId)).thenReturn(Optional.of(target));
        when(customerRepository.findByIdAndIsDeletedFalse(sourceId)).thenReturn(Optional.of(source));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(sourceId))
                .thenReturn(List.of(dupAcc));
        when(customerAccountRepository.existsByCustomerIdAndActiveTrueAndIsDeletedFalse(targetId)).thenReturn(true);
        when(jdbcTemplate.update(contains("repair_orders"), eq(targetId), eq(sourceId))).thenReturn(3);
        when(jdbcTemplate.update(contains("customer_repair_requests"), eq(targetId), eq(sourceId))).thenReturn(1);
        when(jdbcTemplate.update(contains("customer_feedbacks"), eq(targetId), eq(sourceId))).thenReturn(2);
        when(jdbcTemplate.update(contains("repair_quotations"), eq(targetId), eq(sourceId))).thenReturn(1);
        when(jdbcTemplate.update(contains("inverter_items"), eq(targetId), eq(sourceId))).thenReturn(2);
        when(jdbcTemplate.update(contains("inverter_transfer_requests"), eq(targetId), eq(sourceId))).thenReturn(0);
        when(jdbcTemplate.update(contains("customer_invitations"), eq(targetId), eq(sourceId))).thenReturn(0);

        CustomerMergeResponse res = mergeService.mergeCustomers(targetId, sourceId, actorId);

        assertEquals(3, res.movedOrders());
        assertEquals(1, res.movedAccounts());
        assertEquals(1, res.movedRepairRequests());
        assertEquals(2, res.movedFeedbacks());
        assertEquals(1, res.movedQuotations());
        assertEquals(2, res.movedInverters());
        assertEquals(targetId, dupAcc.getCustomerId());
        assertFalse(dupAcc.isPrimary());
        assertEquals("nam@gmail.com", target.getEmail());
        assertEquals("123 Le Loi", target.getAddress());
        assertFalse(source.isActive());
        assertTrue(Boolean.TRUE.equals(source.getIsDeleted()));
    }
}
