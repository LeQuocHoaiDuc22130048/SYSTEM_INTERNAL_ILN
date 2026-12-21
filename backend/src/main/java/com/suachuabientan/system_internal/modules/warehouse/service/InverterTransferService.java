package com.suachuabientan.system_internal.modules.warehouse.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.CreateInverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.ReviewInverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterTransferRequestResponse;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterItem;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.entity.StoreLocation;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterTransferStatus;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterItemRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterTransferRequestRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.StoreLocationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class InverterTransferService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private static final List<UserRole> ADMIN_REVIEW_ROLES = List.of(
            UserRole.SUPER_ADMIN,
            UserRole.ADMIN
    );

    private final InverterTransferRequestRepository transferRequestRepository;
    private final InverterItemRepository inverterItemRepository;
    private final RepairOrderRepository repairOrderRepository;
    private final RepairDeviceRepository repairDeviceRepository;
    private final RepairTimelineRepository repairTimelineRepository;
    private final StoreLocationRepository storeLocationRepository;
    private final UserRepository userRepository;
    private final InverterService inverterService;
    private final NotificationService notificationService;

    @Transactional
    public InverterTransferRequestResponse createRequest(CreateInverterTransferRequest request, UUID requesterId) {
        RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(request.repairOrderId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa: " + request.repairOrderId()));

        if (order.getStatus() == RepairStatus.CANCELLED) {
            throw new BusinessException("Không thể tạo yêu cầu chuyển kho cho đơn hàng đã hủy");
        }

        if (transferRequestRepository.existsByRepairOrderIdAndStatusAndIsDeletedFalse(
                order.getId(), InverterTransferStatus.PENDING)) {
            throw new BusinessException("Đơn hàng " + order.getOrderCode() + " đã có yêu cầu chuyển qua kho đang chờ Admin duyệt");
        }

        if (transferRequestRepository.existsByRepairOrderIdAndStatusAndIsDeletedFalse(
                order.getId(), InverterTransferStatus.APPROVED)
                || inverterItemRepository.findBySourceRepairOrderIdAndIsDeletedFalse(order.getId()).isPresent()) {
            throw new BusinessException("Biến tần của đơn hàng " + order.getOrderCode() + " đã được chuyển vào Kho Biến Tần trước đó");
        }

        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(order.getId());
        RepairDevice primaryDevice = (devices != null && !devices.isEmpty()) ? devices.get(0) : null;

        String name = firstNonBlank(request.inverterName(),
                primaryDevice != null ? primaryDevice.getDeviceName() : null,
                order.getDeviceName(),
                "Biến tần " + order.getOrderCode());
        String model = firstNonBlank(request.model(),
                primaryDevice != null ? primaryDevice.getDeviceType() : null,
                order.getDeviceType());
        String serial = firstNonBlank(request.serialNumber(),
                primaryDevice != null ? primaryDevice.getSerialNumber() : null,
                order.getSerialNumber());
        if (serial == null) {
            throw new BusinessException("Số Serial (S/N) biến tần không được để trống khi chuyển qua Kho Biến Tần");
        }

        LocalDate receivedDate = order.getCreatedAt() != null
                ? order.getCreatedAt().atZone(VN_ZONE).toLocalDate()
                : LocalDate.now();

        UUID targetLocId = inverterService.resolveLocationId(request.targetLocationId(), request.targetLocation(), requesterId);
        StoreLocation targetLoc = targetLocId != null
                ? storeLocationRepository.findByIdAndIsDeletedFalse(targetLocId).orElse(null)
                : null;
        String displayLoc = targetLoc != null ? targetLoc.getCode() : trimToNull(request.targetLocation());

        InverterTransferRequest entity = InverterTransferRequest.builder()
                .repairOrderId(order.getId())
                .orderCode(order.getOrderCode())
                .customerId(order.getCustomerId())
                .customerName(trimToNull(order.getCustomerName()))
                .customerPhone(trimToNull(order.getCustomerPhone()))
                .receivedDate(receivedDate)
                .inverterName(name)
                .brand(trimToNull(request.brand()))
                .model(model)
                .powerRating(trimToNull(request.powerRating()))
                .voltageSpec(trimToNull(request.voltageSpec()))
                .serialNumber(serial)
                .conditionStatus(request.conditionStatus() != null ? request.conditionStatus() : InverterCondition.REPAIRED)
                .targetLocation(displayLoc)
                .targetLocationId(targetLocId)
                .reason(trimToNull(request.reason()))
                .note(trimToNull(request.note()))
                .status(InverterTransferStatus.PENDING)
                .requestedBy(requesterId)
                .requestedAt(Instant.now())
                .build();
        entity.setCreatedBy(requesterId);
        entity.setUpdatedBy(requesterId);

        InverterTransferRequest saved = transferRequestRepository.saveAndFlush(entity);

        UserEntity requester = userRepository.findByIdAndIsDeletedFalse(requesterId).orElse(null);
        String requesterName = requester != null ? requester.getFullName() : "Nhân viên";

        repairTimelineRepository.saveAndFlush(RepairTimeline.builder()
                .orderId(order.getId())
                .action("Yêu cầu chuyển kho biến tần")
                .note(requesterName + " đã gửi yêu cầu chuyển biến tần (" + name
                        + (serial != null ? ", S/N: " + serial : "")
                        + ") qua Kho Biến Tần"
                        + (saved.getReason() != null ? ". Lý do: " + saved.getReason() : ""))
                .performedBy(requesterId)
                .createdBy(requesterId)
                .createdAt(Instant.now())
                .build());

        // Gửi thông báo cho Admin để duyệt chuyển kho
        try {
            String title = "Yêu cầu chuyển biến tần qua kho: " + order.getOrderCode();
            String body = requesterName + " đề nghị chuyển biến tần \"" + name + "\""
                    + (serial != null ? " (S/N: " + serial + ")" : "")
                    + " từ đơn " + order.getOrderCode() + " vào Kho Biến Tần."
                    + (saved.getReason() != null ? " Lý do: " + saved.getReason() : "");
            notificationService.sendToRoles(
                    ADMIN_REVIEW_ROLES,
                    NotificationType.INVERTER_TRANSFER_REQUESTED,
                    title,
                    body,
                    "INVERTER_TRANSFER",
                    saved.getId().toString(),
                    true
            );
        } catch (Exception e) {
            log.warn("Không thể gửi thông báo yêu cầu chuyển kho cho Admin: {}", e.getMessage());
        }

        log.info("Nhân viên {} đã tạo yêu cầu chuyển kho biến tần: requestId={}, orderCode={}",
                requesterId, saved.getId(), order.getOrderCode());
        return toResponse(saved);
    }

    @Transactional(readOnly = true)
    public Page<InverterTransferRequestResponse> listRequests(InverterTransferStatus status, Pageable pageable) {
        Page<InverterTransferRequest> page = status != null
                ? transferRequestRepository.findByStatusAndIsDeletedFalseOrderByRequestedAtDesc(status, pageable)
                : transferRequestRepository.findByIsDeletedFalseOrderByRequestedAtDesc(pageable);
        return page.map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public long countPending() {
        return transferRequestRepository.countByStatusAndIsDeletedFalse(InverterTransferStatus.PENDING);
    }

    @Transactional(readOnly = true)
    public InverterTransferRequestResponse getLatestByOrderId(UUID repairOrderId) {
        return transferRequestRepository
                .findFirstByRepairOrderIdAndIsDeletedFalseOrderByRequestedAtDesc(repairOrderId)
                .map(this::toResponse)
                .orElse(null);
    }

    @Transactional
    public InverterTransferRequestResponse approve(UUID requestId, ReviewInverterTransferRequest review, UUID adminId) {
        InverterTransferRequest req = transferRequestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu chuyển kho: " + requestId));

        if (req.getStatus() != InverterTransferStatus.PENDING) {
            throw new BusinessException("Yêu cầu chuyển kho này đã được xử lý trước đó (" + req.getStatus().name() + ")");
        }

        String finalLocation = review != null && StringUtils.hasText(review.targetLocation())
                ? review.targetLocation().trim()
                : req.getTargetLocation();
        UUID finalLocationId = req.getTargetLocationId();
        if (review != null && StringUtils.hasText(review.targetLocationId())) {
            finalLocationId = inverterService.resolveLocationId(review.targetLocationId(), finalLocation, adminId);
        } else if (review != null && StringUtils.hasText(review.targetLocation())) {
            finalLocationId = inverterService.resolveLocationId(null, review.targetLocation(), adminId);
        }

        InverterCondition finalCondition = (review != null && review.conditionStatus() != null)
                ? review.conditionStatus()
                : req.getConditionStatus();
        String finalBrand = (review != null && StringUtils.hasText(review.brand())) ? review.brand().trim() : req.getBrand();
        String finalPower = (review != null && StringUtils.hasText(review.powerRating())) ? review.powerRating().trim() : req.getPowerRating();
        String finalVoltage = (review != null && StringUtils.hasText(review.voltageSpec())) ? review.voltageSpec().trim() : req.getVoltageSpec();
        String reviewNote = review != null ? trimToNull(review.reviewNote()) : null;

        // Đảm bảo ánh xạ đầy đủ thông tin khách hàng & ngày nhận từ đơn hàng gốc
        UUID customerId = req.getCustomerId();
        String customerName = req.getCustomerName();
        String customerPhone = req.getCustomerPhone();
        LocalDate receivedDate = req.getReceivedDate();
        if (customerName == null || receivedDate == null) {
            RepairOrder sourceOrder = repairOrderRepository.findByIdAndIsDeletedFalse(req.getRepairOrderId()).orElse(null);
            if (sourceOrder != null) {
                if (customerId == null) customerId = sourceOrder.getCustomerId();
                if (customerName == null) customerName = trimToNull(sourceOrder.getCustomerName());
                if (customerPhone == null) customerPhone = trimToNull(sourceOrder.getCustomerPhone());
                if (receivedDate == null && sourceOrder.getCreatedAt() != null) {
                    receivedDate = sourceOrder.getCreatedAt().atZone(VN_ZONE).toLocalDate();
                }
            }
        }

        InverterItem createdInverter = inverterService.createFromApprovedTransfer(
                req.getRepairOrderId(),
                req.getOrderCode(),
                customerId,
                customerName,
                customerPhone,
                receivedDate,
                req.getInverterName(),
                finalBrand,
                req.getModel(),
                finalPower,
                finalVoltage,
                req.getSerialNumber(),
                finalCondition,
                finalLocation,
                finalLocationId,
                req.getReason(),
                firstNonBlank(reviewNote, req.getNote()),
                adminId
        );

        req.setCustomerId(customerId);
        req.setCustomerName(customerName);
        req.setCustomerPhone(customerPhone);
        req.setReceivedDate(receivedDate);

        req.setBrand(finalBrand);
        req.setPowerRating(finalPower);
        req.setVoltageSpec(finalVoltage);
        req.setConditionStatus(finalCondition);
        req.setTargetLocation(createdInverter.getLocation());
        req.setTargetLocationId(createdInverter.getCurrentLocationId());
        req.setStatus(InverterTransferStatus.APPROVED);
        req.setReviewedBy(adminId);
        req.setReviewedAt(Instant.now());
        req.setReviewNote(reviewNote);
        req.setCreatedInverterId(createdInverter.getId());
        req.setUpdatedBy(adminId);

        InverterTransferRequest saved = transferRequestRepository.saveAndFlush(req);

        UserEntity admin = userRepository.findByIdAndIsDeletedFalse(adminId).orElse(null);
        String adminName = admin != null ? admin.getFullName() : "Admin";

        repairTimelineRepository.saveAndFlush(RepairTimeline.builder()
                .orderId(req.getRepairOrderId())
                .action("Đã chuyển biến tần vào kho")
                .note(adminName + " đã chấp nhận chuyển biến tần \"" + req.getInverterName()
                        + "\" vào Kho Biến Tần (Mã QR: " + createdInverter.getQrCode()
                        + (createdInverter.getLocation() != null ? ", Vị trí: " + createdInverter.getLocation() : "")
                        + ")" + (reviewNote != null ? ". Ghi chú: " + reviewNote : ""))
                .performedBy(adminId)
                .createdBy(adminId)
                .createdAt(Instant.now())
                .build());

        // Gửi thông báo kết quả về cho nhân viên tạo yêu cầu
        try {
            notificationService.sendToUser(
                    req.getRequestedBy(),
                    NotificationType.INVERTER_TRANSFER_REVIEWED,
                    "Admin đã duyệt chuyển kho: " + req.getOrderCode(),
                    adminName + " đã chấp nhận chuyển biến tần \"" + req.getInverterName()
                            + "\" vào Kho Biến Tần (QR: " + createdInverter.getQrCode() + ").",
                    "INVERTER_TRANSFER",
                    saved.getId().toString(),
                    true
            );
        } catch (Exception e) {
            log.warn("Không thể gửi thông báo duyệt chuyển kho cho nhân viên {}: {}", req.getRequestedBy(), e.getMessage());
        }

        log.info("Admin {} đã duyệt yêu cầu chuyển kho {} -> inverterId={}", adminId, requestId, createdInverter.getId());
        return toResponse(saved, createdInverter);
    }

    @Transactional
    public InverterTransferRequestResponse reject(UUID requestId, ReviewInverterTransferRequest review, UUID adminId) {
        InverterTransferRequest req = transferRequestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu chuyển kho: " + requestId));

        if (req.getStatus() != InverterTransferStatus.PENDING) {
            throw new BusinessException("Yêu cầu chuyển kho này đã được xử lý trước đó (" + req.getStatus().name() + ")");
        }

        String reviewNote = review != null ? trimToNull(review.reviewNote()) : null;
        req.setStatus(InverterTransferStatus.REJECTED);
        req.setReviewedBy(adminId);
        req.setReviewedAt(Instant.now());
        req.setReviewNote(reviewNote);
        req.setUpdatedBy(adminId);

        InverterTransferRequest saved = transferRequestRepository.saveAndFlush(req);

        UserEntity admin = userRepository.findByIdAndIsDeletedFalse(adminId).orElse(null);
        String adminName = admin != null ? admin.getFullName() : "Admin";

        repairTimelineRepository.saveAndFlush(RepairTimeline.builder()
                .orderId(req.getRepairOrderId())
                .action("Từ chối yêu cầu chuyển kho")
                .note(adminName + " đã từ chối yêu cầu chuyển biến tần qua kho"
                        + (reviewNote != null ? ". Lý do: " + reviewNote : ""))
                .performedBy(adminId)
                .createdBy(adminId)
                .createdAt(Instant.now())
                .build());

        try {
            notificationService.sendToUser(
                    req.getRequestedBy(),
                    NotificationType.INVERTER_TRANSFER_REVIEWED,
                    "Từ chối chuyển kho: " + req.getOrderCode(),
                    adminName + " đã từ chối yêu cầu chuyển biến tần \"" + req.getInverterName() + "\" vào kho."
                            + (reviewNote != null ? " Lý do: " + reviewNote : ""),
                    "INVERTER_TRANSFER",
                    saved.getId().toString(),
                    true
            );
        } catch (Exception e) {
            log.warn("Không thể gửi thông báo từ chối chuyển kho cho nhân viên {}: {}", req.getRequestedBy(), e.getMessage());
        }

        return toResponse(saved);
    }

    private InverterTransferRequestResponse toResponse(InverterTransferRequest req) {
        InverterItem created = req.getCreatedInverterId() != null
                ? inverterItemRepository.findByIdAndIsDeletedFalse(req.getCreatedInverterId()).orElse(null)
                : null;
        return toResponse(req, created);
    }

    private InverterTransferRequestResponse toResponse(InverterTransferRequest req, InverterItem created) {
        UserEntity requester = req.getRequestedBy() != null
                ? userRepository.findByIdAndIsDeletedFalse(req.getRequestedBy()).orElse(null)
                : null;
        UserEntity reviewer = req.getReviewedBy() != null
                ? userRepository.findByIdAndIsDeletedFalse(req.getReviewedBy()).orElse(null)
                : null;

        return new InverterTransferRequestResponse(
                req.getId(),
                req.getRepairOrderId(),
                req.getOrderCode(),
                req.getCustomerId(),
                req.getCustomerName(),
                req.getCustomerPhone(),
                req.getReceivedDate(),
                req.getInverterName(),
                req.getBrand(),
                req.getModel(),
                req.getPowerRating(),
                req.getVoltageSpec(),
                req.getSerialNumber(),
                req.getConditionStatus() != null ? req.getConditionStatus().name() : InverterCondition.REPAIRED.name(),
                req.getTargetLocation(),
                req.getTargetLocationId(),
                req.getReason(),
                req.getNote(),
                req.getStatus() != null ? req.getStatus().name() : InverterTransferStatus.PENDING.name(),
                req.getRequestedBy(),
                requester != null ? requester.getFullName() : "Nhân viên",
                requester != null ? requester.getEmployeeCode() : null,
                req.getRequestedAt(),
                req.getReviewedBy(),
                reviewer != null ? reviewer.getFullName() : null,
                req.getReviewedAt(),
                req.getReviewNote(),
                req.getCreatedInverterId(),
                created != null ? created.getQrCode() : null
        );
    }

    private String firstNonBlank(String... candidates) {
        for (String c : candidates) {
            if (StringUtils.hasText(c)) return c.trim();
        }
        return null;
    }

    private String trimToNull(String val) {
        return StringUtils.hasText(val) ? val.trim() : null;
    }
}
