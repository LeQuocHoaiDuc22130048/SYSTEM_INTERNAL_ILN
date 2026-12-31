package com.suachuabientan.system_internal.modules.quotation.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.RepairOrderConfirmation;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.customer.repository.RepairOrderConfirmationRepository;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.quotation.dto.*;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairPaymentProof;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotation;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationItem;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationLineItem;
import com.suachuabientan.system_internal.modules.quotation.enums.PaymentProofStatus;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationItemDecision;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationStatus;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairPaymentProofRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairQuotationItemRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairQuotationRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerUpdate;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline;
import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairCustomerUpdateRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import com.suachuabientan.system_internal.modules.repair.service.RepairWorkflowService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class RepairQuotationService {

    private static final DateTimeFormatter DATE_FORMAT = DateTimeFormatter.ofPattern("yyyyMMdd");
    private static final List<RepairStatus> QUOTABLE_ORDER_STATUSES = List.of(
            RepairStatus.PENDING,
            RepairStatus.WAITING_FOR_CHECK,
            RepairStatus.CHECKING,
            RepairStatus.CHECKED
    );
    private static final List<QuotationStatus> ACTIVE_QUOTATION_STATUSES = List.of(
            QuotationStatus.DRAFT,
            QuotationStatus.PENDING_APPROVAL,
            QuotationStatus.SENT
    );
    private static final List<QuotationStatus> CUSTOMER_HIDDEN_QUOTATION_STATUSES = List.of(
            QuotationStatus.DRAFT,
            QuotationStatus.PENDING_APPROVAL
    );
    private static final List<UserRole> QUOTATION_APPROVER_ROLES = List.of(
            UserRole.SUPER_ADMIN,
            UserRole.ADMIN,
            UserRole.MANAGER
    );

    private final RepairQuotationRepository quotationRepository;
    private final RepairQuotationItemRepository quotationItemRepository;
    private final RepairPaymentProofRepository paymentProofRepository;
    private final RepairOrderRepository repairOrderRepository;
    private final RepairTimelineRepository repairTimelineRepository;
    private final CustomerRepository customerRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final PortalSupportConfigService portalSupportConfigService;
    private final NotificationService notificationService;
    private final RepairMediaStorageService repairMediaStorageService;
    private final ObjectMapper objectMapper;

    private RepairOrderConfirmationRepository confirmationRepository;
    private com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setMediaLifecycleService(
            com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }
    private RepairPricingCatalogService pricingCatalogService;
    private RepairCustomerUpdateRepository repairCustomerUpdateRepository;
    private RepairWorkflowService repairWorkflowService;
    private RepairDeviceRepository repairDeviceRepository;
    private UserRepository userRepository;
    private org.springframework.transaction.support.TransactionTemplate transactionTemplate;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setTransactionTemplate(org.springframework.transaction.support.TransactionTemplate transactionTemplate) {
        this.transactionTemplate = transactionTemplate;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setConfirmationRepository(RepairOrderConfirmationRepository confirmationRepository) {
        this.confirmationRepository = confirmationRepository;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setPricingCatalogService(RepairPricingCatalogService pricingCatalogService) {
        this.pricingCatalogService = pricingCatalogService;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setRepairCustomerUpdateRepository(RepairCustomerUpdateRepository repairCustomerUpdateRepository) {
        this.repairCustomerUpdateRepository = repairCustomerUpdateRepository;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setRepairWorkflowService(RepairWorkflowService repairWorkflowService) {
        this.repairWorkflowService = repairWorkflowService;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setRepairDeviceRepository(RepairDeviceRepository repairDeviceRepository) {
        this.repairDeviceRepository = repairDeviceRepository;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setUserRepository(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    // ── Staff APIs ────────────────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<PendingQuotationOrderResponse> getPendingOrdersForCustomer(UUID customerId) {
        List<RepairOrder> candidateOrders = customerId != null
                ? repairOrderRepository.findByCustomerIdAndStatusInAndIsDeletedFalseOrderByReceivedAtDesc(customerId, QUOTABLE_ORDER_STATUSES)
                : repairOrderRepository.findByStatusInAndIsDeletedFalseOrderByReceivedAtDesc(QUOTABLE_ORDER_STATUSES);
        if (candidateOrders.isEmpty()) {
            return List.of();
        }
        List<UUID> candidateIds = candidateOrders.stream().map(RepairOrder::getId).toList();
        Set<UUID> busyOrderIds = new HashSet<>(quotationItemRepository
                .findOrderIdsWithActiveQuotations(candidateIds, ACTIVE_QUOTATION_STATUSES));

        Map<UUID, RepairCustomerUpdate> latestUpdateByOrder = loadLatestUpdatesMap(candidateIds);

        return candidateOrders.stream()
                .filter(order -> !busyOrderIds.contains(order.getId()))
                .sorted(Comparator
                        .comparing((RepairOrder o) -> o.getStatus() == RepairStatus.CHECKED ? 0 : 1)
                        .thenComparing(o -> latestUpdateByOrder.containsKey(o.getId()) ? 0 : 1)
                        .thenComparing(RepairOrder::getReceivedAt, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(order -> {
                    RepairCustomerUpdate latest = latestUpdateByOrder.get(order.getId());
                    boolean hasReport = (order.getDescription() != null && !order.getDescription().isBlank()) || latest != null;
                    return new PendingQuotationOrderResponse(
                            order.getId(),
                            order.getOrderCode(),
                            order.getCustomerId(),
                            order.getCustomerName(),
                            order.getCustomerPhone(),
                            order.getDeviceName(),
                            order.getDeviceType(),
                            order.getSerialNumber(),
                            order.getStatus(),
                            order.getStatus() != null ? order.getStatus().getLabel() : "",
                            order.getReceivedAt(),
                            order.getDescription(),
                            latest != null ? latest.getTitle() : null,
                            latest != null ? latest.getMessage() : null,
                            latest != null ? latest.getPublishedAt() : null,
                            hasReport
                    );
                })
                .toList();
    }

    @Transactional
    public QuotationResponse createQuotation(CreateQuotationRequest request, UUID staffUserId) {
        return createQuotation(request, staffUserId, true);
    }

    @Transactional
    public QuotationResponse createQuotation(CreateQuotationRequest request, CustomUserDetails userDetails) {
        return createQuotation(
                request,
                userDetails != null ? userDetails.getUserId() : null,
                canApproveQuotation(userDetails));
    }

    private QuotationResponse createQuotation(CreateQuotationRequest request, UUID staffUserId, boolean isManagerOrAbove) {
        if (request.items() == null || request.items().isEmpty()) {
            throw new BusinessException("Báo giá phải có ít nhất 1 thiết bị");
        }

        List<UUID> orderIds = request.items().stream()
                .map(CreateQuotationItemRequest::repairOrderId)
                .toList();
        if (new HashSet<>(orderIds).size() != orderIds.size()) {
            throw new BusinessException("Danh sách thiết bị trong báo giá bị trùng mã đơn");
        }

        List<RepairOrder> orders = new ArrayList<>();
        for (UUID orderId : orderIds) {
            RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(orderId)
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa: " + orderId));
            if (order.getStatus() == RepairStatus.DELIVERED
                    || order.getStatus() == RepairStatus.CANCELLED
                    || order.getStatus() == RepairStatus.RETURNED) {
                throw new BusinessException("Đơn " + order.getOrderCode() + " đã kết thúc, không thể tạo báo giá");
            }
            if (order.getCustomerId() == null) {
                throw new BusinessException("Đơn " + order.getOrderCode() + " chưa được gán hồ sơ khách hàng");
            }
            orders.add(order);
        }

        UUID resolvedCustomerId = request.customerId() != null ? request.customerId() : orders.get(0).getCustomerId();
        for (RepairOrder order : orders) {
            if (!resolvedCustomerId.equals(order.getCustomerId())) {
                throw new BusinessException("Tất cả đơn gộp trong cùng một báo giá phải thuộc cùng một khách hàng");
            }
        }

        List<UUID> busyOrderIds = quotationItemRepository.findOrderIdsWithActiveQuotations(orderIds, ACTIVE_QUOTATION_STATUSES);
        if (!busyOrderIds.isEmpty()) {
            throw new BusinessException("Một hoặc nhiều đơn đã nằm trong báo giá đang chờ duyệt");
        }

        Customer customer = customerRepository.findByIdAndIsDeletedFalse(resolvedCustomerId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng: " + resolvedCustomerId));

        Map<UUID, RepairOrder> orderMap = orders.stream()
                .collect(Collectors.toMap(RepairOrder::getId, Function.identity()));

        boolean sendNow = request.sendImmediately() == null || Boolean.TRUE.equals(request.sendImmediately());
        QuotationStatus initialStatus = !sendNow
                ? QuotationStatus.DRAFT
                : (isManagerOrAbove ? QuotationStatus.SENT : QuotationStatus.PENDING_APPROVAL);
        Instant now = Instant.now();

        RepairQuotation quotation = RepairQuotation.builder()
                .quoteCode(generateQuoteCode())
                .customerId(customer.getId())
                .customerName(customer.getCustomerName())
                .customerPhone(customer.getPhone())
                .title(request.title() != null && !request.title().isBlank()
                        ? request.title().trim()
                        : (orders.size() == 1
                        ? "Báo giá sửa chữa " + orders.get(0).getDeviceName()
                        : "Báo giá sửa chữa tổng hợp (" + orders.size() + " thiết bị)"))
                .note(request.note() != null ? request.note().trim() : null)
                .status(initialStatus)
                .sentAt(initialStatus == QuotationStatus.SENT ? now : null)
                .submittedBy(staffUserId)
                .submittedForApprovalAt(initialStatus == QuotationStatus.PENDING_APPROVAL ? now : null)
                .approvedBy(initialStatus == QuotationStatus.SENT && isManagerOrAbove ? staffUserId : null)
                .approvedAt(initialStatus == QuotationStatus.SENT && isManagerOrAbove ? now : null)
                .expiresAt(request.expiresAt())
                .build();

        BigDecimal totalEstimated = BigDecimal.ZERO;
        List<RepairQuotationItem> itemEntities = new ArrayList<>();

        for (int idx = 0; idx < request.items().size(); idx++) {
            CreateQuotationItemRequest itemReq = request.items().get(idx);
            RepairOrder order = orderMap.get(itemReq.repairOrderId());
            RepairQuotationItem item = buildItemFromRequest(quotation, order, itemReq, idx, null);
            BigDecimal itemEstimated = item.getBaseCost()
                    .add(item.getWarrantyFee() != null ? item.getWarrantyFee() : BigDecimal.ZERO);
            totalEstimated = totalEstimated.add(itemEstimated);
            itemEntities.add(item);
        }

        quotation.setItems(itemEntities);
        quotation.setTotalEstimatedAmount(totalEstimated);
        quotation.setTotalApprovedAmount(BigDecimal.ZERO);

        RepairQuotation saved = quotationRepository.save(quotation);

        if (initialStatus == QuotationStatus.SENT) {
            syncOrderConfirmationsFromQuotation(saved, null, null);
            recordOrderTimelineForQuotation(saved, "Gửi báo giá cho khách hàng",
                    "Đã gửi báo giá " + saved.getQuoteCode() + " tới khách hàng", staffUserId);
            notifyCustomerAccounts(saved,
                    NotificationType.QUOTATION_SENT,
                    "Bạn có báo giá mới cần xác nhận",
                    "Báo giá " + saved.getQuoteCode() + " (" + saved.getItems().size() + " thiết bị) đang chờ bạn duyệt.");
        } else if (initialStatus == QuotationStatus.PENDING_APPROVAL) {
            recordOrderTimelineForQuotation(saved, "Gửi báo giá chờ quản lý duyệt",
                    String.format("Nhân viên đã tạo báo giá %s (dự kiến %,.0f đ) và gửi quản lý phê duyệt",
                            saved.getQuoteCode(), saved.getTotalEstimatedAmount()),
                    staffUserId);
            notifyManagersForApproval(saved, staffUserId);
        }

        return toResponse(saved);
    }

    @Transactional
    public QuotationResponse updateQuotation(UUID quotationId, UpdateQuotationRequest request, UUID staffUserId) {
        return updateQuotation(quotationId, request, staffUserId, true);
    }

    @Transactional
    public QuotationResponse updateQuotation(UUID quotationId, UpdateQuotationRequest request, CustomUserDetails userDetails) {
        return updateQuotation(
                quotationId,
                request,
                userDetails != null ? userDetails.getUserId() : null,
                canApproveQuotation(userDetails));
    }

    private QuotationResponse updateQuotation(UUID quotationId, UpdateQuotationRequest request, UUID staffUserId, boolean isManagerOrAbove) {
        RepairQuotation quotation = findQuotationById(quotationId);
        if (quotation.getStatus() == QuotationStatus.CANCELLED) {
            throw new BusinessException("Báo giá đã hủy không thể chỉnh sửa");
        }
        if (request.items() == null || request.items().isEmpty()) {
            throw new BusinessException("Báo giá phải có ít nhất 1 thiết bị");
        }

        List<UUID> orderIds = request.items().stream()
                .map(CreateQuotationItemRequest::repairOrderId)
                .toList();
        if (new HashSet<>(orderIds).size() != orderIds.size()) {
            throw new BusinessException("Danh sách thiết bị trong báo giá bị trùng mã đơn");
        }

        List<RepairOrder> orders = new ArrayList<>();
        for (UUID orderId : orderIds) {
            RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(orderId)
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa: " + orderId));
            if (order.getCustomerId() == null || !quotation.getCustomerId().equals(order.getCustomerId())) {
                throw new BusinessException("Thiết bị " + order.getOrderCode() + " không thuộc cùng khách hàng của phiếu báo giá");
            }
            if (order.getStatus() == RepairStatus.DELIVERED
                    || order.getStatus() == RepairStatus.CANCELLED
                    || order.getStatus() == RepairStatus.RETURNED) {
                throw new BusinessException("Đơn " + order.getOrderCode() + " đã đóng, không thể chỉnh sửa báo giá");
            }
            orders.add(order);
        }

        Set<UUID> existingOrderIds = quotation.getItems() != null
                ? quotation.getItems().stream().map(RepairQuotationItem::getRepairOrderId).collect(Collectors.toSet())
                : Set.of();
        List<UUID> newlyAddedOrderIds = orderIds.stream()
                .filter(id -> !existingOrderIds.contains(id))
                .toList();
        if (!newlyAddedOrderIds.isEmpty()) {
            List<UUID> busyIds = quotationItemRepository.findOrderIdsWithActiveQuotations(newlyAddedOrderIds, ACTIVE_QUOTATION_STATUSES);
            if (!busyIds.isEmpty()) {
                throw new BusinessException("Một hoặc nhiều đơn thêm mới đã nằm trong báo giá khác đang chờ duyệt");
            }
        }

        Map<UUID, RepairOrder> orderMap = orders.stream()
                .collect(Collectors.toMap(RepairOrder::getId, Function.identity()));
        Map<UUID, RepairQuotationItem> previousByOrderId = quotation.getItems() != null
                ? quotation.getItems().stream().collect(Collectors.toMap(RepairQuotationItem::getRepairOrderId, Function.identity(), (a, b) -> a))
                : Map.of();

        QuotationStatus previousStatus = quotation.getStatus();
        boolean wasAlreadyDecided = previousStatus == QuotationStatus.APPROVED
                || previousStatus == QuotationStatus.PARTIAL_APPROVED
                || previousStatus == QuotationStatus.REJECTED
                || previousStatus == QuotationStatus.EXPIRED;
        boolean resendToCustomer = Boolean.TRUE.equals(request.resendToCustomer());
        boolean sendDraftNow = previousStatus == QuotationStatus.DRAFT && Boolean.TRUE.equals(request.sendImmediately());
        boolean wasPendingApproval = previousStatus == QuotationStatus.PENDING_APPROVAL;
        boolean wasSent = previousStatus == QuotationStatus.SENT;

        if (wasAlreadyDecided) {
            if (!isManagerOrAbove && !resendToCustomer) {
                throw new BusinessException("Chỉ Quản lý/Admin mới có quyền điều chỉnh báo giá đã được khách xác nhận", 403);
            }
            List<RepairPaymentProof> existingProofs = paymentProofRepository
                    .findByQuotationIdAndIsDeletedFalseOrderByCreatedAtDesc(quotationId);
            boolean hasVerifiedProof = existingProofs != null && existingProofs.stream()
                    .anyMatch(p -> p.getStatus() == PaymentProofStatus.VERIFIED);
            if (hasVerifiedProof) {
                throw new BusinessException("Báo giá đã được đối soát thanh toán thành công, không thể chỉnh sửa hoặc gửi lại", 400);
            }
        }

        if (request.title() != null) {
            quotation.setTitle(!request.title().isBlank()
                    ? request.title().trim()
                    : (orders.size() == 1
                    ? "Báo giá sửa chữa " + orders.get(0).getDeviceName()
                    : "Báo giá sửa chữa tổng hợp (" + orders.size() + " thiết bị)"));
        }
        quotation.setNote(request.note() != null && !request.note().isBlank() ? request.note().trim() : null);
        if (request.expiresAt() != null) {
            quotation.setExpiresAt(request.expiresAt());
        }

        BigDecimal totalEstimated = BigDecimal.ZERO;
        BigDecimal totalApproved = BigDecimal.ZERO;
        List<RepairQuotationItem> nextItems = new ArrayList<>();

        for (int idx = 0; idx < request.items().size(); idx++) {
            CreateQuotationItemRequest itemReq = request.items().get(idx);
            RepairOrder order = orderMap.get(itemReq.repairOrderId());
            RepairQuotationItem prevItem = (!wasAlreadyDecided || resendToCustomer)
                    ? null
                    : previousByOrderId.get(order.getId());

            RepairQuotationItem built = buildItemFromRequest(quotation, order, itemReq, idx, prevItem);
            BigDecimal itemEstimated = built.getBaseCost()
                    .add(built.getWarrantyFee() != null ? built.getWarrantyFee() : BigDecimal.ZERO);
            totalEstimated = totalEstimated.add(itemEstimated);
            if (built.getDecision() == QuotationItemDecision.APPROVED) {
                totalApproved = totalApproved.add(built.getFinalAmount());
            }
            nextItems.add(built);
        }

        if (quotation.getItems() == null) {
            quotation.setItems(new ArrayList<>());
        } else {
            quotation.getItems().clear();
        }
        quotation.getItems().addAll(nextItems);
        quotation.setTotalEstimatedAmount(totalEstimated);

        Instant now = Instant.now();
        String timelineAction = "Điều chỉnh nội dung / giá báo giá";
        boolean shouldNotifyManagers = false;

        if (!isManagerOrAbove && (sendDraftNow || resendToCustomer || wasSent || wasPendingApproval)) {
            quotation.setStatus(QuotationStatus.PENDING_APPROVAL);
            quotation.setSubmittedBy(staffUserId);
            quotation.setSubmittedForApprovalAt(now);
            quotation.setAdminRejectionReason(null);
            quotation.setSentAt(null);
            quotation.setRespondedAt(null);
            quotation.setTotalApprovedAmount(BigDecimal.ZERO);
            timelineAction = "Cập nhật và gửi báo giá chờ quản lý duyệt";
            shouldNotifyManagers = true;
        } else if (isManagerOrAbove && (sendDraftNow || resendToCustomer)) {
            quotation.setStatus(QuotationStatus.SENT);
            quotation.setApprovedBy(staffUserId);
            quotation.setApprovedAt(now);
            quotation.setAdminRejectionReason(null);
            quotation.setSentAt(now);
            quotation.setRespondedAt(null);
            quotation.setTotalApprovedAmount(BigDecimal.ZERO);
            timelineAction = resendToCustomer ? "Gửi lại báo giá điều chỉnh" : "Gửi báo giá cho khách hàng";
        } else if (wasAlreadyDecided) {
            quotation.setTotalApprovedAmount(totalApproved);
            timelineAction = "Điều chỉnh giá chốt nội bộ báo giá";
        } else if (wasSent && isManagerOrAbove) {
            quotation.setSentAt(now);
        }

        RepairQuotation saved = quotationRepository.save(quotation);

        if (saved.getStatus() != QuotationStatus.DRAFT && saved.getStatus() != QuotationStatus.PENDING_APPROVAL) {
            syncOrderConfirmationsFromQuotation(saved, null, null);
        }
        recordOrderTimelineForQuotation(saved, timelineAction,
                String.format("Cập nhật báo giá %s (Tổng dự kiến: %,.0f đ)", saved.getQuoteCode(), saved.getTotalEstimatedAmount()),
                staffUserId);

        if (shouldNotifyManagers) {
            notifyManagersForApproval(saved, staffUserId);
        } else if (saved.getStatus() == QuotationStatus.SENT && (sendDraftNow || resendToCustomer || wasSent)) {
            notifyCustomerAccounts(saved,
                    NotificationType.QUOTATION_SENT,
                    "Báo giá " + saved.getQuoteCode() + " vừa được cập nhật",
                    String.format("Báo giá sửa chữa (%d thiết bị, dự kiến %,.0f đ) đã được cập nhật chi tiết giá.",
                            saved.getItems().size(), saved.getTotalEstimatedAmount()));
        }

        return toResponse(saved);
    }

    private RepairQuotationItem buildItemFromRequest(
            RepairQuotation quotation,
            RepairOrder order,
            CreateQuotationItemRequest itemReq,
            int sortOrder,
            RepairQuotationItem previousDecidedItem) {
        List<WarrantyOptionDto> warrantyOptions = (itemReq.warrantyOptions() != null && !itemReq.warrantyOptions().isEmpty())
                ? itemReq.warrantyOptions()
                : defaultWarrantyOptions();
        WarrantyOptionDto defaultWarranty = warrantyOptions.get(0);

        List<DiagnosedErrorDto> normalizedErrors = new ArrayList<>();
        if (itemReq.diagnosedErrors() != null) {
            for (DiagnosedErrorDto err : itemReq.diagnosedErrors()) {
                if (err == null || err.label() == null || err.label().isBlank()) continue;
                int qty = err.quantity() != null && err.quantity() > 0 ? err.quantity() : 1;
                BigDecimal uPrice = err.unitPrice() != null && err.unitPrice().compareTo(BigDecimal.ZERO) >= 0
                        ? err.unitPrice()
                        : null;
                BigDecimal errAmt = uPrice != null ? uPrice.multiply(BigDecimal.valueOf(qty)) : null;
                normalizedErrors.add(new DiagnosedErrorDto(
                        err.catalogId(),
                        err.label().trim(),
                        err.severity() != null && !err.severity().isBlank() ? err.severity().trim() : "MEDIUM",
                        qty,
                        uPrice,
                        errAmt,
                        err.adjustmentNote() != null && !err.adjustmentNote().isBlank() ? err.adjustmentNote().trim() : null
                ));
            }
        }

        List<QuotationLineItemRequest> sourceLines = new ArrayList<>();
        if (itemReq.lineItems() != null && !itemReq.lineItems().isEmpty()) {
            sourceLines.addAll(itemReq.lineItems());
        } else {
            for (DiagnosedErrorDto err : normalizedErrors) {
                if (err.unitPrice() != null && err.unitPrice().compareTo(BigDecimal.ZERO) >= 0) {
                    String desc = err.adjustmentNote() != null
                            ? "Xử lý lỗi: " + err.label() + " (" + err.adjustmentNote() + ")"
                            : "Xử lý lỗi: " + err.label();
                    sourceLines.add(new QuotationLineItemRequest(desc, err.quantity() != null ? err.quantity() : 1, err.unitPrice()));
                }
            }
        }

        if (sourceLines.isEmpty()) {
            throw new BusinessException("Thiết bị " + order.getDeviceName() + " (" + order.getOrderCode() + ") phải có ít nhất 1 lỗi có giá hoặc 1 hạng mục chi phí");
        }

        WarrantyOptionDto chosenWarranty = defaultWarranty;
        QuotationItemDecision decision = QuotationItemDecision.PENDING;
        String rejectReason = null;
        Instant decidedAt = null;

        if (previousDecidedItem != null && previousDecidedItem.getDecision() != null
                && previousDecidedItem.getDecision() != QuotationItemDecision.PENDING) {
            decision = previousDecidedItem.getDecision();
            rejectReason = previousDecidedItem.getRejectReason();
            decidedAt = previousDecidedItem.getDecidedAt();
            if (decision == QuotationItemDecision.APPROVED && previousDecidedItem.getSelectedWarrantyCode() != null) {
                chosenWarranty = warrantyOptions.stream()
                        .filter(w -> w.code().equalsIgnoreCase(previousDecidedItem.getSelectedWarrantyCode()))
                        .findFirst()
                        .orElse(defaultWarranty);
            }
        }

        RepairQuotationItem item = RepairQuotationItem.builder()
                .quotation(quotation)
                .repairOrderId(order.getId())
                .orderCode(order.getOrderCode())
                .deviceName(order.getDeviceName())
                .deviceType(order.getDeviceType())
                .serialNumber(order.getSerialNumber())
                .diagnosedErrorsJson(writeJson(normalizedErrors))
                .warrantyOptionsJson(writeJson(warrantyOptions))
                .selectedWarrantyCode(chosenWarranty.code())
                .selectedWarrantyLabel(chosenWarranty.label())
                .warrantyFee(decision == QuotationItemDecision.REJECTED ? BigDecimal.ZERO : chosenWarranty.fee())
                .decision(decision)
                .rejectReason(rejectReason)
                .decidedAt(decidedAt)
                .sortOrder(sortOrder)
                .build();

        BigDecimal grossCost = BigDecimal.ZERO;
        List<RepairQuotationLineItem> lineItems = new ArrayList<>();
        for (int lIdx = 0; lIdx < sourceLines.size(); lIdx++) {
            QuotationLineItemRequest lineReq = sourceLines.get(lIdx);
            int qty = lineReq.quantity() != null && lineReq.quantity() > 0 ? lineReq.quantity() : 1;
            BigDecimal unitPrice = lineReq.unitPrice() != null && lineReq.unitPrice().compareTo(BigDecimal.ZERO) >= 0
                    ? lineReq.unitPrice()
                    : BigDecimal.ZERO;
            BigDecimal lineAmount = unitPrice.multiply(BigDecimal.valueOf(qty));
            grossCost = grossCost.add(lineAmount);
            lineItems.add(RepairQuotationLineItem.builder()
                    .quotationItem(item)
                    .description(lineReq.description().trim())
                    .quantity(qty)
                    .unitPrice(unitPrice)
                    .amount(lineAmount)
                    .sortOrder(lIdx)
                    .build());
        }

        BigDecimal rawDiscount = itemReq.discountAmount() != null && itemReq.discountAmount().compareTo(BigDecimal.ZERO) > 0
                ? itemReq.discountAmount()
                : BigDecimal.ZERO;
        BigDecimal appliedDiscount = rawDiscount.min(grossCost);
        BigDecimal netBaseCost = grossCost.subtract(appliedDiscount);

        item.setLineItems(lineItems);
        item.setDiscountAmount(appliedDiscount);
        item.setBaseCost(netBaseCost);
        item.setFinalAmount(decision == QuotationItemDecision.REJECTED
                ? BigDecimal.ZERO
                : netBaseCost.add(item.getWarrantyFee()));
        return item;
    }

    @Transactional
    public QuotationResponse sendQuotation(UUID quotationId, UUID staffUserId) {
        return sendQuotation(quotationId, staffUserId, true);
    }

    @Transactional
    public QuotationResponse sendQuotation(UUID quotationId, CustomUserDetails userDetails) {
        return sendQuotation(
                quotationId,
                userDetails != null ? userDetails.getUserId() : null,
                canApproveQuotation(userDetails));
    }

    private QuotationResponse sendQuotation(UUID quotationId, UUID staffUserId, boolean isManagerOrAbove) {
        RepairQuotation quotation = findQuotationById(quotationId);
        if (quotation.getStatus() != QuotationStatus.DRAFT) {
            throw new BusinessException("Chỉ báo giá ở trạng thái Nháp mới có thể gửi");
        }
        Instant now = Instant.now();
        if (!isManagerOrAbove) {
            quotation.setStatus(QuotationStatus.PENDING_APPROVAL);
            quotation.setSubmittedBy(staffUserId);
            quotation.setSubmittedForApprovalAt(now);
            quotation.setAdminRejectionReason(null);
            RepairQuotation saved = quotationRepository.save(quotation);

            recordOrderTimelineForQuotation(saved, "Gửi báo giá chờ quản lý duyệt",
                    String.format("Nhân viên đã gửi báo giá %s (dự kiến %,.0f đ) tới quản lý phê duyệt",
                            saved.getQuoteCode(), saved.getTotalEstimatedAmount()),
                    staffUserId);
            notifyManagersForApproval(saved, staffUserId);
            return toResponse(saved);
        }

        quotation.setStatus(QuotationStatus.SENT);
        quotation.setSentAt(now);
        quotation.setApprovedBy(staffUserId);
        quotation.setApprovedAt(now);
        quotation.setAdminRejectionReason(null);
        RepairQuotation saved = quotationRepository.save(quotation);

        syncOrderConfirmationsFromQuotation(saved, null, null);
        recordOrderTimelineForQuotation(saved, "Gửi báo giá cho khách hàng",
                "Đã gửi báo giá " + saved.getQuoteCode() + " tới khách hàng", staffUserId);
        notifyCustomerAccounts(saved,
                NotificationType.QUOTATION_SENT,
                "Bạn có báo giá mới cần xác nhận",
                "Báo giá " + saved.getQuoteCode() + " (" + saved.getItems().size() + " thiết bị) đang chờ bạn duyệt.");

        return toResponse(saved);
    }

    private boolean canApproveQuotation(CustomUserDetails userDetails) {
        if (userDetails == null) {
            return false;
        }
        if (userDetails.hasPermission("REPAIR_QUOTATION_APPROVE")) {
            return true;
        }
        return userDetails.getPermissions().isEmpty() && userDetails.isManagerOrAbove();
    }

    @Transactional
    public QuotationResponse reviewQuotationApproval(
            UUID quotationId,
            ReviewQuotationApprovalRequest request,
            CustomUserDetails managerDetails) {
        if (!canApproveQuotation(managerDetails)) {
            throw new BusinessException("Bạn không có quyền duyệt báo giá gửi khách hàng", 403);
        }
        RepairQuotation quotation = findQuotationById(quotationId);
        if (quotation.getStatus() != QuotationStatus.PENDING_APPROVAL) {
            throw new BusinessException("Chỉ báo giá ở trạng thái Chờ quản lý duyệt mới có thể phê duyệt");
        }

        Instant now = Instant.now();
        UUID managerId = managerDetails.getUserId();

        if (Boolean.TRUE.equals(request.approved())) {
            quotation.setStatus(QuotationStatus.SENT);
            quotation.setApprovedBy(managerId);
            quotation.setApprovedAt(now);
            quotation.setSentAt(now);
            quotation.setAdminRejectionReason(null);
            RepairQuotation saved = quotationRepository.save(quotation);

            syncOrderConfirmationsFromQuotation(saved, null, null);
            recordOrderTimelineForQuotation(saved, "Quản lý duyệt và gửi báo giá",
                    "Quản lý đã duyệt báo giá " + saved.getQuoteCode() + " và gửi tới khách hàng",
                    managerId);
            notifyCustomerAccounts(saved,
                    NotificationType.QUOTATION_SENT,
                    "Bạn có báo giá mới cần xác nhận",
                    "Báo giá " + saved.getQuoteCode() + " (" + saved.getItems().size() + " thiết bị) đang chờ bạn duyệt.");
            notifyQuotationSubmitter(saved, managerId, true, null);
            return toResponse(saved);
        }

        if (request.rejectionReason() == null || request.rejectionReason().isBlank()) {
            throw new BusinessException("Vui lòng nhập lý do từ chối duyệt báo giá");
        }
        String reason = request.rejectionReason().trim();
        quotation.setStatus(QuotationStatus.DRAFT);
        quotation.setApprovedBy(managerId);
        quotation.setApprovedAt(now);
        quotation.setAdminRejectionReason(reason);
        RepairQuotation saved = quotationRepository.save(quotation);

        recordOrderTimelineForQuotation(saved, "Quản lý yêu cầu chỉnh sửa báo giá",
                "Quản lý không duyệt báo giá " + saved.getQuoteCode() + " — Lý do: " + reason,
                managerId);
        notifyQuotationSubmitter(saved, managerId, false, reason);
        return toResponse(saved);
    }

    @Transactional
    public QuotationResponse cancelQuotation(UUID quotationId, UUID staffUserId) {
        RepairQuotation quotation = findQuotationById(quotationId);
        if (quotation.getStatus() != QuotationStatus.DRAFT
                && quotation.getStatus() != QuotationStatus.PENDING_APPROVAL
                && quotation.getStatus() != QuotationStatus.SENT) {
            throw new BusinessException("Chỉ có thể hủy báo giá ở trạng thái Nháp, Chờ quản lý duyệt hoặc Chờ khách duyệt");
        }
        quotation.setStatus(QuotationStatus.CANCELLED);
        RepairQuotation saved = quotationRepository.save(quotation);

        if (confirmationRepository != null && saved.getItems() != null) {
            for (RepairQuotationItem item : saved.getItems()) {
                confirmationRepository.findByOrderIdAndIsDeletedFalse(item.getRepairOrderId())
                        .ifPresent(conf -> {
                            conf.setConfirmationStatus("CANCELLED");
                            confirmationRepository.save(conf);
                        });
            }
        }

        recordOrderTimelineForQuotation(saved, "Hủy báo giá",
                "Nhân viên đã hủy báo giá " + saved.getQuoteCode(), staffUserId);
        return toResponse(saved);
    }

    @Transactional(readOnly = true)
    public Page<QuotationResponse> searchQuotations(UUID customerId, QuotationStatus status, UUID repairOrderId, Pageable pageable) {
        return quotationRepository.searchQuotations(customerId, status, repairOrderId, pageable)
                .map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public QuotationResponse getQuotationById(UUID quotationId) {
        return toResponse(findQuotationById(quotationId));
    }

    @Transactional(readOnly = true)
    public List<QuotationResponse> getQuotationsByOrderId(UUID repairOrderId) {
        List<RepairQuotationItem> items = quotationItemRepository.findByRepairOrderIdWithQuotation(repairOrderId);
        return items.stream()
                .map(RepairQuotationItem::getQuotation)
                .distinct()
                .map(this::toResponse)
                .toList();
    }

    @Transactional
    public PaymentProofResponse verifyPaymentProof(UUID proofId, UUID staffUserId, VerifyPaymentProofRequest request) {
        RepairPaymentProof proof = paymentProofRepository.findByIdAndIsDeletedFalse(proofId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy chứng từ thanh toán: " + proofId));
        if (proof.getStatus() != PaymentProofStatus.PENDING_VERIFY) {
            throw new BusinessException("Chứng từ này đã được đối soát trước đó");
        }
        RepairQuotation quotation = findQuotationById(proof.getQuotationId());

        if (request.approved()) {
            proof.setStatus(PaymentProofStatus.VERIFIED);
            proof.setRejectionReason(null);
        } else {
            if (request.rejectionReason() == null || request.rejectionReason().isBlank()) {
                throw new BusinessException("Vui lòng nhập lý do từ chối chứng từ");
            }
            proof.setStatus(PaymentProofStatus.REJECTED);
            proof.setRejectionReason(request.rejectionReason().trim());
        }
        proof.setVerifiedBy(staffUserId);
        proof.setVerifiedAt(Instant.now());
        RepairPaymentProof saved = paymentProofRepository.save(proof);

        if (!request.approved() && confirmationRepository != null && quotation.getItems() != null) {
            List<RepairPaymentProof> allProofs = paymentProofRepository
                    .findByQuotationIdAndIsDeletedFalseOrderByCreatedAtDesc(quotation.getId());
            boolean hasOtherActiveProof = allProofs != null && allProofs.stream()
                    .anyMatch(p -> !p.getId().equals(saved.getId())
                            && (p.getStatus() == PaymentProofStatus.PENDING_VERIFY || p.getStatus() == PaymentProofStatus.VERIFIED));
            if (!hasOtherActiveProof) {
                for (RepairQuotationItem item : quotation.getItems()) {
                    if (item.getDecision() == QuotationItemDecision.APPROVED) {
                        confirmationRepository.findByOrderIdAndIsDeletedFalse(item.getRepairOrderId())
                                .ifPresent(conf -> {
                                    conf.setConfirmationStatus("APPROVED");
                                    conf.setRejectionReason(saved.getRejectionReason());
                                    confirmationRepository.save(conf);
                                });
                    }
                }
            }
        }

        notifyCustomerAccounts(quotation,
                NotificationType.PAYMENT_PROOF_VERIFIED,
                request.approved() ? "Đã xác nhận thanh toán" : "Chứng từ thanh toán cần kiểm tra lại",
                request.approved()
                        ? "Xưởng đã xác nhận thanh toán cho báo giá " + quotation.getQuoteCode() + "."
                        : "Chứng từ báo giá " + quotation.getQuoteCode() + " bị từ chối: " + saved.getRejectionReason());

        return toPaymentProofResponse(saved);
    }

    // ── Customer Portal APIs ──────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public Page<QuotationResponse> getMyQuotations(UUID customerUserId, QuotationStatus status, Pageable pageable) {
        CustomerAccount account = requireCustomerAccount(customerUserId);
        if (status != null && CUSTOMER_HIDDEN_QUOTATION_STATUSES.contains(status)) {
            return Page.empty(pageable);
        }
        Page<RepairQuotation> page = status != null
                ? quotationRepository.findByCustomerIdAndStatusAndIsDeletedFalseOrderByCreatedAtDesc(
                account.getCustomerId(), status, pageable)
                : quotationRepository.findByCustomerIdAndIsDeletedFalseAndStatusNotInOrderByCreatedAtDesc(
                account.getCustomerId(), CUSTOMER_HIDDEN_QUOTATION_STATUSES, pageable);
        return page.map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public QuotationResponse getMyQuotationDetail(UUID customerUserId, UUID quotationId) {
        CustomerAccount account = requireCustomerAccount(customerUserId);
        RepairQuotation quotation = quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy báo giá: " + quotationId));
        if (CUSTOMER_HIDDEN_QUOTATION_STATUSES.contains(quotation.getStatus())) {
            throw new ResourceNotFoundException("Báo giá chưa được gửi");
        }
        return toResponse(quotation);
    }

    @Transactional
    public QuotationResponse respondToQuotation(UUID quotationId, UUID customerUserId, RespondQuotationRequest request) {
        CustomerAccount account = requireCustomerAccount(customerUserId);
        RepairQuotation quotation = quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy báo giá: " + quotationId));

        if (quotation.getStatus() != QuotationStatus.SENT) {
            throw new BusinessException("Báo giá này đã được xác nhận trước đó hoặc không còn ở trạng thái chờ duyệt");
        }
        if (quotation.getExpiresAt() != null && Instant.now().isAfter(quotation.getExpiresAt())) {
            quotation.setStatus(QuotationStatus.EXPIRED);
            quotationRepository.save(quotation);
            throw new BusinessException("Báo giá này đã hết hiệu lực, vui lòng liên hệ kỹ thuật viên để cấp lại");
        }

        Map<UUID, QuotationItemDecisionRequest> decisionMap = request.items().stream()
                .collect(Collectors.toMap(
                        QuotationItemDecisionRequest::quotationItemId,
                        Function.identity(),
                        (a, b) -> b
                ));

        Instant now = Instant.now();
        int approvedCount = 0;
        int rejectedCount = 0;
        BigDecimal totalApprovedAmount = BigDecimal.ZERO;

        for (RepairQuotationItem item : quotation.getItems()) {
            QuotationItemDecisionRequest decisionReq = decisionMap.get(item.getId());
            if (decisionReq == null || decisionReq.decision() == null || decisionReq.decision() == QuotationItemDecision.PENDING) {
                throw new BusinessException("Vui lòng chọn Đồng ý hoặc Từ chối cho thiết bị " + item.getDeviceName() + " (" + item.getOrderCode() + ")");
            }

            item.setDecision(decisionReq.decision());
            item.setDecidedAt(now);

            RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(item.getRepairOrderId())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa: " + item.getRepairOrderId()));

            if (decisionReq.decision() == QuotationItemDecision.APPROVED) {
                approvedCount++;
                List<WarrantyOptionDto> options = readWarrantyOptions(item.getWarrantyOptionsJson());
                WarrantyOptionDto selectedOption = resolveWarrantyOption(options, decisionReq.selectedWarrantyCode());

                item.setSelectedWarrantyCode(selectedOption.code());
                item.setSelectedWarrantyLabel(selectedOption.label());
                item.setWarrantyFee(selectedOption.fee());
                item.setFinalAmount(item.getBaseCost().add(selectedOption.fee()));
                item.setRejectReason(null);

                totalApprovedAmount = totalApprovedAmount.add(item.getFinalAmount());

                if (order.getStatus() != RepairStatus.COMPLETED
                        && order.getStatus() != RepairStatus.DELIVERED
                        && order.getStatus() != RepairStatus.RETURNED) {
                    RepairWorkflowStep step = repairWorkflowService != null
                            ? repairWorkflowService.resolveStep(null, RepairStatus.IN_PROGRESS)
                            : null;
                    order.setStatus(RepairStatus.IN_PROGRESS);
                    if (step != null) {
                        order.setWorkflowStepId(step.getId());
                    }
                    if (order.getStartedAt() == null) {
                        order.setStartedAt(now);
                    }
                    if (selectedOption.months() > 0) {
                        order.setUnderWarranty(true);
                    }
                    repairOrderRepository.save(order);
                    syncDevicesStatus(order.getId(), RepairStatus.IN_PROGRESS);
                    addTimeline(order.getId(),
                            step != null ? step.getName() : "Khách hàng duyệt báo giá",
                            String.format("Khách duyệt sửa theo báo giá %s (%s). Tổng: %,.0f đ",
                                    quotation.getQuoteCode(), selectedOption.label(), item.getFinalAmount()),
                            customerUserId,
                            step,
                            RepairStatus.IN_PROGRESS);
                } else {
                    addTimeline(order.getId(),
                            "Khách hàng duyệt báo giá",
                            String.format("Khách duyệt sửa theo báo giá %s (%s). Tổng: %,.0f đ",
                                    quotation.getQuoteCode(), selectedOption.label(), item.getFinalAmount()),
                            customerUserId);
                }
            } else {
                rejectedCount++;
                item.setWarrantyFee(BigDecimal.ZERO);
                item.setFinalAmount(BigDecimal.ZERO);
                item.setRejectReason(decisionReq.rejectReason() != null && !decisionReq.rejectReason().isBlank()
                        ? decisionReq.rejectReason().trim() : null);

                String reasonSuffix = item.getRejectReason() != null ? " — Lý do: " + item.getRejectReason() : "";
                if (order.getStatus() != RepairStatus.COMPLETED
                        && order.getStatus() != RepairStatus.DELIVERED
                        && order.getStatus() != RepairStatus.RETURNED) {
                    RepairWorkflowStep cancelStep = repairWorkflowService != null
                            ? repairWorkflowService.resolveStep(null, RepairStatus.CANCELLED)
                            : null;
                    order.setStatus(RepairStatus.CANCELLED);
                    if (cancelStep != null) {
                        order.setWorkflowStepId(cancelStep.getId());
                    }
                    repairOrderRepository.save(order);
                    syncDevicesStatus(order.getId(), RepairStatus.CANCELLED);
                    addTimeline(order.getId(),
                            cancelStep != null ? cancelStep.getName() : "Khách hàng từ chối báo giá",
                            "Khách từ chối sửa theo báo giá " + quotation.getQuoteCode() + reasonSuffix,
                            customerUserId,
                            cancelStep,
                            RepairStatus.CANCELLED);
                } else {
                    addTimeline(order.getId(),
                            "Khách hàng từ chối báo giá",
                            "Khách từ chối sửa theo báo giá " + quotation.getQuoteCode() + reasonSuffix,
                            customerUserId);
                }
            }
        }

        quotation.setTotalApprovedAmount(totalApprovedAmount);
        quotation.setRespondedAt(now);
        if (approvedCount == quotation.getItems().size()) {
            quotation.setStatus(QuotationStatus.APPROVED);
        } else if (rejectedCount == quotation.getItems().size()) {
            quotation.setStatus(QuotationStatus.REJECTED);
        } else {
            quotation.setStatus(QuotationStatus.PARTIAL_APPROVED);
        }

        RepairQuotation saved = quotationRepository.save(quotation);
        syncOrderConfirmationsFromQuotation(saved, customerUserId, null);

        notifyStaffForQuotationEvent(saved,
                NotificationType.QUOTATION_RESPONDED,
                "Khách hàng đã phản hồi báo giá " + saved.getQuoteCode(),
                String.format("%s: %d/%d thiết bị đồng ý sửa (Tổng: %,.0f đ).",
                        saved.getCustomerName(), approvedCount, saved.getItems().size(), totalApprovedAmount));

        return toResponse(saved);
    }

    /**
     * Uploads payment proof file to MinIO OUTSIDE the database transaction to avoid
     * holding HikariCP connections open during network I/O.
     */
    public PaymentProofResponse submitPaymentProof(
            UUID quotationId,
            UUID customerUserId,
            MultipartFile file,
            BigDecimal amount,
            String note) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Vui lòng chọn ảnh hoặc file PDF chứng từ thanh toán");
        }

        // Validate ownership and quotation state before streaming to MinIO
        executeInTx(() -> {
            CustomerAccount account = requireCustomerAccount(customerUserId);
            RepairQuotation quotation = quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, account.getCustomerId())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy báo giá: " + quotationId));
            if (quotation.getStatus() != QuotationStatus.APPROVED && quotation.getStatus() != QuotationStatus.PARTIAL_APPROVED) {
                throw new BusinessException("Chỉ có thể tải chứng từ thanh toán sau khi đã duyệt ít nhất 1 thiết bị trong báo giá");
            }
            return null;
        });

        String originalName = file.getOriginalFilename() != null ? file.getOriginalFilename().toLowerCase(Locale.ROOT) : "";
        RepairMediaType mediaType = originalName.endsWith(".pdf") ? RepairMediaType.DOCUMENT : RepairMediaType.IMAGE;
        RepairMediaStorageService.StoredMedia stored = repairMediaStorageService.store(file, mediaType);

        return executeInTx(() -> {
            CustomerAccount account = requireCustomerAccount(customerUserId);
            RepairQuotation quotation = quotationRepository.findByIdAndCustomerIdAndIsDeletedFalse(quotationId, account.getCustomerId())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy báo giá: " + quotationId));

            BigDecimal resolvedAmount = (amount != null && amount.compareTo(BigDecimal.ZERO) > 0)
                    ? amount
                    : quotation.getTotalApprovedAmount();

            RepairPaymentProof proof = RepairPaymentProof.builder()
                    .quotationId(quotation.getId())
                    .amount(resolvedAmount)
                    .transferContent(quotation.getQuoteCode())
                    .proofFileUrl(stored.publicUrl())
                    .proofFileName(stored.originalFileName())
                    .note(note != null && !note.isBlank() ? note.trim() : null)
                    .status(PaymentProofStatus.PENDING_VERIFY)
                    .build();

            RepairPaymentProof saved = paymentProofRepository.save(proof);
            if (mediaLifecycleService != null) {
                mediaLifecycleService.attachReferenceByUrl(
                        stored.publicUrl(),
                        com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType.PAYMENT_PROOF,
                        saved.getId().toString(),
                        null
                );
            }
            syncOrderConfirmationsFromQuotation(quotation, customerUserId, saved);

            notifyStaffForQuotationEvent(quotation,
                    NotificationType.PAYMENT_PROOF_SUBMITTED,
                    "Khách đã gửi chứng từ thanh toán",
                    String.format("%s đã tải lên chứng từ cho báo giá %s (%,.0f đ).",
                            quotation.getCustomerName(), quotation.getQuoteCode(), resolvedAmount));

            return toPaymentProofResponse(saved);
        });
    }

    private <T> T executeInTx(java.util.function.Supplier<T> action) {
        if (transactionTemplate != null) {
            return transactionTemplate.execute(status -> action.get());
        }
        return action.get();
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private CustomerAccount requireCustomerAccount(UUID userId) {
        return customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết với hồ sơ khách hàng hoặc đã bị khóa", 403));
    }

    private RepairQuotation findQuotationById(UUID quotationId) {
        return quotationRepository.findByIdAndIsDeletedFalse(quotationId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy báo giá: " + quotationId));
    }

    private synchronized String generateQuoteCode() {
        String today = LocalDate.now().format(DATE_FORMAT);
        String prefix = "QT-" + today + "-";
        int seq = 1;
        String candidate = prefix + String.format("%03d", seq);
        while (quotationRepository.existsByQuoteCode(candidate)) {
            seq++;
            candidate = prefix + String.format("%03d", seq);
        }
        return candidate;
    }

    private List<WarrantyOptionDto> defaultWarrantyOptions() {
        if (pricingCatalogService != null) {
            List<WarrantyOptionDto> configured = pricingCatalogService.getActiveWarrantyOptionsOrDefault();
            if (configured != null && !configured.isEmpty()) {
                return configured;
            }
        }
        return List.of(
                new WarrantyOptionDto("STANDARD_6M", "Bảo hành 6 tháng", "Gói tiêu chuẩn", 6, BigDecimal.ZERO),
                new WarrantyOptionDto("EXTENDED_12M", "Bảo hành 1 năm", "Bảo vệ toàn diện linh kiện", 12, new BigDecimal("500000"))
        );
    }

    private Map<UUID, RepairCustomerUpdate> loadLatestUpdatesMap(Collection<UUID> orderIds) {
        if (repairCustomerUpdateRepository == null || orderIds == null || orderIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, RepairCustomerUpdate> map = new HashMap<>();
        for (RepairCustomerUpdate u : repairCustomerUpdateRepository.findByOrderIdInAndIsDeletedFalseOrderByPublishedAtDesc(orderIds)) {
            map.putIfAbsent(u.getOrderId(), u);
        }
        return map;
    }

    private WarrantyOptionDto resolveWarrantyOption(List<WarrantyOptionDto> options, String code) {
        if (options.isEmpty()) {
            options = defaultWarrantyOptions();
        }
        if (code == null || code.isBlank()) {
            return options.get(0);
        }
        return options.stream()
                .filter(opt -> code.equalsIgnoreCase(opt.code()))
                .findFirst()
                .orElseThrow(() -> new BusinessException("Gói bảo hành không hợp lệ: " + code));
    }

    private void recordOrderTimelineForQuotation(RepairQuotation quotation, String action, String note, UUID actorId) {
        for (RepairQuotationItem item : quotation.getItems()) {
            addTimeline(item.getRepairOrderId(), action, note, actorId);
        }
    }

    private void addTimeline(UUID orderId, String action, String note, UUID performedBy) {
        addTimeline(orderId, action, note, performedBy, null, null);
    }

    private void addTimeline(
            UUID orderId,
            String action,
            String note,
            UUID performedBy,
            RepairWorkflowStep step,
            RepairStatus status) {
        repairTimelineRepository.save(RepairTimeline.builder()
                .orderId(orderId)
                .action(action)
                .note(note)
                .performedBy(performedBy)
                .createdAt(Instant.now())
                .createdBy(performedBy)
                .workflowStepId(step != null ? step.getId() : null)
                .workflowStepKey(step != null ? step.getStepKey() : null)
                .workflowStepName(step != null ? step.getName() : null)
                .statusCode(status != null ? status.name() : null)
                .build());
    }

    private void syncDevicesStatus(UUID orderId, RepairStatus status) {
        if (repairDeviceRepository == null) return;
        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(orderId);
        if (devices != null && !devices.isEmpty()) {
            for (RepairDevice d : devices) {
                d.setStatus(status);
            }
            repairDeviceRepository.saveAll(devices);
        }
    }

    private int resolveSelectedWarrantyMonths(RepairQuotationItem item, long fee) {
        List<WarrantyOptionDto> options = readWarrantyOptions(item.getWarrantyOptionsJson());
        String code = item.getSelectedWarrantyCode();
        if (code != null && !code.isBlank()) {
            for (WarrantyOptionDto opt : options) {
                if (code.equalsIgnoreCase(opt.code())) {
                    return opt.months();
                }
            }
            java.util.regex.Matcher m = java.util.regex.Pattern.compile("(\\d+)\\s*M\\b", java.util.regex.Pattern.CASE_INSENSITIVE).matcher(code);
            if (m.find()) {
                return Integer.parseInt(m.group(1));
            }
            java.util.regex.Matcher y = java.util.regex.Pattern.compile("(\\d+)\\s*Y\\b", java.util.regex.Pattern.CASE_INSENSITIVE).matcher(code);
            if (y.find()) {
                return Integer.parseInt(y.group(1)) * 12;
            }
        }
        return fee > 0 ? 12 : 6;
    }

    private void syncOrderConfirmationsFromQuotation(
            RepairQuotation quotation,
            UUID confirmedByUserId,
            RepairPaymentProof paymentProof) {
        if (confirmationRepository == null || quotation.getItems() == null) {
            return;
        }
        Instant now = Instant.now();
        for (RepairQuotationItem item : quotation.getItems()) {
            RepairOrderConfirmation entity = confirmationRepository
                    .findByOrderIdAndIsDeletedFalse(item.getRepairOrderId())
                    .orElseGet(() -> RepairOrderConfirmation.builder()
                            .orderId(item.getRepairOrderId())
                            .confirmationStatus("PENDING_CUSTOMER")
                            .warrantyMonths(6)
                            .warrantyExtraFee(0L)
                            .baseAmount(0L)
                            .totalAmount(0L)
                            .build());

            long base = item.getBaseCost() != null ? item.getBaseCost().longValue() : 0L;
            long fee = item.getWarrantyFee() != null ? item.getWarrantyFee().longValue() : 0L;
            long total = item.getFinalAmount() != null ? item.getFinalAmount().longValue() : (base + fee);
            int months = resolveSelectedWarrantyMonths(item, fee);

            entity.setBaseAmount(base);
            entity.setWarrantyMonths(months);
            entity.setWarrantyExtraFee(fee);
            entity.setTotalAmount(total);
            if (confirmedByUserId != null) {
                entity.setConfirmedByUserId(confirmedByUserId);
            }

            if (item.getDecision() == QuotationItemDecision.APPROVED) {
                if (paymentProof != null) {
                    entity.setConfirmationStatus("PAYMENT_SUBMITTED");
                    entity.setPaymentProofUrl(paymentProof.getProofFileUrl());
                    entity.setPaymentProofFileName(paymentProof.getProofFileName());
                    entity.setPaymentSubmittedAt(now);
                    entity.setTransferReference(paymentProof.getTransferContent());
                } else if (!"PAYMENT_SUBMITTED".equalsIgnoreCase(entity.getConfirmationStatus())) {
                    entity.setConfirmationStatus("APPROVED");
                }
                if (entity.getApprovedAt() == null) {
                    entity.setApprovedAt(now);
                }
                entity.setRejectionReason(null);
            } else if (item.getDecision() == QuotationItemDecision.REJECTED) {
                entity.setConfirmationStatus("REJECTED");
                entity.setRejectionReason(item.getRejectReason());
                entity.setRejectedAt(now);
            } else {
                entity.setConfirmationStatus("PENDING_CUSTOMER");
            }
            confirmationRepository.save(entity);
        }
    }

    private void notifyCustomerAccounts(RepairQuotation quotation, NotificationType type, String title, String body) {
        try {
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(quotation.getCustomerId());
            for (CustomerAccount account : accounts) {
                if (account.isActive()) {
                    notificationService.sendToUser(
                            account.getUserId(),
                            type,
                            title,
                            body,
                            "REPAIR_QUOTATION",
                            quotation.getId().toString(),
                            true
                    );
                }
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo tới khách hàng cho báo giá {}: {}", quotation.getQuoteCode(), ex.getMessage());
        }
    }

    private void notifyManagersForApproval(RepairQuotation quotation, UUID submitterUserId) {
        try {
            String submitterName = resolveUserName(submitterUserId);
            String prefix = submitterName != null ? submitterName + " vừa lập " : "Nhân viên vừa lập ";
            notificationService.sendToRoles(
                    QUOTATION_APPROVER_ROLES,
                    NotificationType.QUOTATION_PENDING_APPROVAL,
                    "Có báo giá mới chờ duyệt: " + quotation.getQuoteCode(),
                    String.format("%sbáo giá %s cho khách hàng %s (%d thiết bị, dự kiến %,.0f đ). Vui lòng kiểm tra và duyệt trước khi gửi khách.",
                            prefix,
                            quotation.getQuoteCode(),
                            quotation.getCustomerName(),
                            quotation.getItems() != null ? quotation.getItems().size() : 0,
                            quotation.getTotalEstimatedAmount() != null ? quotation.getTotalEstimatedAmount() : BigDecimal.ZERO),
                    "REPAIR_QUOTATION",
                    quotation.getId().toString(),
                    true
            );
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo duyệt báo giá {} cho quản lý: {}", quotation.getQuoteCode(), ex.getMessage());
        }
    }

    private void notifyQuotationSubmitter(RepairQuotation quotation, UUID reviewerId, boolean approved, String reason) {
        try {
            Set<UUID> recipients = new LinkedHashSet<>();
            if (quotation.getSubmittedBy() != null && !quotation.getSubmittedBy().equals(reviewerId)) {
                recipients.add(quotation.getSubmittedBy());
            }
            if (quotation.getCreatedBy() != null && !quotation.getCreatedBy().equals(reviewerId)) {
                recipients.add(quotation.getCreatedBy());
            }
            if (recipients.isEmpty()) return;

            String title = approved
                    ? "Báo giá " + quotation.getQuoteCode() + " đã được duyệt gửi khách"
                    : "Báo giá " + quotation.getQuoteCode() + " cần chỉnh sửa lại";
            String body = approved
                    ? String.format("Quản lý đã chấp nhận báo giá %s (%s) và hệ thống đã gửi tới khách hàng.",
                            quotation.getQuoteCode(), quotation.getCustomerName())
                    : String.format("Quản lý chưa duyệt báo giá %s (%s). Lý do: %s",
                            quotation.getQuoteCode(), quotation.getCustomerName(), reason);

            for (UUID recipientId : recipients) {
                notificationService.sendToUser(
                        recipientId,
                        NotificationType.QUOTATION_APPROVAL_REVIEWED,
                        title,
                        body,
                        "REPAIR_QUOTATION",
                        quotation.getId().toString(),
                        true
                );
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo kết quả duyệt báo giá {} cho nhân viên: {}", quotation.getQuoteCode(), ex.getMessage());
        }
    }

    private String resolveUserName(UUID userId) {
        if (userId == null || userRepository == null) {
            return null;
        }
        return userRepository.findByIdAndIsDeletedFalse(userId)
                .map(UserEntity::getFullName)
                .filter(name -> name != null && !name.isBlank())
                .orElse(null);
    }

    private void notifyStaffForQuotationEvent(RepairQuotation quotation, NotificationType type, String title, String body) {
        try {
            Set<UUID> recipients = new LinkedHashSet<>();
            if (quotation.getCreatedBy() != null) {
                recipients.add(quotation.getCreatedBy());
            }
            for (RepairQuotationItem item : quotation.getItems()) {
                repairOrderRepository.findByIdAndIsDeletedFalse(item.getRepairOrderId()).ifPresent(order -> {
                    if (order.getReceivedBy() != null) recipients.add(order.getReceivedBy());
                    if (order.getAssignedTo() != null) recipients.add(order.getAssignedTo());
                });
            }
            for (UUID userId : recipients) {
                notificationService.sendToUser(
                        userId,
                        type,
                        title,
                        body,
                        "REPAIR_QUOTATION",
                        quotation.getId().toString(),
                        true
                );
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo cho nhân viên về báo giá {}: {}", quotation.getQuoteCode(), ex.getMessage());
        }
    }

    private QuotationResponse toResponse(RepairQuotation quotation) {
        List<UUID> itemOrderIds = quotation.getItems() != null
                ? quotation.getItems().stream().map(RepairQuotationItem::getRepairOrderId).filter(Objects::nonNull).toList()
                : List.of();
        Map<UUID, RepairOrder> orderMap = new HashMap<>();
        if (!itemOrderIds.isEmpty()) {
            List<RepairOrder> foundOrders = repairOrderRepository.findAllById(itemOrderIds);
            if (foundOrders != null) {
                for (RepairOrder ro : foundOrders) {
                    if (ro != null && !Boolean.TRUE.equals(ro.getIsDeleted())) {
                        orderMap.put(ro.getId(), ro);
                    }
                }
            }
        }
        Map<UUID, RepairCustomerUpdate> latestUpdateMap = loadLatestUpdatesMap(itemOrderIds);

        List<QuotationItemResponse> itemResponses = quotation.getItems().stream()
                .map(item -> toItemResponse(item, orderMap.get(item.getRepairOrderId()), latestUpdateMap.get(item.getRepairOrderId())))
                .toList();

        int approvedCount = (int) itemResponses.stream().filter(i -> i.decision() == QuotationItemDecision.APPROVED).count();
        int rejectedCount = (int) itemResponses.stream().filter(i -> i.decision() == QuotationItemDecision.REJECTED).count();
        int pendingCount = (int) itemResponses.stream().filter(i -> i.decision() == QuotationItemDecision.PENDING).count();

        BigDecimal qrAmount = quotation.getTotalApprovedAmount() != null && quotation.getTotalApprovedAmount().compareTo(BigDecimal.ZERO) > 0
                ? quotation.getTotalApprovedAmount()
                : quotation.getTotalEstimatedAmount();

        PortalSupportConfigResponse supportConfig = portalSupportConfigService.getSupportConfig();
        String vietQrPayload = VietQrPayloadBuilder.build(
                supportConfig.getBankBin(),
                supportConfig.getBankAccountNumber(),
                qrAmount,
                quotation.getQuoteCode()
        );
        QuotationBankInfoResponse bankInfo = new QuotationBankInfoResponse(
                supportConfig.getBankName(),
                supportConfig.getBankBin(),
                supportConfig.getBankAccountNumber(),
                supportConfig.getBankAccountHolder(),
                quotation.getQuoteCode(),
                qrAmount,
                vietQrPayload
        );

        List<PaymentProofResponse> proofs = paymentProofRepository
                .findByQuotationIdAndIsDeletedFalseOrderByCreatedAtDesc(quotation.getId())
                .stream()
                .map(this::toPaymentProofResponse)
                .toList();

        return new QuotationResponse(
                quotation.getId(),
                quotation.getQuoteCode(),
                quotation.getCustomerId(),
                quotation.getCustomerName(),
                quotation.getCustomerPhone(),
                quotation.getTitle(),
                quotation.getNote(),
                quotation.getStatus(),
                quotation.getStatus() != null ? quotation.getStatus().getLabel() : "",
                quotation.getTotalEstimatedAmount(),
                quotation.getTotalApprovedAmount(),
                quotation.getSentAt(),
                quotation.getRespondedAt(),
                quotation.getExpiresAt(),
                quotation.getCreatedAt(),
                itemResponses.size(),
                approvedCount,
                rejectedCount,
                pendingCount,
                bankInfo,
                itemResponses,
                proofs,
                quotation.getSubmittedBy(),
                resolveUserName(quotation.getSubmittedBy()),
                quotation.getSubmittedForApprovalAt(),
                quotation.getApprovedBy(),
                resolveUserName(quotation.getApprovedBy()),
                quotation.getApprovedAt(),
                quotation.getAdminRejectionReason()
        );
    }

    private QuotationItemResponse toItemResponse(
            RepairQuotationItem item,
            RepairOrder linkedOrder,
            RepairCustomerUpdate latestUpdate) {
        List<QuotationLineItemResponse> lines = item.getLineItems().stream()
                .map(l -> new QuotationLineItemResponse(
                        l.getId(),
                        l.getDescription(),
                        l.getQuantity(),
                        l.getUnitPrice(),
                        l.getAmount(),
                        l.getSortOrder()
                ))
                .toList();

        String latestNote = null;
        if (latestUpdate != null) {
            String title = latestUpdate.getTitle() != null ? latestUpdate.getTitle().trim() : "";
            String msg = latestUpdate.getMessage() != null ? latestUpdate.getMessage().trim() : "";
            latestNote = !msg.isEmpty() && !msg.equalsIgnoreCase(title) && !title.isEmpty()
                    ? title + ": " + msg
                    : (!msg.isEmpty() ? msg : title);
        }

        return new QuotationItemResponse(
                item.getId(),
                item.getRepairOrderId(),
                item.getOrderCode(),
                item.getDeviceName(),
                item.getDeviceType(),
                item.getSerialNumber(),
                readDiagnosedErrors(item.getDiagnosedErrorsJson()),
                lines,
                item.getBaseCost(),
                item.getDiscountAmount() != null ? item.getDiscountAmount() : BigDecimal.ZERO,
                readWarrantyOptions(item.getWarrantyOptionsJson()),
                item.getSelectedWarrantyCode(),
                item.getSelectedWarrantyLabel(),
                item.getWarrantyFee(),
                item.getFinalAmount(),
                item.getDecision(),
                item.getDecision() != null ? item.getDecision().getLabel() : "",
                item.getRejectReason(),
                item.getDecidedAt(),
                linkedOrder != null && linkedOrder.getStatus() != null ? linkedOrder.getStatus().name() : null,
                linkedOrder != null && linkedOrder.getStatus() != null ? linkedOrder.getStatus().getLabel() : null,
                linkedOrder != null ? linkedOrder.getReceivedAt() : null,
                linkedOrder != null ? linkedOrder.getDescription() : null,
                latestNote
        );
    }

    private PaymentProofResponse toPaymentProofResponse(RepairPaymentProof proof) {
        return new PaymentProofResponse(
                proof.getId(),
                proof.getQuotationId(),
                proof.getAmount(),
                proof.getTransferContent(),
                proof.getProofFileUrl(),
                proof.getProofFileName(),
                proof.getNote(),
                proof.getStatus(),
                proof.getStatus() != null ? proof.getStatus().getLabel() : "",
                proof.getVerifiedBy(),
                proof.getVerifiedAt(),
                proof.getRejectionReason(),
                proof.getCreatedAt()
        );
    }

    private String writeJson(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (Exception ex) {
            return "[]";
        }
    }

    private List<DiagnosedErrorDto> readDiagnosedErrors(String json) {
        if (json == null || json.isBlank()) return List.of();
        try {
            return objectMapper.readValue(json, new TypeReference<>() {});
        } catch (Exception ex) {
            return List.of();
        }
    }

    private List<WarrantyOptionDto> readWarrantyOptions(String json) {
        if (json == null || json.isBlank()) return defaultWarrantyOptions();
        try {
            List<WarrantyOptionDto> list = objectMapper.readValue(json, new TypeReference<>() {});
            return list.isEmpty() ? defaultWarrantyOptions() : list;
        } catch (Exception ex) {
            return defaultWarrantyOptions();
        }
    }
}
