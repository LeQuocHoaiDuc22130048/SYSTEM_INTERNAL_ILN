package com.suachuabientan.system_internal.modules.servicecatalog.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.CreateServiceRequestDto;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceRequestResponse;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.UpdateServiceRequestStatusDto;
import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceCatalogItem;
import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceRequest;
import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;
import com.suachuabientan.system_internal.modules.servicecatalog.repository.ServiceCatalogRepository;
import com.suachuabientan.system_internal.modules.servicecatalog.repository.ServiceRequestRepository;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ServiceRequestServiceTest {

    @Mock private ServiceRequestRepository requestRepository;
    @Mock private ServiceCatalogRepository serviceCatalogRepository;
    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private UserRepository userRepository;
    @Mock private NotificationService notificationService;

    private ServiceRequestService service;
    private UUID customerId;
    private UUID customerUserId;
    private UUID managerId;
    private UUID technicianId;
    private Customer customer;
    private CustomerAccount customerAccount;

    @BeforeEach
    void setUp() {
        service = new ServiceRequestService(
                requestRepository,
                serviceCatalogRepository,
                customerAccountRepository,
                customerRepository,
                userRepository
        );
        service.setNotificationService(notificationService);

        customerId = UUID.randomUUID();
        customerUserId = UUID.randomUUID();
        managerId = UUID.randomUUID();
        technicianId = UUID.randomUUID();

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
                .fullName("Quản lý Dịch vụ")
                .role(UserRole.ADMIN)
                .status(UserStatus.ACTIVE)
                .build();
        user.setId(managerId);
        return new CustomUserDetails(user);
    }

    @Test
    void createRequest_generatesDvCode_resolvesCatalog_andNotifiesManagers() {
        ServiceCatalogItem catalogItem = ServiceCatalogItem.builder()
                .code("solar_install")
                .title("Lắp đặt hệ thống năng lượng mặt trời")
                .build();
        catalogItem.setId(UUID.randomUUID());

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId))
                .thenReturn(Optional.of(customer));
        when(serviceCatalogRepository.findByCodeIgnoreCase("solar_install"))
                .thenReturn(Optional.of(catalogItem));
        when(requestRepository.existsByRequestCode(any())).thenReturn(false);
        when(requestRepository.save(any())).thenAnswer(inv -> {
            ServiceRequest e = inv.getArgument(0);
            if (e.getId() == null) e.setId(UUID.randomUUID());
            return e;
        });

        CreateServiceRequestDto dto = new CreateServiceRequestDto(
                null,
                "solar_install",
                "Tên fallback",
                "Hệ thống áp mái 100kWp",
                "Trong tuần này",
                "KCN VSIP II, Bình Dương",
                "Cần khảo sát mái tôn nhà xưởng",
                "URGENT",
                null
        );

        ServiceRequestResponse created = service.createRequest(customerUserId, dto);

        assertTrue(created.requestCode().startsWith("DV-"));
        assertEquals(catalogItem.getId(), created.serviceCatalogId());
        assertEquals("solar_install", created.serviceCode());
        assertEquals("Lắp đặt hệ thống năng lượng mặt trời", created.serviceTitle());
        assertEquals("Hệ thống áp mái 100kWp", created.equipmentScope());
        assertEquals("Trong tuần này", created.preferredSchedule());
        assertEquals("KCN VSIP II, Bình Dương", created.serviceAddress());
        assertEquals(ServiceRequestStatus.PENDING, created.status());
        assertTrue(created.urgent());

        verify(notificationService, times(1)).sendToRoles(
                any(),
                eq(NotificationType.SERVICE_REQUEST_CREATED),
                any(),
                any(),
                eq("SERVICE_REQUEST"),
                eq(created.id().toString()),
                eq(true)
        );
    }

    @Test
    void updateStatus_transitionsThroughLifecycle_assignsTechnician_andNotifiesCustomer() {
        UUID reqId = UUID.randomUUID();
        ServiceRequest entity = ServiceRequest.builder()
                .requestCode("DV-20261230-001")
                .customerId(customerId)
                .customerUserId(customerUserId)
                .customerName("Solar Minh Phát")
                .serviceTitle("Bảo trì định kỳ")
                .notes("Cần vệ sinh 4 tủ biến tần")
                .priority("NORMAL")
                .status(ServiceRequestStatus.PENDING)
                .build();
        entity.setId(reqId);

        UserEntity tech = UserEntity.builder()
                .username("ktv1")
                .passwordHash("pwd")
                .fullName("Nguyễn Kỹ Thuật")
                .role(UserRole.TECHNICIAN)
                .status(UserStatus.ACTIVE)
                .build();
        tech.setId(technicianId);

        when(requestRepository.findByIdAndIsDeletedFalse(reqId)).thenReturn(Optional.of(entity));
        when(requestRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findByIdAndIsDeletedFalse(technicianId)).thenReturn(Optional.of(tech));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        ServiceRequestResponse confirmed = service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(
                        ServiceRequestStatus.CONFIRMED,
                        technicianId,
                        "Đã gọi xác nhận giờ đến",
                        null,
                        "Ngày 02/01/2027"
                ),
                managerUser()
        );
        assertEquals(ServiceRequestStatus.CONFIRMED, confirmed.status());
        assertEquals(technicianId, confirmed.assignedTo());
        assertEquals("Nguyễn Kỹ Thuật", confirmed.assignedToName());
        assertEquals("Ngày 02/01/2027", confirmed.preferredSchedule());

        ServiceRequestResponse inProgress = service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.IN_PROGRESS, null, null, null, null),
                managerUser()
        );
        assertEquals(ServiceRequestStatus.IN_PROGRESS, inProgress.status());

        ServiceRequestResponse completed = service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.COMPLETED, null, "Đã nghiệm thu", null, null),
                managerUser()
        );
        assertEquals(ServiceRequestStatus.COMPLETED, completed.status());

        // Cannot transition out of COMPLETED
        assertThrows(BusinessException.class, () -> service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.IN_PROGRESS, null, null, null, null),
                managerUser()
        ));

        verify(notificationService, times(3)).sendToUser(
                eq(customerUserId),
                eq(NotificationType.SERVICE_REQUEST_UPDATED),
                any(),
                any(),
                eq("SERVICE_REQUEST"),
                eq(reqId.toString()),
                eq(true)
        );
    }

    @Test
    void rejectStatus_requiresReason_andDisallowsCancelledFromAdmin() {
        UUID reqId = UUID.randomUUID();
        ServiceRequest entity = ServiceRequest.builder()
                .requestCode("DV-20261230-002")
                .customerId(customerId)
                .customerUserId(customerUserId)
                .customerName("Solar Minh Phát")
                .serviceTitle("Bảo dưỡng tận nơi")
                .notes("Xa ngoài phạm vi")
                .priority("NORMAL")
                .status(ServiceRequestStatus.PENDING)
                .build();
        entity.setId(reqId);

        when(requestRepository.findByIdAndIsDeletedFalse(reqId)).thenReturn(Optional.of(entity));
        when(requestRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        assertThrows(BusinessException.class, () -> service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.CANCELLED, null, null, null, null),
                managerUser()
        ));

        assertThrows(BusinessException.class, () -> service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.REJECTED, null, null, "   ", null),
                managerUser()
        ));

        ServiceRequestResponse rejected = service.updateStatus(
                reqId,
                new UpdateServiceRequestStatusDto(ServiceRequestStatus.REJECTED, null, null, "Ngoài khu vực hỗ trợ", null),
                managerUser()
        );
        assertEquals(ServiceRequestStatus.REJECTED, rejected.status());
        assertEquals("Ngoài khu vực hỗ trợ", rejected.rejectionReason());
    }

    @Test
    void cancelMyRequest_onlyAllowsPending() {
        UUID reqId = UUID.randomUUID();
        ServiceRequest pending = ServiceRequest.builder()
                .requestCode("DV-20261230-003")
                .customerId(customerId)
                .customerUserId(customerUserId)
                .customerName("Solar Minh Phát")
                .serviceTitle("Tư vấn kỹ thuật")
                .notes("Hỏi về biến tần")
                .priority("NORMAL")
                .status(ServiceRequestStatus.PENDING)
                .build();
        pending.setId(reqId);

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(requestRepository.findByIdAndCustomerIdAndIsDeletedFalse(reqId, customerId))
                .thenReturn(Optional.of(pending));
        when(requestRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        ServiceRequestResponse cancelled = service.cancelMyRequest(customerUserId, reqId);
        assertEquals(ServiceRequestStatus.CANCELLED, cancelled.status());

        pending.setStatus(ServiceRequestStatus.CONFIRMED);
        assertThrows(BusinessException.class, () -> service.cancelMyRequest(customerUserId, reqId));
    }
}
