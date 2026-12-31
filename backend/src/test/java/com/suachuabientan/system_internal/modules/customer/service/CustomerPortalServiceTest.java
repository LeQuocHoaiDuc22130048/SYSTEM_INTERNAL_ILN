package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerOrderDetailResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerOrderResponse;
import com.suachuabientan.system_internal.modules.customer.dto.PortalTrackRequest;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.repair.dto.request.PublishCustomerMediaRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.PublishCustomerUpdateRequest;
import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerMedia;
import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerUpdate;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairCustomerMediaRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairCustomerUpdateRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class CustomerPortalServiceTest {

    @Mock
    private CustomerAccountRepository customerAccountRepository;

    @Mock
    private CustomerRepository customerRepository;

    @Mock
    private RepairOrderRepository repairOrderRepository;

    @Mock
    private RepairDeviceRepository repairDeviceRepository;

    @Mock
    private RepairCustomerUpdateRepository repairCustomerUpdateRepository;

    @Mock
    private RepairCustomerMediaRepository repairCustomerMediaRepository;

    @Mock
    private RepairImageRepository repairImageRepository;

    @Mock
    private com.suachuabientan.system_internal.modules.auth.service.AuthService authService;

    @Mock
    private com.suachuabientan.system_internal.modules.auth.repository.UserRepository userRepository;

    @Mock
    private com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService repairMediaStorageService;

    @Mock
    private com.suachuabientan.system_internal.modules.notification.service.NotificationService notificationService;

    @InjectMocks
    private CustomerPortalService service;

    private UUID userId;
    private UUID customerId;
    private UUID orderId;
    private RepairOrder order;

    @BeforeEach
    void setUp() {
        userId = UUID.randomUUID();
        customerId = UUID.randomUUID();
        orderId = UUID.randomUUID();

        order = RepairOrder.builder()
                .orderCode("RO-20261017-001")
                .customerId(customerId)
                .customerName("Khách A")
                .customerPhone("0987654321")
                .deviceName("Biến tần ABB 15kW")
                .status(RepairStatus.IN_PROGRESS)
                .receivedAt(Instant.now())
                .build();
        order.setId(orderId);
        service.setNotificationService(notificationService);
    }

    @Test
    void getMyOrders_success() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .active(true)
                .build();

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(repairOrderRepository.searchOrders(null, null, null, null, customerId.toString(), false, PageRequest.of(0, 20)))
                .thenReturn(new PageImpl<>(List.of(order)));
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId))
                .thenReturn(List.of());

        Page<CustomerOrderResponse> result = service.getMyOrders(userId, null, null, PageRequest.of(0, 20));

        assertEquals(1, result.getTotalElements());
        assertEquals("RO-20261017-001", result.getContent().get(0).orderCode());
        assertEquals("Đang tiến hành sửa chữa", result.getContent().get(0).statusLabel());
    }

    @Test
    void getMyOrderDetail_success() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .active(true)
                .build();

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId))
                .thenReturn(Optional.of(order));
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId))
                .thenReturn(List.of());
        when(repairCustomerUpdateRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());
        when(repairCustomerMediaRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());

        CustomerOrderDetailResponse result = service.getMyOrderDetail(userId, orderId);

        assertNotNull(result);
        assertEquals("RO-20261017-001", result.orderCode());
    }

    @Test
    void getMyOrderDetail_throws404_whenOrderBelongsToOtherCustomer() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .active(true)
                .build();

        RepairOrder otherCustomerOrder = RepairOrder.builder()
                .orderCode("RO-OTHER")
                .customerId(UUID.randomUUID()) // different customer
                .build();
        otherCustomerOrder.setId(UUID.randomUUID());

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(otherCustomerOrder.getId()))
                .thenReturn(Optional.of(otherCustomerOrder));

        assertThrows(ResourceNotFoundException.class, () ->
                service.getMyOrderDetail(userId, otherCustomerOrder.getId())
        );
    }

    @Test
    void trackOrder_matchesPhoneSuffix() {
        when(repairOrderRepository.findByOrderCodeAndIsDeletedFalse("RO-20261017-001"))
                .thenReturn(Optional.of(order));
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId))
                .thenReturn(List.of());
        when(repairCustomerUpdateRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());
        when(repairCustomerMediaRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());

        PortalTrackRequest request = new PortalTrackRequest("RO-20261017-001", "4321"); // 4 last digits
        CustomerOrderDetailResponse result = service.trackOrder(request);

        assertNotNull(result);
        assertEquals("RO-20261017-001", result.orderCode());
    }

    @Test
    void trackOrder_throws400_whenPhoneDoesNotMatch() {
        when(repairOrderRepository.findByOrderCodeAndIsDeletedFalse("RO-20261017-001"))
                .thenReturn(Optional.of(order));

        PortalTrackRequest request = new PortalTrackRequest("RO-20261017-001", "9999");
        BusinessException ex = assertThrows(BusinessException.class, () ->
                service.trackOrder(request)
        );
        assertEquals(400, ex.getStatusCode());
    }

    @Test
    void publishCustomerUpdate_success() {
        CustomerAccount activeAcc = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .active(true)
                .build();
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(activeAcc));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId))
                .thenReturn(Optional.of(order));

        when(repairCustomerUpdateRepository.save(any(RepairCustomerUpdate.class)))
                .thenAnswer(inv -> {
                    RepairCustomerUpdate u = inv.getArgument(0);
                    u.setId(UUID.randomUUID());
                    return u;
                });

        PublishCustomerUpdateRequest request = new PublishCustomerUpdateRequest(
                null, "Đã thay tụ nguồn", "Đã thay xong 3 tụ 470uF 450V, đang tiến hành test tải"
        );

        var result = service.publishCustomerUpdate(orderId, request, UUID.randomUUID());
        assertNotNull(result);
        assertEquals("Đã thay tụ nguồn", result.title());
        verify(notificationService).sendToUser(
                eq(userId),
                eq(com.suachuabientan.system_internal.modules.notification.enums.NotificationType.CUSTOMER_ORDER_UPDATED),
                contains("RO-20261017-001"),
                contains("Đã thay tụ nguồn"),
                eq("REPAIR_ORDER"),
                eq(orderId.toString()),
                eq(true)
        );
    }

    @Test
    void publishCustomerMedia_success() {
        UUID mediaId = UUID.randomUUID();
        RepairImage image = RepairImage.builder()
                .orderId(orderId)
                .imageUrl("https://minio.local/repairs/test.jpg")
                .caption("Ảnh sau sửa")
                .build();
        image.setId(mediaId);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(repairImageRepository.findById(mediaId)).thenReturn(Optional.of(image));
        when(repairCustomerMediaRepository.findByOrderIdAndMediaIdAndIsDeletedFalse(orderId, mediaId))
                .thenReturn(Optional.empty());
        when(repairCustomerMediaRepository.save(any(RepairCustomerMedia.class)))
                .thenAnswer(inv -> {
                    RepairCustomerMedia m = inv.getArgument(0);
                    m.setId(UUID.randomUUID());
                    return m;
                });

        PublishCustomerMediaRequest request = new PublishCustomerMediaRequest(mediaId, "Ảnh kiểm tra tải thực tế");
        var result = service.publishCustomerMedia(orderId, request, UUID.randomUUID());

        assertNotNull(result);
        assertEquals("Ảnh kiểm tra tải thực tế", result.caption());
        assertEquals("https://minio.local/repairs/test.jpg", result.mediaUrl());
    }

    @Test
    void changePassword_success() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .mustChangePassword(true)
                .active(true)
                .build();

        when(customerAccountRepository.findByUserIdAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));

        var req = new com.suachuabientan.system_internal.modules.auth.dto.request.ChangePasswordRequest(
                "OldPass123", "NewPass123!", "NewPass123!"
        );

        service.changePassword(userId, req);

        verify(authService).changePassword(userId, req);
        assertFalse(account.isMustChangePassword());
        verify(customerAccountRepository).save(account);
    }

    @Test
    void getAccountProfile_success() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Nguyen Van A")
                .phone("0912345678")
                .email("nva@gmail.com")
                .active(true)
                .build();

        com.suachuabientan.system_internal.modules.auth.entity.UserEntity user = com.suachuabientan.system_internal.modules.auth.entity.UserEntity.builder()
                .username("khachhang_a")
                .fullName("Nguyen Van A")
                .avatarUrl("/api/v1/repair-media/avatar.jpg")
                .build();
        user.setId(userId);

        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("CUST-001");
        customer.setCustomerName("Cong Ty ABC");
        customer.setAddress("123 Duong 1");
        customer.setTaxCode("0101234567");

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(userRepository.findByIdAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(user));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId))
                .thenReturn(Optional.of(customer));

        var profile = service.getAccountProfile(userId);

        assertNotNull(profile);
        assertEquals("khachhang_a", profile.username());
        assertEquals("Nguyen Van A", profile.contactName());
        assertEquals("0912345678", profile.phone());
        assertEquals("nva@gmail.com", profile.email());
        assertEquals("/api/v1/repair-media/avatar.jpg", profile.avatarUrl());
        assertEquals("Cong Ty ABC", profile.customerName());
    }

    @Test
    void updateAccountProfile_success() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Nguyen Van A")
                .phone("0912345678")
                .email("nva@gmail.com")
                .active(true)
                .build();

        com.suachuabientan.system_internal.modules.auth.entity.UserEntity user = com.suachuabientan.system_internal.modules.auth.entity.UserEntity.builder()
                .username("khachhang_a")
                .fullName("Nguyen Van A")
                .build();
        user.setId(userId);

        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("CUST-001");
        customer.setCustomerName("Cong Ty ABC");

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(userRepository.findByIdAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(user));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId))
                .thenReturn(Optional.of(customer));

        var req = new com.suachuabientan.system_internal.modules.customer.dto.UpdateCustomerAccountProfileRequest(
                "Nguyen Van B", "0987654321", "nvb@gmail.com"
        );

        var updated = service.updateAccountProfile(userId, req);

        assertNotNull(updated);
        assertEquals("Nguyen Van B", updated.contactName());
        assertEquals("0987654321", updated.phone());
        assertEquals("nvb@gmail.com", updated.email());
        verify(userRepository).save(user);
        verify(customerAccountRepository).save(account);
    }

    @Test
    void getMyOrderDetailIncludesWorkflowStepsAndStatusPhotosOnUpdates() {
        UUID stepId = UUID.randomUUID();
        UUID timelineId = UUID.randomUUID();
        UUID photoId = UUID.randomUUID();

        var workflowService = mock(com.suachuabientan.system_internal.modules.repair.service.RepairWorkflowService.class);
        var timelineRepo = mock(com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository.class);
        service = new CustomerPortalService(
                customerAccountRepository,
                customerRepository,
                repairOrderRepository,
                repairDeviceRepository,
                repairCustomerUpdateRepository,
                repairCustomerMediaRepository,
                repairImageRepository,
                timelineRepo,
                authService,
                userRepository,
                repairMediaStorageService
        );
        service.setRepairWorkflowService(workflowService);

        CustomerAccount account = CustomerAccount.builder()
                .userId(userId).customerId(customerId).active(true).build();
        order.setWorkflowStepId(stepId);

        var stepEntity = com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep.builder()
                .stepKey("IN_PROGRESS")
                .name("Đang sửa")
                .stepType(com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType.MAIN)
                .mappedStatus(RepairStatus.IN_PROGRESS)
                .displayOrder(3)
                .color("#8B5CF6")
                .active(true)
                .build();
        stepEntity.setId(stepId);

        var stepDto = new com.suachuabientan.system_internal.modules.repair.dto.response.RepairWorkflowStepResponse(
                stepId, "IN_PROGRESS", "Đang sửa", "Đang sửa thiết bị",
                com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType.MAIN,
                RepairStatus.IN_PROGRESS, 3, "#8B5CF6", "wrench", true, true, 1L
        );

        var tl = com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline.builder()
                .id(timelineId)
                .orderId(orderId)
                .action("Đang sửa")
                .note("Đã thay IGBT mới")
                .workflowStepId(stepId)
                .workflowStepKey("IN_PROGRESS")
                .workflowStepName("Đang sửa")
                .statusCode("IN_PROGRESS")
                .createdAt(Instant.now())
                .build();

        var statusPhoto = RepairImage.builder()
                .orderId(orderId)
                .imageUrl("/api/v1/repair-media/step-photo.jpg")
                .mediaType(com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType.IMAGE)
                .caption("Ảnh bo công suất sau thay")
                .timelineId(timelineId)
                .workflowStepId(stepId)
                .uploadedAt(Instant.now())
                .build();
        statusPhoto.setId(photoId);

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)).thenReturn(Optional.of(account));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId)).thenReturn(List.of());
        when(repairCustomerUpdateRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId)).thenReturn(List.of());
        when(repairCustomerMediaRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId)).thenReturn(List.of());
        when(repairImageRepository.findByOrderIdAndIsDeletedFalseOrderByUploadedAtAsc(orderId)).thenReturn(List.of(statusPhoto));
        when(repairImageRepository.findByOrderIdAndTimelineIdIsNotNullAndIsDeletedFalseOrderByUploadedAtAsc(orderId))
                .thenReturn(List.of(statusPhoto));
        when(timelineRepo.findByOrderIdOrderByCreatedAtDesc(orderId)).thenReturn(List.of(tl));
        when(workflowService.listAllStepEntities()).thenReturn(List.of(stepEntity));
        when(workflowService.resolveStep(stepId, RepairStatus.IN_PROGRESS)).thenReturn(stepEntity);
        when(workflowService.listSteps(false)).thenReturn(List.of(stepDto));

        CustomerOrderDetailResponse detail = service.getMyOrderDetail(userId, orderId);

        assertEquals("Đang sửa", detail.workflowStepName());
        assertEquals(1, detail.workflowSteps().size());
        assertEquals(1, detail.updates().size());
        assertEquals("Đang sửa", detail.updates().get(0).workflowStepName());
        assertEquals(1, detail.updates().get(0).media().size());
        assertEquals("/api/v1/repair-media/step-photo.jpg", detail.updates().get(0).media().get(0).fileUrl());
    }

    @Test
    void updateAccountProfile_updatesCompanyNameAndAddress() {
        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Nguyễn Văn A")
                .phone("0912345678")
                .active(true)
                .build();

        var user = com.suachuabientan.system_internal.modules.auth.entity.UserEntity.builder()
                .username("khach_a")
                .fullName("Nguyễn Văn A")
                .phone("0912345678")
                .build();
        user.setId(userId);

        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("KH-TEST01");
        customer.setCustomerName("Nguyễn Văn A");
        customer.setType(com.suachuabientan.system_internal.modules.customer.enums.CustomerType.INDIVIDUAL);
        customer.setAddress("123 Đường Cũ");

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(userRepository.findByIdAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(user));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId))
                .thenReturn(Optional.of(customer));

        var req = new com.suachuabientan.system_internal.modules.customer.dto.UpdateCustomerAccountProfileRequest(
                "Nguyễn Văn A",
                "0912345678",
                "contact@abc.vn",
                "Công ty TNHH Tự Động Hóa ABC",
                "456 KCN Tân Bình, TP.HCM"
        );

        var res = service.updateAccountProfile(userId, req);

        assertEquals("Công ty TNHH Tự Động Hóa ABC", customer.getCustomerName());
        assertEquals(com.suachuabientan.system_internal.modules.customer.enums.CustomerType.COMPANY, customer.getType());
        assertEquals("456 KCN Tân Bình, TP.HCM", customer.getAddress());
        assertEquals("Công ty TNHH Tự Động Hóa ABC", res.customerName());
        assertEquals("456 KCN Tân Bình, TP.HCM", res.companyAddress());
        verify(customerRepository).save(customer);
    }

    @Test
    void lookupInverterBySerial_returnsFullOrderAndHistory() {
        order.setSerialNumber("SN-ABB-9988");
        order.setDeviceType("ACS580");
        order.setUnderWarranty(true);

        when(repairOrderRepository.findAllBySerialNumberOrOrderCode("SN-ABB-9988"))
                .thenReturn(List.of(order));
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId))
                .thenReturn(List.of());
        when(repairCustomerUpdateRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());
        when(repairCustomerMediaRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId))
                .thenReturn(List.of());

        var res = service.lookupInverterBySerial("  SN-ABB-9988  ");

        assertEquals("SN-ABB-9988", res.serialNumber());
        assertEquals("Biến tần ABB 15kW", res.deviceName());
        assertEquals("ACS580", res.deviceType());
        assertTrue(Boolean.TRUE.equals(res.underWarranty()));
        assertEquals(1, res.totalRepairCount());
        assertNotNull(res.latestOrder());
        assertEquals("RO-20261017-001", res.latestOrder().orderCode());
    }

    @Test
    void lookupInverterBySerial_unknownSerial_throwsNotFound() {
        when(repairOrderRepository.findAllBySerialNumberOrOrderCode("SN-UNKNOWN"))
                .thenReturn(List.of());

        assertThrows(ResourceNotFoundException.class, () -> service.lookupInverterBySerial("SN-UNKNOWN"));
    }

    @Test
    void getMyActiveWarranties_returnsOnlyDevicesStillUnderWarrantyAndExcludesExpiredOrCancelled() {
        java.time.ZoneId vnZone = java.time.ZoneId.of("Asia/Ho_Chi_Minh");
        java.time.LocalDate today = java.time.LocalDate.now(vnZone);

        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Nguyễn Văn A")
                .active(true)
                .build();

        RepairOrder activeOrder = RepairOrder.builder()
                .orderCode("RO-20261201-010")
                .deviceName("Biến tần Yaskawa A1000")
                .customerId(customerId)
                .customerName("Công ty ABC")
                .status(RepairStatus.DELIVERED)
                .receivedAt(Instant.now().minusSeconds(86400 * 30L))
                .deliveredAt(Instant.now().minusSeconds(86400 * 20L))
                .underWarranty(true)
                .build();
        activeOrder.setId(UUID.randomUUID());

        RepairDevice activeDev = RepairDevice.builder()
                .id(UUID.randomUUID())
                .order(activeOrder)
                .deviceName("Yaskawa A1000 15kW")
                .deviceType("A1000")
                .serialNumber("SN-ACT-01")
                .underWarranty(true)
                .warrantyExpiry(today.plusDays(45))
                .status(RepairStatus.DELIVERED)
                .build();

        RepairDevice expiredDev = RepairDevice.builder()
                .id(UUID.randomUUID())
                .order(activeOrder)
                .deviceName("Yaskawa V1000 7.5kW")
                .deviceType("V1000")
                .serialNumber("SN-EXP-02")
                .underWarranty(true)
                .warrantyExpiry(today.minusDays(5))
                .status(RepairStatus.DELIVERED)
                .build();

        RepairOrder cancelledOrder = RepairOrder.builder()
                .orderCode("RO-20261201-011")
                .deviceName("Delta VFD-E")
                .customerId(customerId)
                .customerName("Công ty ABC")
                .status(RepairStatus.CANCELLED)
                .receivedAt(Instant.now())
                .underWarranty(true)
                .build();
        cancelledOrder.setId(UUID.randomUUID());

        RepairOrder pendingUnflaggedOrder = RepairOrder.builder()
                .orderCode("RO-20261220-012")
                .deviceName("Siemens G120")
                .customerId(customerId)
                .customerName("Công ty ABC")
                .status(RepairStatus.PENDING)
                .receivedAt(Instant.now())
                .underWarranty(false)
                .build();
        pendingUnflaggedOrder.setId(UUID.randomUUID());

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(repairOrderRepository.findByCustomerIdAndIsDeletedFalseOrderByReceivedAtDesc(customerId))
                .thenReturn(List.of(activeOrder, cancelledOrder, pendingUnflaggedOrder));
        when(repairDeviceRepository.findByOrderIdIn(anyList()))
                .thenReturn(List.of(activeDev, expiredDev));

        var result = service.getMyActiveWarranties(userId);

        assertEquals(1, result.size());
        var item = result.get(0);
        assertEquals(activeDev.getId(), item.deviceId());
        assertEquals("Yaskawa A1000 15kW", item.deviceName());
        assertEquals("SN-ACT-01", item.serialNumber());
        assertEquals("BH-RO-20261201-010", item.warrantyCode());
        assertEquals(today.plusDays(45), item.warrantyExpiry());
        assertEquals(45L, item.daysRemaining());
    }
}

