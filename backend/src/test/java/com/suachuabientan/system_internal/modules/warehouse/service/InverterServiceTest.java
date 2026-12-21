package com.suachuabientan.system_internal.modules.warehouse.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.util.QrCodeGenerator;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.CreateInverterRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.InverterCheckoutRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.InverterReturnRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterBatchCreateResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterCheckoutResponse;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterCheckout;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterItem;
import com.suachuabientan.system_internal.modules.warehouse.entity.StoreLocation;
import com.suachuabientan.system_internal.modules.warehouse.enums.CheckoutStatus;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterCheckoutRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterItemRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.StockMovementRepository;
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
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class InverterServiceTest {

    @Mock
    private InverterItemRepository inverterItemRepository;
    @Mock
    private InverterCheckoutRepository inverterCheckoutRepository;
    @Mock
    private StoreLocationRepository storeLocationRepository;
    @Mock
    private StockMovementRepository stockMovementRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private CustomerRepository customerRepository;
    @Mock
    private RepairOrderRepository repairOrderRepository;
    @Mock
    private QrCodeGenerator qrCodeGenerator;

    @InjectMocks
    private InverterService inverterService;

    private UUID userId;

    @BeforeEach
    void setUp() {
        userId = UUID.randomUUID();
    }

    @Test
    @DisplayName("Không cho phép tạo biến tần mới khi để trống số Serial (S/N)")
    void create_BlankSerialNumber_ThrowsBusinessException() {
        CreateInverterRequest req = new CreateInverterRequest(
                "Biến tần Delta",
                "Delta",
                null,
                "7.5kW",
                "3P 380V",
                "   ",
                null,
                InverterCondition.LIKENEW,
                null,
                null,
                null,
                null,
                null,
                1
        );

        BusinessException ex = assertThrows(BusinessException.class, () -> inverterService.create(req, userId));
        assertTrue(ex.getMessage().contains("Serial"));
        verify(inverterItemRepository, never()).save(any());
    }

    @Test
    @DisplayName("Tạo biến tần chỉ nhập số S/N (để trống các thông tin khác) vẫn thành công và tự đặt tên + QR theo S/N")
    void create_OnlySerialNumber_SucceedsWithDefaultNameAndQr() {
        when(inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse("SN-ONLY-001")).thenReturn(false);
        when(inverterItemRepository.existsByQrCode("SN-ONLY-001")).thenReturn(false);
        when(inverterItemRepository.save(any(InverterItem.class))).thenAnswer(inv -> {
            InverterItem item = inv.getArgument(0);
            item.setId(UUID.randomUUID());
            return item;
        });

        CreateInverterRequest req = new CreateInverterRequest(
                null,
                null,
                null,
                null,
                null,
                "SN-ONLY-001",
                null,
                null,
                null,
                null,
                null,
                null,
                null,
                1
        );

        InverterBatchCreateResponse response = inverterService.create(req, userId);

        assertEquals(1, response.count());
        assertEquals("SN-ONLY-001", response.items().get(0).qrCode());
        assertEquals("SN-ONLY-001", response.items().get(0).serialNumber());
        assertEquals("Biến tần SN-ONLY-001", response.items().get(0).name());
    }

    @Test
    @DisplayName("Tạo biến tần gắn mã đơn hàng tự động ánh xạ thông tin đơn hàng, khách hàng và ngày nhận")
    void create_WithLinkedOrder_MapsCustomerAndReceivedDate() {
        UUID orderId = UUID.randomUUID();
        UUID customerId = UUID.randomUUID();
        RepairOrder order = RepairOrder.builder()
                .orderCode("SC-2026-0555")
                .customerId(customerId)
                .customerName("Công ty Cơ Khí Minh Phát")
                .customerPhone("0909123456")
                .build();
        order.setId(orderId);
        order.setCreatedAt(Instant.parse("2026-12-10T03:00:00Z"));

        when(repairOrderRepository.findByOrderCodeAndIsDeletedFalse("SC-2026-0555")).thenReturn(Optional.of(order));
        when(inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse("SN-MP-555")).thenReturn(false);
        when(inverterItemRepository.existsByQrCode("SN-MP-555")).thenReturn(false);
        when(inverterItemRepository.save(any(InverterItem.class))).thenAnswer(inv -> {
            InverterItem item = inv.getArgument(0);
            item.setId(UUID.randomUUID());
            return item;
        });

        CreateInverterRequest req = new CreateInverterRequest(
                null,
                "Yaskawa",
                null,
                "11kW",
                "3P 380V",
                "SN-MP-555",
                null,
                InverterCondition.REPAIRED,
                null,
                null,
                null,
                "SC-2026-0555",
                null,
                null,
                null,
                null,
                null,
                null,
                1
        );

        InverterBatchCreateResponse response = inverterService.create(req, userId);

        assertEquals(1, response.count());
        var item = response.items().get(0);
        assertEquals(orderId, item.sourceRepairOrderId());
        assertEquals("SC-2026-0555", item.sourceOrderCode());
        assertEquals(customerId, item.customerId());
        assertEquals("Công ty Cơ Khí Minh Phát", item.customerName());
        assertEquals("0909123456", item.customerPhone());
        assertEquals(LocalDate.of(2026, 12, 10), item.receivedDate());
    }

    @Test
    @DisplayName("Tạo biến tần liên kết trực tiếp customerId trong hệ thống sẽ tự ánh xạ tên và SĐT khách hàng")
    void create_WithLinkedSystemCustomer_MapsCustomerInfo() {
        UUID customerId = UUID.randomUUID();
        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("KH-009");
        customer.setCustomerName("Nhà máy Thép Hòa Bình");
        customer.setPhone("0988777666");

        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse("SN-HB-009")).thenReturn(false);
        when(inverterItemRepository.existsByQrCode("SN-HB-009")).thenReturn(false);
        when(inverterItemRepository.save(any(InverterItem.class))).thenAnswer(inv -> {
            InverterItem item = inv.getArgument(0);
            item.setId(UUID.randomUUID());
            return item;
        });

        CreateInverterRequest req = new CreateInverterRequest(
                null,
                "Delta",
                null,
                "22kW",
                "3P 380V",
                "SN-HB-009",
                null,
                InverterCondition.LIKENEW,
                null,
                null,
                null,
                null,
                customerId,
                null,
                null,
                null,
                null,
                null,
                1
        );

        InverterBatchCreateResponse response = inverterService.create(req, userId);

        assertEquals(1, response.count());
        var item = response.items().get(0);
        assertEquals(customerId, item.customerId());
        assertEquals("Nhà máy Thép Hòa Bình", item.customerName());
        assertEquals("0988777666", item.customerPhone());
    }

    @Test
    @DisplayName("Tạo hàng loạt 3 biến tần với 3 số S/N riêng biệt sẽ sinh đúng 3 mã QR theo S/N")
    void create_Batch3UnitsWithSerials_GeneratesDistinctQrCodes() {
        when(inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse(anyString())).thenReturn(false);
        when(inverterItemRepository.existsByQrCode(anyString())).thenReturn(false);
        when(storeLocationRepository.findByCodeIgnoreCaseAndIsDeletedFalse("KHO-BT1"))
                .thenReturn(Optional.of(locationWithCode("KHO-BT1")));
        when(storeLocationRepository.findByIdAndIsDeletedFalse(any()))
                .thenReturn(Optional.of(locationWithCode("KHO-BT1")));
        when(inverterItemRepository.save(any(InverterItem.class))).thenAnswer(inv -> {
            InverterItem item = inv.getArgument(0);
            item.setId(UUID.randomUUID());
            return item;
        });

        CreateInverterRequest req = new CreateInverterRequest(
                "Biến tần Delta VFD-E 7.5kW",
                "Delta",
                null,
                "7.5kW",
                "3P 380V",
                "SN-001, SN-002, SN-003",
                null,
                InverterCondition.LIKENEW,
                "KHO-BT1",
                null,
                null,
                "Hàng nhập kho",
                null,
                3
        );

        InverterBatchCreateResponse response = inverterService.create(req, userId);

        assertEquals(3, response.count());
        assertEquals(List.of("SN-001", "SN-002", "SN-003"),
                response.items().stream().map(i -> i.qrCode()).toList());
        verify(stockMovementRepository, times(3)).save(any());
    }

    @Test
    @DisplayName("Xuất kho và trả biến tần cập nhật trạng thái AVAILABLE <-> CHECKED_OUT đúng chuẩn")
    void checkoutAndReturn_UpdatesStatusCorrectly() {
        UUID invId = UUID.randomUUID();
        InverterItem item = InverterItem.builder()
                .qrCode("SN-ABB-550")
                .serialNumber("SN-ABB-550")
                .name("Biến tần ABB ACS550")
                .status(InverterStatus.AVAILABLE)
                .conditionStatus(InverterCondition.REPAIRED)
                .build();
        item.setId(invId);

        when(inverterItemRepository.findByIdAndIsDeletedFalse(invId)).thenReturn(Optional.of(item));
        when(inverterItemRepository.save(any(InverterItem.class))).thenAnswer(inv -> inv.getArgument(0));
        when(inverterCheckoutRepository.save(any(InverterCheckout.class))).thenAnswer(inv -> {
            InverterCheckout c = inv.getArgument(0);
            if (c.getId() == null) c.setId(UUID.randomUUID());
            return c;
        });

        InverterCheckoutResponse checkoutRes = inverterService.checkout(
                invId,
                new InverterCheckoutRequest(null, "Cho khách mượn dự phòng", "Công ty ABC", "Test note"),
                userId
        );

        assertEquals(InverterStatus.CHECKED_OUT, item.getStatus());
        assertEquals("OPEN", checkoutRes.checkoutStatus());

        InverterCheckout activeCheckout = InverterCheckout.builder()
                .inverterItemId(invId)
                .takenBy(userId)
                .takenAt(Instant.now())
                .checkoutStatus(CheckoutStatus.OPEN)
                .build();
        activeCheckout.setId(checkoutRes.id());

        when(inverterCheckoutRepository.findActiveByInverterItemIdAndTakenBy(invId, userId))
                .thenReturn(Optional.of(activeCheckout));

        InverterCheckoutResponse returnRes = inverterService.returnInverter(
                invId,
                userId,
                false,
                new InverterReturnRequest(null, InverterCondition.LIKENEW, null, null, "Hoạt động tốt")
        );

        assertEquals(InverterStatus.AVAILABLE, item.getStatus());
        assertEquals(InverterCondition.LIKENEW, item.getConditionStatus());
        assertEquals("RETURNED", returnRes.checkoutStatus());
    }

    @Test
    @DisplayName("Không cho phép xóa biến tần đang được xuất/mượn")
    void delete_CheckedOutInverter_ThrowsBusinessException() {
        UUID invId = UUID.randomUUID();
        InverterItem item = InverterItem.builder()
                .qrCode("SN-BUSY-1234")
                .serialNumber("SN-BUSY-1234")
                .name("Biến tần Siemens")
                .status(InverterStatus.CHECKED_OUT)
                .build();
        item.setId(invId);

        when(inverterItemRepository.findByIdAndIsDeletedFalse(invId)).thenReturn(Optional.of(item));

        assertThrows(BusinessException.class, () -> inverterService.delete(invId, userId));
        verify(inverterItemRepository, never()).save(any());
    }

    private StoreLocation locationWithCode(String code) {
        StoreLocation loc = StoreLocation.builder()
                .code(code)
                .name("Kệ " + code)
                .qrCode(code)
                .build();
        loc.setId(UUID.randomUUID());
        return loc;
    }
}
