package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.CreateCustomerRepairRequestDto;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerRepairRequestResponse;
import com.suachuabientan.system_internal.modules.customer.dto.ReviewCustomerRepairRequestDto;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerRepairRequest;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerRepairRequestStatus;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepairRequestRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairOrderResponse;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.service.RepairService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class CustomerRepairRequestServiceTest {

    @Mock private CustomerRepairRequestRepository requestRepository;
    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private UserRepository userRepository;
    @Mock private RepairService repairService;
    @Mock private RepairImageRepository repairImageRepository;
    @Mock private NotificationService notificationService;

    private CustomerRepairRequestService service;
    private UUID customerId;
    private UUID customerUserId;
    private UUID managerId;
    private Customer customer;
    private CustomerAccount customerAccount;

    @BeforeEach
    void setUp() {
        service = new CustomerRepairRequestService(
                requestRepository,
                customerAccountRepository,
                customerRepository,
                userRepository,
                repairService,
                repairImageRepository
        );
        service.setNotificationService(notificationService);

        customerId = UUID.randomUUID();
        customerUserId = UUID.randomUUID();
        managerId = UUID.randomUUID();

        customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("KH-001");
        customer.setCustomerName("Solar Minh Phát");
        customer.setPhone("0909111222");

        customerAccount = CustomerAccount.builder()
                .userId(customerUserId)
                .customerId(customerId)
                .active(true)
                .build();
    }

    private CustomUserDetails managerUser() {
        UserEntity user = UserEntity.builder()
                .username("admin")
                .passwordHash("pwd")
                .fullName("Quản lý Xưởng")
                .role(UserRole.ADMIN)
                .status(UserStatus.ACTIVE)
                .build();
        user.setId(managerId);
        return new CustomUserDetails(user);
    }

    @Test
    void createAndApproveRequest_createsRepairOrderAndNotifiesBothSides() {
        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId))
                .thenReturn(Optional.of(customer));
        when(requestRepository.existsByRequestCode(any())).thenReturn(false);

        CustomerRepairRequest[] savedRef = new CustomerRepairRequest[1];
        when(requestRepository.save(any())).thenAnswer(inv -> {
            CustomerRepairRequest entity = inv.getArgument(0);
            if (entity.getId() == null) entity.setId(UUID.randomUUID());
            savedRef[0] = entity;
            return entity;
        });

        CreateCustomerRepairRequestDto createDto = new CreateCustomerRepairRequestDto(
                "Huawei SUN2000-100KTL",
                "Biến tần hòa lưới",
                "SN-998877",
                "Báo lỗi 2064, mất áp DC ngõ vào",
                "URGENT",
                List.of("/api/v1/repair-media/fault-1.jpg")
        );

        CustomerRepairRequestResponse created = service.createRequest(customerUserId, createDto);
        assertEquals(CustomerRepairRequestStatus.PENDING, created.status());
        assertTrue(created.urgent());
        assertEquals(1, created.images().size());
        verify(notificationService, times(1)).sendToRoles(
                any(), eq(NotificationType.CUSTOMER_REPAIR_REQUEST_CREATED), any(), any(),
                eq("CUSTOMER_REPAIR_REQUEST"), eq(created.id().toString()), eq(true));

        // Approve request -> creates repair order + copies images + notifies customer
        UUID createdOrderId = UUID.randomUUID();
        RepairOrderResponse orderResponse = mock(RepairOrderResponse.class);
        when(orderResponse.id()).thenReturn(createdOrderId);
        when(orderResponse.orderCode()).thenReturn("RO-20261130-001");

        when(requestRepository.findByIdAndIsDeletedFalse(created.id())).thenReturn(Optional.of(savedRef[0]));
        when(repairService.create(any(), eq(managerId))).thenReturn(orderResponse);
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        CustomerRepairRequestResponse approved = service.reviewRequest(
                created.id(),
                new ReviewCustomerRepairRequestDto(true, null, "Tiếp nhận kiểm tra ngay", null),
                managerUser()
        );

        assertEquals(CustomerRepairRequestStatus.APPROVED, approved.status());
        assertEquals(createdOrderId, approved.linkedOrderId());
        assertEquals("RO-20261130-001", approved.linkedOrderCode());
        verify(repairImageRepository, times(1)).save(any());
        verify(notificationService, times(1)).sendToUser(
                eq(customerUserId), eq(NotificationType.CUSTOMER_REPAIR_REQUEST_REVIEWED), any(), any(),
                eq("REPAIR_ORDER"), eq(createdOrderId.toString()), eq(true));
    }

    @Test
    void rejectRequest_requiresReasonAndNotifiesCustomer() {
        UUID reqId = UUID.randomUUID();
        CustomerRepairRequest entity = CustomerRepairRequest.builder()
                .requestCode("RQ-20261130-002")
                .customerId(customerId)
                .customerUserId(customerUserId)
                .customerName("Solar Minh Phát")
                .deviceName("Sungrow SG50CX")
                .issueDescription("Không lên nguồn")
                .priority("NORMAL")
                .status(CustomerRepairRequestStatus.PENDING)
                .build();
        entity.setId(reqId);

        when(requestRepository.findByIdAndIsDeletedFalse(reqId)).thenReturn(Optional.of(entity));
        when(requestRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        assertThrows(BusinessException.class, () -> service.reviewRequest(
                reqId,
                new ReviewCustomerRepairRequestDto(false, "  ", null, null),
                managerUser()
        ));

        CustomerRepairRequestResponse rejected = service.reviewRequest(
                reqId,
                new ReviewCustomerRepairRequestDto(false, "Thiết bị không thuộc dòng xưởng hỗ trợ", null, null),
                managerUser()
        );

        assertEquals(CustomerRepairRequestStatus.REJECTED, rejected.status());
        assertEquals("Thiết bị không thuộc dòng xưởng hỗ trợ", rejected.rejectionReason());
        verify(repairService, never()).create(any(), any());
        verify(notificationService, times(1)).sendToUser(
                eq(customerUserId), eq(NotificationType.CUSTOMER_REPAIR_REQUEST_REVIEWED), any(), any(),
                eq("CUSTOMER_REPAIR_REQUEST"), eq(reqId.toString()), eq(true));
    }
}
