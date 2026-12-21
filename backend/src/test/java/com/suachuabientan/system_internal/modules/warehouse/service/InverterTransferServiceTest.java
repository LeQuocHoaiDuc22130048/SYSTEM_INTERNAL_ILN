package com.suachuabientan.system_internal.modules.warehouse.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.CreateInverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.ReviewInverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterTransferRequestResponse;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterItem;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterTransferStatus;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterItemRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterTransferRequestRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.StoreLocationRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class InverterTransferServiceTest {

    @Mock
    private InverterTransferRequestRepository transferRequestRepository;
    @Mock
    private InverterItemRepository inverterItemRepository;
    @Mock
    private RepairOrderRepository repairOrderRepository;
    @Mock
    private RepairDeviceRepository repairDeviceRepository;
    @Mock
    private RepairTimelineRepository repairTimelineRepository;
    @Mock
    private StoreLocationRepository storeLocationRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private InverterService inverterService;
    @Mock
    private NotificationService notificationService;

    @InjectMocks
    private InverterTransferService transferService;

    private UUID staffId;
    private UUID adminId;
    private UUID orderId;

    @BeforeEach
    void setUp() {
        staffId = UUID.randomUUID();
        adminId = UUID.randomUUID();
        orderId = UUID.randomUUID();
    }

    @Test
    @DisplayName("Nhân viên tạo yêu cầu chuyển biến tần từ đơn sửa chữa qua kho -> lưu PENDING và gửi thông báo tới ADMIN & SUPER_ADMIN")
    void createRequest_SendsNotificationToAdmins() {
        UUID customerId = UUID.randomUUID();
        RepairOrder order = RepairOrder.builder()
                .orderCode("SC-2026-0099")
                .customerId(customerId)
                .customerName("Công ty TNHH Điện Cơ An Phát")
                .customerPhone("0912345678")
                .deviceName("Biến tần Fuji Frenic 15kW")
                .deviceType("FRN15G1S-4A")
                .serialNumber("SN-FUJI-7788")
                .status(RepairStatus.IN_PROGRESS)
                .build();
        order.setId(orderId);
        order.setCreatedAt(Instant.parse("2026-12-15T04:00:00Z"));

        RepairDevice device = RepairDevice.builder()
                .deviceName("Biến tần Fuji Frenic 15kW")
                .deviceType("FRN15G1S-4A")
                .serialNumber("SN-FUJI-7788")
                .build();

        UserEntity staff = UserEntity.builder().fullName("Nguyễn Kỹ Thuật").employeeCode("KT01").build();
        staff.setId(staffId);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(transferRequestRepository.existsByRepairOrderIdAndStatusAndIsDeletedFalse(orderId, InverterTransferStatus.PENDING))
                .thenReturn(false);
        when(transferRequestRepository.existsByRepairOrderIdAndStatusAndIsDeletedFalse(orderId, InverterTransferStatus.APPROVED))
                .thenReturn(false);
        when(inverterItemRepository.findBySourceRepairOrderIdAndIsDeletedFalse(orderId)).thenReturn(Optional.empty());
        when(repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId)).thenReturn(List.of(device));
        when(inverterService.resolveLocationId(any(), any(), eq(staffId))).thenReturn(null);
        when(transferRequestRepository.saveAndFlush(any(InverterTransferRequest.class))).thenAnswer(inv -> {
            InverterTransferRequest r = inv.getArgument(0);
            r.setId(UUID.randomUUID());
            return r;
        });
        when(userRepository.findByIdAndIsDeletedFalse(staffId)).thenReturn(Optional.of(staff));

        CreateInverterTransferRequest req = new CreateInverterTransferRequest(
                orderId,
                null,
                "Fuji",
                null,
                "15kW",
                "3P 380V",
                null,
                InverterCondition.REPAIRED,
                "KHO-BT2",
                null,
                "Khách thanh lý chuyển vào kho dự phòng",
                "Đã test tải ổn định"
        );

        InverterTransferRequestResponse response = transferService.createRequest(req, staffId);

        assertEquals("PENDING", response.status());
        assertEquals("SC-2026-0099", response.orderCode());
        assertEquals("SN-FUJI-7788", response.serialNumber());
        assertEquals("Công ty TNHH Điện Cơ An Phát", response.customerName());
        assertEquals("0912345678", response.customerPhone());
        assertEquals(LocalDate.of(2026, 12, 15), response.receivedDate());
        assertEquals("Nguyễn Kỹ Thuật", response.requestedByName());

        verify(repairTimelineRepository).saveAndFlush(any());
        verify(notificationService).sendToRoles(
                eq(List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN)),
                eq(NotificationType.INVERTER_TRANSFER_REQUESTED),
                contains("SC-2026-0099"),
                contains("SN-FUJI-7788"),
                eq("INVERTER_TRANSFER"),
                eq(response.id().toString()),
                eq(true)
        );
    }

    @Test
    @DisplayName("Không cho phép tạo trùng yêu cầu chuyển kho khi đơn đang có yêu cầu PENDING")
    void createRequest_DuplicatePending_ThrowsBusinessException() {
        RepairOrder order = RepairOrder.builder()
                .orderCode("SC-2026-0100")
                .status(RepairStatus.IN_PROGRESS)
                .build();
        order.setId(orderId);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(transferRequestRepository.existsByRepairOrderIdAndStatusAndIsDeletedFalse(orderId, InverterTransferStatus.PENDING))
                .thenReturn(true);

        CreateInverterTransferRequest req = new CreateInverterTransferRequest(
                orderId, null, null, null, null, null, null, null, null, null, "Lý do", null
        );

        assertThrows(BusinessException.class, () -> transferService.createRequest(req, staffId));
        verify(notificationService, never()).sendToRoles(any(), any(), any(), any(), any(), any(), anyBoolean());
    }

    @Test
    @DisplayName("Admin chấp nhận yêu cầu -> tạo InverterItem trong Kho Biến Tần, ghi timeline và báo lại nhân viên")
    void approve_CreatesInverterAndNotifiesRequester() {
        UUID reqId = UUID.randomUUID();
        UUID createdInvId = UUID.randomUUID();

        UUID customerId = UUID.randomUUID();
        LocalDate receivedDate = LocalDate.of(2026, 12, 15);
        InverterTransferRequest pending = InverterTransferRequest.builder()
                .repairOrderId(orderId)
                .orderCode("SC-2026-0099")
                .customerId(customerId)
                .customerName("Công ty An Phát")
                .customerPhone("0912345678")
                .receivedDate(receivedDate)
                .inverterName("Biến tần Fuji Frenic 15kW")
                .brand("Fuji")
                .model("FRN15G1S-4A")
                .serialNumber("SN-FUJI-7788")
                .conditionStatus(InverterCondition.REPAIRED)
                .targetLocation("KHO-BT2")
                .reason("Chuyển kho")
                .status(InverterTransferStatus.PENDING)
                .requestedBy(staffId)
                .requestedAt(Instant.now())
                .build();
        pending.setId(reqId);

        InverterItem created = InverterItem.builder()
                .qrCode("SN-FUJI-7788")
                .name("Biến tần Fuji Frenic 15kW")
                .serialNumber("SN-FUJI-7788")
                .location("KHO-BT2")
                .status(InverterStatus.AVAILABLE)
                .conditionStatus(InverterCondition.LIKENEW)
                .sourceRepairOrderId(orderId)
                .sourceOrderCode("SC-2026-0099")
                .customerId(customerId)
                .customerName("Công ty An Phát")
                .customerPhone("0912345678")
                .receivedDate(receivedDate)
                .build();
        created.setId(createdInvId);

        UserEntity admin = UserEntity.builder().fullName("Quản Trị Viên").build();
        admin.setId(adminId);

        when(transferRequestRepository.findByIdAndIsDeletedFalse(reqId)).thenReturn(Optional.of(pending));
        when(inverterService.createFromApprovedTransfer(
                eq(orderId), eq("SC-2026-0099"), eq(customerId), eq("Công ty An Phát"), eq("0912345678"), eq(receivedDate),
                eq("Biến tần Fuji Frenic 15kW"),
                eq("Fuji"), eq("FRN15G1S-4A"), any(), any(), eq("SN-FUJI-7788"),
                eq(InverterCondition.LIKENEW), eq("KHO-BT2"), any(), eq("Chuyển kho"),
                eq("Đã kiểm tra đạt"), eq(adminId)
        )).thenReturn(created);
        when(transferRequestRepository.saveAndFlush(any(InverterTransferRequest.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findByIdAndIsDeletedFalse(adminId)).thenReturn(Optional.of(admin));
        when(userRepository.findByIdAndIsDeletedFalse(staffId)).thenReturn(Optional.empty());

        InverterTransferRequestResponse res = transferService.approve(
                reqId,
                new ReviewInverterTransferRequest("KHO-BT2", null, InverterCondition.LIKENEW, null, null, null, "Đã kiểm tra đạt"),
                adminId
        );

        assertEquals("APPROVED", res.status());
        assertEquals(createdInvId, res.createdInverterId());
        assertEquals("SN-FUJI-7788", res.createdInverterQrCode());
        assertEquals("Quản Trị Viên", res.reviewedByName());

        verify(repairTimelineRepository).saveAndFlush(any());
        verify(notificationService).sendToUser(
                eq(staffId),
                eq(NotificationType.INVERTER_TRANSFER_REVIEWED),
                contains("SC-2026-0099"),
                contains("SN-FUJI-7788"),
                eq("INVERTER_TRANSFER"),
                eq(reqId.toString()),
                eq(true)
        );
    }

    @Test
    @DisplayName("Admin từ chối yêu cầu -> cập nhật REJECTED, không tạo biến tần trong kho và báo lại nhân viên")
    void reject_MarksRejectedAndNotifiesRequester() {
        UUID reqId = UUID.randomUUID();
        InverterTransferRequest pending = InverterTransferRequest.builder()
                .repairOrderId(orderId)
                .orderCode("SC-2026-0105")
                .inverterName("Biến tần Delta 5.5kW")
                .status(InverterTransferStatus.PENDING)
                .requestedBy(staffId)
                .requestedAt(Instant.now())
                .build();
        pending.setId(reqId);

        UserEntity admin = UserEntity.builder().fullName("Admin Kho").build();
        admin.setId(adminId);

        when(transferRequestRepository.findByIdAndIsDeletedFalse(reqId)).thenReturn(Optional.of(pending));
        when(transferRequestRepository.saveAndFlush(any(InverterTransferRequest.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findByIdAndIsDeletedFalse(adminId)).thenReturn(Optional.of(admin));
        when(userRepository.findByIdAndIsDeletedFalse(staffId)).thenReturn(Optional.empty());

        InverterTransferRequestResponse res = transferService.reject(
                reqId,
                new ReviewInverterTransferRequest(null, null, null, null, null, null, "Khách báo sẽ nhận lại máy"),
                adminId
        );

        assertEquals("REJECTED", res.status());
        assertNull(res.createdInverterId());
        assertEquals("Khách báo sẽ nhận lại máy", res.reviewNote());

        verify(inverterService, never()).createFromApprovedTransfer(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any());
        verify(repairTimelineRepository).saveAndFlush(any());
        verify(notificationService).sendToUser(
                eq(staffId),
                eq(NotificationType.INVERTER_TRANSFER_REVIEWED),
                contains("Từ chối"),
                contains("Khách báo sẽ nhận lại máy"),
                eq("INVERTER_TRANSFER"),
                eq(reqId.toString()),
                eq(true)
        );
    }
}
