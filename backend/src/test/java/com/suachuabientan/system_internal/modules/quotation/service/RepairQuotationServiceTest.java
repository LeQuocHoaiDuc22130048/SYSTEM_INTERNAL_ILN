package com.suachuabientan.system_internal.modules.quotation.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import com.suachuabientan.system_internal.modules.quotation.dto.*;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairPaymentProof;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotation;
import com.suachuabientan.system_internal.modules.quotation.enums.PaymentProofStatus;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationItemDecision;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationStatus;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairPaymentProofRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairQuotationItemRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairQuotationRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockMultipartFile;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class RepairQuotationServiceTest {

    @Mock private RepairQuotationRepository quotationRepository;
    @Mock private RepairQuotationItemRepository quotationItemRepository;
    @Mock private RepairPaymentProofRepository paymentProofRepository;
    @Mock private RepairOrderRepository repairOrderRepository;
    @Mock private RepairTimelineRepository repairTimelineRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private PortalSupportConfigService portalSupportConfigService;
    @Mock private NotificationService notificationService;
    @Mock private RepairMediaStorageService repairMediaStorageService;

    private RepairQuotationService service;
    private UUID staffId;
    private UUID customerUserId;
    private UUID customerId;
    private Customer customer;
    private CustomerAccount customerAccount;

    @BeforeEach
    void setUp() {
        service = new RepairQuotationService(
                quotationRepository,
                quotationItemRepository,
                paymentProofRepository,
                repairOrderRepository,
                repairTimelineRepository,
                customerRepository,
                customerAccountRepository,
                portalSupportConfigService,
                notificationService,
                repairMediaStorageService,
                new ObjectMapper()
        );

        staffId = UUID.randomUUID();
        customerUserId = UUID.randomUUID();
        customerId = UUID.randomUUID();

        customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("KH-001");
        customer.setCustomerName("Anh Quang Solar");
        customer.setPhone("0909123456");

        customerAccount = CustomerAccount.builder()
                .userId(customerUserId)
                .customerId(customerId)
                .contactName("A. Quang")
                .active(true)
                .build();

        lenient().when(portalSupportConfigService.getSupportConfig()).thenReturn(
                PortalSupportConfigResponse.builder()
                        .bankName("MB Bank (Quân Đội)")
                        .bankBin("970422")
                        .bankAccountNumber("9964266771")
                        .bankAccountHolder("CONG TY TNHH KY THUAT CONG NGHE")
                        .build()
        );
        lenient().when(paymentProofRepository.findByQuotationIdAndIsDeletedFalseOrderByCreatedAtDesc(any()))
                .thenReturn(List.of());
    }

    @Test
    void createQuotation_multiDeviceSameCustomer_calculatesTotalsAndSends() {
        UUID orderId1 = UUID.randomUUID();
        UUID orderId2 = UUID.randomUUID();

        RepairOrder order1 = RepairOrder.builder()
                .orderCode("RO-20261113-001")
                .deviceName("Huawei 110ktl-m0")
                .serialNumber("SN-001")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(RepairStatus.CHECKED)
                .receivedBy(staffId)
                .receivedAt(Instant.now())
                .build();
        order1.setId(orderId1);

        RepairOrder order2 = RepairOrder.builder()
                .orderCode("RO-20261113-002")
                .deviceName("Sungrow SG110CX")
                .serialNumber("SN-002")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(RepairStatus.CHECKED)
                .receivedBy(staffId)
                .receivedAt(Instant.now())
                .build();
        order2.setId(orderId2);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId1)).thenReturn(Optional.of(order1));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId2)).thenReturn(Optional.of(order2));
        when(quotationItemRepository.findOrderIdsWithActiveQuotations(any(), any())).thenReturn(List.of());
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(quotationRepository.existsByQuoteCode(any())).thenReturn(false);
        when(quotationRepository.save(any())).thenAnswer(inv -> {
            RepairQuotation q = inv.getArgument(0);
            if (q.getId() == null) q.setId(UUID.randomUUID());
            q.getItems().forEach(i -> {
                if (i.getId() == null) i.setId(UUID.randomUUID());
            });
            return q;
        });
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        CreateQuotationRequest request = new CreateQuotationRequest(
                customerId,
                null,
                "Gửi duyệt 2 máy",
                null,
                true,
                List.of(
                        new CreateQuotationItemRequest(
                                orderId1,
                                List.of(new DiagnosedErrorDto("Hỏng công suất vào/ra", "HIGH")),
                                List.of(
                                        new QuotationLineItemRequest("Thay Module IGBT", 2, new BigDecimal("1600000")),
                                        new QuotationLineItemRequest("Công kỹ thuật", 1, new BigDecimal("700000"))
                                ),
                                null
                        ),
                        new CreateQuotationItemRequest(
                                orderId2,
                                List.of(new DiagnosedErrorDto("Cháy relay", "MEDIUM")),
                                List.of(new QuotationLineItemRequest("Thay cụm Relay", 1, new BigDecimal("950000"))),
                                null
                        )
                )
        );

        QuotationResponse response = service.createQuotation(request, staffId);

        assertEquals(QuotationStatus.SENT, response.status());
        assertEquals(2, response.itemCount());
        assertEquals(0, new BigDecimal("4850000").compareTo(response.totalEstimatedAmount()));
        assertEquals(0, new BigDecimal("3900000").compareTo(response.items().get(0).baseCost()));
        assertEquals(2, response.items().get(0).warrantyOptions().size());
        assertNotNull(response.bankInfo().vietQrPayload());
        assertFalse(response.bankInfo().vietQrPayload().isBlank());
        verify(repairTimelineRepository, times(2)).save(any());
        verify(notificationService, times(1)).sendToUser(eq(customerUserId), any(), any(), any(), any(), any(), eq(true));
    }

    @Test
    void createQuotation_differentCustomers_throwsBusinessException() {
        UUID orderId1 = UUID.randomUUID();
        UUID orderId2 = UUID.randomUUID();
        RepairOrder order1 = RepairOrder.builder().orderCode("RO-1").deviceName("M1").customerId(customerId).status(RepairStatus.CHECKED).build();
        order1.setId(orderId1);
        RepairOrder order2 = RepairOrder.builder().orderCode("RO-2").deviceName("M2").customerId(UUID.randomUUID()).status(RepairStatus.CHECKED).build();
        order2.setId(orderId2);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId1)).thenReturn(Optional.of(order1));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId2)).thenReturn(Optional.of(order2));

        CreateQuotationRequest request = new CreateQuotationRequest(
                null, null, null, null, true,
                List.of(
                        new CreateQuotationItemRequest(orderId1, List.of(), List.of(new QuotationLineItemRequest("A", 1, BigDecimal.TEN)), null),
                        new CreateQuotationItemRequest(orderId2, List.of(), List.of(new QuotationLineItemRequest("B", 1, BigDecimal.TEN)), null)
                )
        );

        assertThrows(BusinessException.class, () -> service.createQuotation(request, staffId));
    }

    @Test
    void respondToQuotation_partialApproval_updatesOrdersAndTotalsCorrectly() {
        UUID quotationId = UUID.randomUUID();
        UUID orderId1 = UUID.randomUUID();
        UUID orderId2 = UUID.randomUUID();

        RepairOrder order1 = RepairOrder.builder()
                .orderCode("RO-20261113-001").deviceName("Huawei 110ktl").customerId(customerId)
                .status(RepairStatus.CHECKED).receivedBy(staffId).build();
        order1.setId(orderId1);

        RepairOrder order2 = RepairOrder.builder()
                .orderCode("RO-20261113-002").deviceName("Sungrow 110CX").customerId(customerId)
                .status(RepairStatus.CHECKED).receivedBy(staffId).build();
        order2.setId(orderId2);

        String warrantyJson = "[{\"code\":\"STANDARD_6M\",\"label\":\"Bảo hành 6 tháng\",\"description\":\"Gói tiêu chuẩn\",\"months\":6,\"fee\":0}," +
                "{\"code\":\"EXTENDED_12M\",\"label\":\"Bảo hành 1 năm\",\"description\":\"Toàn diện\",\"months\":12,\"fee\":500000}]";

        var item1 = com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationItem.builder()
                .repairOrderId(orderId1).orderCode("RO-20261113-001").deviceName("Huawei 110ktl")
                .baseCost(new BigDecimal("4850000")).warrantyOptionsJson(warrantyJson)
                .decision(QuotationItemDecision.PENDING).build();
        item1.setId(UUID.randomUUID());

        var item2 = com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationItem.builder()
                .repairOrderId(orderId2).orderCode("RO-20261113-002").deviceName("Sungrow 110CX")
                .baseCost(new BigDecimal("2000000")).warrantyOptionsJson(warrantyJson)
                .decision(QuotationItemDecision.PENDING).build();
        item2.setId(UUID.randomUUID());

        RepairQuotation quotation = RepairQuotation.builder()
                .quoteCode("QT-20261113-001")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(QuotationStatus.SENT)
                .totalEstimatedAmount(new BigDecimal("6850000"))
                .items(List.of(item1, item2))
                .build();
        quotation.setId(quotationId);
        quotation.setCreatedBy(staffId);

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, customerId))
                .thenReturn(Optional.of(quotation));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId1)).thenReturn(Optional.of(order1));
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId2)).thenReturn(Optional.of(order2));
        when(quotationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        RespondQuotationRequest request = new RespondQuotationRequest(List.of(
                new QuotationItemDecisionRequest(item1.getId(), QuotationItemDecision.APPROVED, "EXTENDED_12M", null),
                new QuotationItemDecisionRequest(item2.getId(), QuotationItemDecision.REJECTED, null, "Chi phí cao")
        ));

        QuotationResponse response = service.respondToQuotation(quotationId, customerUserId, request);

        assertEquals(QuotationStatus.PARTIAL_APPROVED, response.status());
        assertEquals(1, response.approvedItemCount());
        assertEquals(1, response.rejectedItemCount());
        assertEquals(0, new BigDecimal("5350000").compareTo(response.totalApprovedAmount()));
        assertEquals(RepairStatus.IN_PROGRESS, order1.getStatus());
        assertEquals(RepairStatus.CANCELLED, order2.getStatus());

        // Second submission must fail (idempotency)
        assertThrows(BusinessException.class, () -> service.respondToQuotation(quotationId, customerUserId, request));
    }

    @Test
    void submitAndVerifyPaymentProof_happyPath() {
        UUID quotationId = UUID.randomUUID();
        RepairQuotation quotation = RepairQuotation.builder()
                .quoteCode("QT-20261113-001")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(QuotationStatus.APPROVED)
                .totalApprovedAmount(new BigDecimal("5350000"))
                .items(List.of())
                .build();
        quotation.setId(quotationId);
        quotation.setCreatedBy(staffId);

        MockMultipartFile file = new MockMultipartFile("file", "receipt.jpg", "image/jpeg", new byte[]{1, 2, 3});

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, customerId))
                .thenReturn(Optional.of(quotation));
        when(repairMediaStorageService.store(any(), eq(RepairMediaType.IMAGE)))
                .thenReturn(new RepairMediaStorageService.StoredMedia("/api/v1/repair-media/abc.jpg", "receipt.jpg"));
        when(paymentProofRepository.save(any())).thenAnswer(inv -> {
            RepairPaymentProof p = inv.getArgument(0);
            if (p.getId() == null) p.setId(UUID.randomUUID());
            return p;
        });

        PaymentProofResponse proofRes = service.submitPaymentProof(quotationId, customerUserId, file, null, "Đã CK");
        assertEquals(PaymentProofStatus.PENDING_VERIFY, proofRes.status());
        assertEquals("QT-20261113-001", proofRes.transferContent());
        assertEquals(0, new BigDecimal("5350000").compareTo(proofRes.amount()));

        RepairPaymentProof storedProof = RepairPaymentProof.builder()
                .quotationId(quotationId)
                .amount(new BigDecimal("5350000"))
                .transferContent("QT-20261113-001")
                .proofFileUrl("/api/v1/repair-media/abc.jpg")
                .status(PaymentProofStatus.PENDING_VERIFY)
                .build();
        storedProof.setId(proofRes.id());

        when(paymentProofRepository.findByIdAndIsDeletedFalse(proofRes.id())).thenReturn(Optional.of(storedProof));
        when(quotationRepository.findByIdAndIsDeletedFalse(quotationId)).thenReturn(Optional.of(quotation));

        PaymentProofResponse verified = service.verifyPaymentProof(proofRes.id(), staffId, new VerifyPaymentProofRequest(true, null));
        assertEquals(PaymentProofStatus.VERIFIED, verified.status());
        assertEquals(staffId, verified.verifiedBy());
    }

    @Test
    void createAndUpdateQuotation_supportsFaultPricingDiscountAndEditing() {
        UUID orderId = UUID.randomUUID();
        RepairOrder order = RepairOrder.builder()
                .orderCode("RO-20261128-001")
                .deviceName("Kaco 92kw")
                .serialNumber("KC-001")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(RepairStatus.CHECKED)
                .description("chết công suất, hỏng relay")
                .receivedBy(staffId)
                .receivedAt(Instant.now())
                .build();
        order.setId(orderId);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(quotationItemRepository.findOrderIdsWithActiveQuotations(any(), any())).thenReturn(List.of());
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(quotationRepository.existsByQuoteCode(any())).thenReturn(false);

        final RepairQuotation[] savedRef = new RepairQuotation[1];
        when(quotationRepository.save(any())).thenAnswer(inv -> {
            RepairQuotation q = inv.getArgument(0);
            if (q.getId() == null) q.setId(UUID.randomUUID());
            q.getItems().forEach(i -> {
                if (i.getId() == null) i.setId(UUID.randomUUID());
            });
            savedRef[0] = q;
            return q;
        });

        // Create quotation directly from priced technical faults + discount (without manual lineItems)
        CreateQuotationRequest createReq = new CreateQuotationRequest(
                customerId,
                "Báo giá Kaco 92kw",
                "Áp giá theo lỗi kỹ thuật",
                null,
                false,
                List.of(new CreateQuotationItemRequest(
                        orderId,
                        List.of(
                                new DiagnosedErrorDto(null, "Chết công suất IGBT", "CRITICAL", 1, new BigDecimal("2800000"), null, "Cháy nặng +300k"),
                                new DiagnosedErrorDto(null, "Hỏng relay đóng ngắt", "MEDIUM", 2, new BigDecimal("750000"), null, null)
                        ),
                        List.of(),
                        null,
                        new BigDecimal("300000")
                ))
        );

        QuotationResponse created = service.createQuotation(createReq, staffId);
        // Gross = 2,800,000 + 2*750,000 = 4,300,000; Discount = 300,000 -> Net baseCost = 4,000,000
        assertEquals(QuotationStatus.DRAFT, created.status());
        assertEquals(0, new BigDecimal("4000000").compareTo(created.totalEstimatedAmount()));
        assertEquals(0, new BigDecimal("300000").compareTo(created.items().get(0).discountAmount()));
        assertEquals(2, created.items().get(0).lineItems().size());

        when(quotationRepository.findByIdAndIsDeletedFalse(created.id())).thenReturn(Optional.of(savedRef[0]));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        // Now edit the quotation prices and send to customer
        UpdateQuotationRequest updateReq = new UpdateQuotationRequest(
                "Báo giá Kaco 92kw (Đã điều chỉnh)",
                "Hỗ trợ thêm giá cho khách quen",
                null,
                true,
                false,
                List.of(new CreateQuotationItemRequest(
                        orderId,
                        List.of(
                                new DiagnosedErrorDto(null, "Chết công suất IGBT", "CRITICAL", 1, new BigDecimal("2500000"), null, null),
                                new DiagnosedErrorDto(null, "Hỏng relay đóng ngắt", "MEDIUM", 1, new BigDecimal("700000"), null, null)
                        ),
                        List.of(),
                        null,
                        new BigDecimal("200000")
                ))
        );

        QuotationResponse updated = service.updateQuotation(created.id(), updateReq, staffId);
        assertEquals(QuotationStatus.SENT, updated.status());
        assertEquals("Báo giá Kaco 92kw (Đã điều chỉnh)", updated.title());
        assertEquals(0, new BigDecimal("3000000").compareTo(updated.totalEstimatedAmount()));
    }

    private CustomUserDetails userDetailsOf(UUID id, UserRole role) {
        UserEntity entity = UserEntity.builder()
                .username(role.name().toLowerCase())
                .passwordHash("encoded")
                .fullName(role.name())
                .role(role)
                .status(UserStatus.ACTIVE)
                .build();
        entity.setId(id);
        return new CustomUserDetails(entity);
    }

    @Test
    void staffCreateQuotation_goesToPendingApproval_notifiesManagersAndHiddenFromCustomer() {
        UUID orderId = UUID.randomUUID();
        RepairOrder order = RepairOrder.builder()
                .orderCode("RO-20261130-001")
                .deviceName("Huawei 100KTL")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(RepairStatus.CHECKED)
                .receivedBy(staffId)
                .build();
        order.setId(orderId);

        RepairQuotation[] savedRef = new RepairQuotation[1];
        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(quotationItemRepository.findOrderIdsWithActiveQuotations(any(), any())).thenReturn(List.of());
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(quotationRepository.existsByQuoteCode(any())).thenReturn(false);
        when(quotationRepository.save(any())).thenAnswer(inv -> {
            RepairQuotation q = inv.getArgument(0);
            if (q.getId() == null) q.setId(UUID.randomUUID());
            q.getItems().forEach(i -> {
                if (i.getId() == null) i.setId(UUID.randomUUID());
            });
            savedRef[0] = q;
            return q;
        });

        CreateQuotationRequest req = new CreateQuotationRequest(
                customerId,
                "Báo giá từ nhân viên",
                null,
                null,
                true,
                List.of(new CreateQuotationItemRequest(
                        orderId,
                        List.of(new DiagnosedErrorDto("Hỏng IGBT", "HIGH")),
                        List.of(new QuotationLineItemRequest("Thay IGBT", 1, new BigDecimal("2500000"))),
                        null
                ))
        );

        CustomUserDetails staffUser = userDetailsOf(staffId, UserRole.TECHNICIAN);
        QuotationResponse created = service.createQuotation(req, staffUser);

        assertEquals(QuotationStatus.PENDING_APPROVAL, created.status());
        assertNull(created.sentAt());
        assertEquals(staffId, created.submittedBy());
        assertNotNull(created.submittedForApprovalAt());

        // Notifies managers, NOT customer
        verify(notificationService, times(1)).sendToRoles(
                any(), eq(NotificationType.QUOTATION_PENDING_APPROVAL), any(), any(), eq("REPAIR_QUOTATION"), any(), eq(true));
        verify(notificationService, never()).sendToUser(eq(customerUserId), any(), any(), any(), any(), any(), anyBoolean());

        // Hidden from customer portal detail & list filter
        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(customerAccount));
        when(quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(created.id(), customerId))
                .thenReturn(Optional.of(savedRef[0]));
        assertThrows(ResourceNotFoundException.class,
                () -> service.getMyQuotationDetail(customerUserId, created.id()));
        assertTrue(service.getMyQuotations(
                customerUserId, QuotationStatus.PENDING_APPROVAL, org.springframework.data.domain.Pageable.unpaged()
        ).isEmpty());
    }

    @Test
    void managerApproveAndRejectQuotationApproval_worksAndEnforcesRole() {
        UUID quotationId = UUID.randomUUID();
        UUID orderId = UUID.randomUUID();
        UUID managerId = UUID.randomUUID();

        var item = com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationItem.builder()
                .repairOrderId(orderId)
                .orderCode("RO-20261130-002")
                .deviceName("Sungrow 110CX")
                .baseCost(new BigDecimal("3000000"))
                .warrantyFee(BigDecimal.ZERO)
                .finalAmount(new BigDecimal("3000000"))
                .decision(QuotationItemDecision.PENDING)
                .build();
        item.setId(UUID.randomUUID());

        RepairQuotation quotation = RepairQuotation.builder()
                .quoteCode("QT-20261130-001")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(QuotationStatus.PENDING_APPROVAL)
                .submittedBy(staffId)
                .submittedForApprovalAt(Instant.now())
                .totalEstimatedAmount(new BigDecimal("3000000"))
                .totalApprovedAmount(BigDecimal.ZERO)
                .items(List.of(item))
                .build();
        quotation.setId(quotationId);

        when(quotationRepository.findByIdAndIsDeletedFalse(quotationId)).thenReturn(Optional.of(quotation));
        when(quotationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(customerAccountRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId))
                .thenReturn(List.of(customerAccount));

        // 1. Non-manager cannot approve -> 403 BusinessException
        CustomUserDetails staffUser = userDetailsOf(staffId, UserRole.EMPLOYEE);
        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.reviewQuotationApproval(quotationId, new ReviewQuotationApprovalRequest(true, null), staffUser));
        assertEquals(403, forbidden.getStatusCode());

        // 2. Manager rejects -> returns to DRAFT with adminRejectionReason and notifies submitter
        CustomUserDetails adminUser = userDetailsOf(managerId, UserRole.ADMIN);
        QuotationResponse rejected = service.reviewQuotationApproval(
                quotationId, new ReviewQuotationApprovalRequest(false, "Giá linh kiện cần kiểm tra lại"), adminUser);
        assertEquals(QuotationStatus.DRAFT, rejected.status());
        assertEquals("Giá linh kiện cần kiểm tra lại", rejected.adminRejectionReason());
        verify(notificationService, times(1)).sendToUser(
                eq(staffId), eq(NotificationType.QUOTATION_APPROVAL_REVIEWED), any(), any(), eq("REPAIR_QUOTATION"), any(), eq(true));

        // 3. Staff resubmits draft -> goes back to PENDING_APPROVAL (not SENT)
        QuotationResponse resubmitted = service.sendQuotation(quotationId, staffUser);
        assertEquals(QuotationStatus.PENDING_APPROVAL, resubmitted.status());
        assertNull(resubmitted.adminRejectionReason());

        // 4. Manager approves -> transitions to SENT and notifies customer
        QuotationResponse approved = service.reviewQuotationApproval(
                quotationId, new ReviewQuotationApprovalRequest(true, null), adminUser);
        assertEquals(QuotationStatus.SENT, approved.status());
        assertEquals(managerId, approved.approvedBy());
        assertNotNull(approved.approvedAt());
        assertNotNull(approved.sentAt());
        verify(notificationService, times(1)).sendToUser(
                eq(customerUserId), eq(NotificationType.QUOTATION_SENT), any(), any(), eq("REPAIR_QUOTATION"), any(), eq(true));
    }

    @Test
    void createQuotation_singlePaidWarrantyOption_includesWarrantyFeeInEstimatedTotal() {
        UUID orderId = UUID.randomUUID();
        RepairOrder order = RepairOrder.builder()
                .orderCode("RO-20261224-009")
                .deviceName("Growatt MIN 5000TL-X")
                .serialNumber("SN-GRW-5K")
                .customerId(customerId)
                .customerName("Anh Quang Solar")
                .status(RepairStatus.CHECKED)
                .receivedBy(staffId)
                .receivedAt(Instant.now())
                .build();
        order.setId(orderId);

        when(repairOrderRepository.findByIdAndIsDeletedFalse(orderId)).thenReturn(Optional.of(order));
        when(quotationItemRepository.findOrderIdsWithActiveQuotations(any(), any())).thenReturn(List.of());
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(quotationRepository.existsByQuoteCode(any())).thenReturn(false);
        when(quotationRepository.save(any())).thenAnswer(inv -> {
            RepairQuotation q = inv.getArgument(0);
            if (q.getId() == null) q.setId(UUID.randomUUID());
            q.getItems().forEach(i -> {
                if (i.getId() == null) i.setId(UUID.randomUUID());
            });
            return q;
        });

        CreateQuotationRequest request = new CreateQuotationRequest(
                customerId,
                "Báo giá kèm bảo hành 1 năm",
                null,
                null,
                false,
                List.of(
                        new CreateQuotationItemRequest(
                                orderId,
                                List.of(new DiagnosedErrorDto("Chập IGBT", "HIGH")),
                                List.of(new QuotationLineItemRequest("Thay IGBT", 1, new BigDecimal("2950000"))),
                                List.of(new WarrantyOptionDto(
                                        "EXTENDED_12M",
                                        "Bảo hành 1 năm",
                                        "Bảo vệ toàn diện linh kiện",
                                        12,
                                        new BigDecimal("500000")
                                ))
                        )
                )
        );

        QuotationResponse response = service.createQuotation(request, staffId);

        assertEquals(1, response.items().size());
        assertEquals(1, response.items().get(0).warrantyOptions().size());
        assertEquals("EXTENDED_12M", response.items().get(0).selectedWarrantyCode());
        assertEquals(0, new BigDecimal("2950000").compareTo(response.items().get(0).baseCost()));
        assertEquals(0, new BigDecimal("500000").compareTo(response.items().get(0).warrantyFee()));
        assertEquals(0, new BigDecimal("3450000").compareTo(response.items().get(0).finalAmount()));
        assertEquals(0, new BigDecimal("3450000").compareTo(response.totalEstimatedAmount()));
    }
}
