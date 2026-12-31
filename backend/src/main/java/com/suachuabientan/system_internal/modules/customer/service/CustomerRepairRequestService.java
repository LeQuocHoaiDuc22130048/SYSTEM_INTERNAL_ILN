package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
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
import com.suachuabientan.system_internal.modules.repair.dto.request.AssignRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.CreateRepairDeviceRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.CreateRepairOrderRequest;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairOrderResponse;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.service.RepairService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import jakarta.persistence.criteria.Predicate;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.*;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerRepairRequestService {

    private static final DateTimeFormatter DATE_FORMAT = DateTimeFormatter.ofPattern("yyyyMMdd");
    private static final List<UserRole> MANAGER_ROLES = List.of(
            UserRole.SUPER_ADMIN,
            UserRole.ADMIN,
            UserRole.MANAGER
    );

    private final CustomerRepairRequestRepository requestRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final CustomerRepository customerRepository;
    private final UserRepository userRepository;
    private final RepairService repairService;
    private final RepairImageRepository repairImageRepository;

    private NotificationService notificationService;
    private com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService;

    @Autowired(required = false)
    public void setNotificationService(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    @Autowired(required = false)
    public void setMediaLifecycleService(
            com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }

    // ── Customer Portal APIs ──────────────────────────────────────────────────

    @Transactional
    public CustomerRepairRequestResponse createRequest(UUID customerUserId, CreateCustomerRepairRequestDto dto) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng hoặc đã bị khóa", 403));

        Customer customer = customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng"));
        if (!customer.isActive()) {
            throw new BusinessException("Hồ sơ khách hàng đang tạm khóa, không thể gửi yêu cầu", 403);
        }

        String suppliedPhone = dto.contactPhone() != null && !dto.contactPhone().isBlank()
                ? dto.contactPhone().trim()
                : null;
        String resolvedPhone = suppliedPhone != null
                ? suppliedPhone
                : (account.getPhone() != null && !account.getPhone().isBlank()
                ? account.getPhone().trim()
                : (customer.getPhone() != null && !customer.getPhone().isBlank()
                ? customer.getPhone().trim()
                : null));
        if (resolvedPhone == null) {
            throw new BusinessException("Vui lòng bổ sung số điện thoại liên hệ trước khi gửi yêu cầu sửa chữa", 400);
        }
        if (suppliedPhone != null) {
            if (account.getPhone() == null || account.getPhone().isBlank()) {
                account.setPhone(suppliedPhone);
                customerAccountRepository.save(account);
            }
            if (customer.getPhone() == null || customer.getPhone().isBlank()) {
                customer.setPhone(suppliedPhone);
                customerRepository.save(customer);
            }
            userRepository.findByIdAndIsDeletedFalse(customerUserId).ifPresent(u -> {
                if (u.getPhone() == null || u.getPhone().isBlank()) {
                    u.setPhone(suppliedPhone);
                    userRepository.save(u);
                }
            });
        }

        String normalizedPriority = "URGENT".equalsIgnoreCase(dto.priority()) ? "URGENT" : "NORMAL";
        List<String> cleanImages = dto.images() == null
                ? List.of()
                : dto.images().stream()
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .distinct()
                .toList();

        CustomerRepairRequest entity = CustomerRepairRequest.builder()
                .requestCode(generateRequestCode())
                .customerId(customer.getId())
                .customerUserId(customerUserId)
                .customerName(customer.getCustomerName())
                .customerPhone(resolvedPhone)
                .deviceName(dto.deviceName().trim())
                .deviceType(dto.deviceType() != null && !dto.deviceType().isBlank() ? dto.deviceType().trim() : null)
                .serialNumber(dto.serialNumber() != null && !dto.serialNumber().isBlank() ? dto.serialNumber().trim() : null)
                .issueDescription(dto.issueDescription().trim())
                .images(cleanImages.isEmpty() ? null : String.join(",", cleanImages))
                .priority(normalizedPriority)
                .status(CustomerRepairRequestStatus.PENDING)
                .build();

        CustomerRepairRequest saved = requestRepository.save(entity);
        if (mediaLifecycleService != null && !cleanImages.isEmpty()) {
            for (String url : cleanImages) {
                mediaLifecycleService.attachReferenceByUrl(
                        url,
                        com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType.REPAIR_REQUEST,
                        saved.getId().toString(),
                        null
                );
            }
        }
        notifyManagersOfNewRequest(saved);
        return toResponse(saved);
    }

    @Transactional(readOnly = true)
    public Page<CustomerRepairRequestResponse> getMyRequests(UUID customerUserId, Pageable pageable) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng", 403));
        return requestRepository
                .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(account.getCustomerId(), pageable)
                .map(this::toResponse);
    }

    @Transactional
    public CustomerRepairRequestResponse cancelMyRequest(UUID customerUserId, UUID requestId) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng", 403));

        CustomerRepairRequest entity = requestRepository
                .findByIdAndCustomerIdAndIsDeletedFalse(requestId, account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu sửa chữa: " + requestId));

        if (entity.getStatus() != CustomerRepairRequestStatus.PENDING) {
            throw new BusinessException("Chỉ có thể hủy yêu cầu đang ở trạng thái Chờ duyệt");
        }
        entity.setStatus(CustomerRepairRequestStatus.CANCELLED);
        return toResponse(requestRepository.save(entity));
    }

    // ── Admin / Manager APIs ──────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public Page<CustomerRepairRequestResponse> searchRequests(
            String keyword,
            CustomerRepairRequestStatus status,
            String priority,
            UUID customerId,
            Pageable pageable) {
        Specification<CustomerRepairRequest> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.isFalse(root.get("isDeleted")));

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }
            if (priority != null && !priority.isBlank()) {
                predicates.add(cb.equal(cb.upper(root.get("priority")), priority.trim().toUpperCase(Locale.ROOT)));
            }
            if (customerId != null) {
                predicates.add(cb.equal(root.get("customerId"), customerId));
            }
            if (keyword != null && !keyword.isBlank()) {
                String pattern = "%" + keyword.trim().toLowerCase(Locale.ROOT) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("requestCode")), pattern),
                        cb.like(cb.lower(root.get("customerName")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("customerPhone"), "")), pattern),
                        cb.like(cb.lower(root.get("deviceName")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("serialNumber"), "")), pattern),
                        cb.like(cb.lower(root.get("issueDescription")), pattern)
                ));
            }
            query.orderBy(cb.desc(root.get("createdAt")));
            return cb.and(predicates.toArray(new Predicate[0]));
        };

        return requestRepository.findAll(spec, pageable).map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public CustomerRepairRequestResponse getById(UUID requestId) {
        CustomerRepairRequest entity = requestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu sửa chữa: " + requestId));
        return toResponse(entity);
    }

    @Transactional(readOnly = true)
    public Map<String, Long> getSummary() {
        long pending = requestRepository.countByStatusAndIsDeletedFalse(CustomerRepairRequestStatus.PENDING);
        long approved = requestRepository.countByStatusAndIsDeletedFalse(CustomerRepairRequestStatus.APPROVED);
        long rejected = requestRepository.countByStatusAndIsDeletedFalse(CustomerRepairRequestStatus.REJECTED);
        long cancelled = requestRepository.countByStatusAndIsDeletedFalse(CustomerRepairRequestStatus.CANCELLED);
        return Map.of(
                "total", pending + approved + rejected + cancelled,
                "pending", pending,
                "approved", approved,
                "rejected", rejected,
                "cancelled", cancelled
        );
    }

    @Transactional
    public CustomerRepairRequestResponse reviewRequest(
            UUID requestId,
            ReviewCustomerRepairRequestDto dto,
            CustomUserDetails reviewer) {
        CustomerRepairRequest entity = requestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu sửa chữa: " + requestId));

        if (entity.getStatus() != CustomerRepairRequestStatus.PENDING) {
            throw new BusinessException("Yêu cầu này đã được xử lý trước đó");
        }

        UUID reviewerId = reviewer != null ? reviewer.getUserId() : null;
        String reviewerName = resolveReviewerName(reviewerId, reviewer != null ? reviewer.getUsername() : null);
        Instant now = Instant.now();

        entity.setReviewedBy(reviewerId);
        entity.setReviewedByName(reviewerName);
        entity.setReviewedAt(now);
        entity.setReviewNote(dto.reviewNote() != null && !dto.reviewNote().isBlank() ? dto.reviewNote().trim() : null);

        if (Boolean.TRUE.equals(dto.approved())) {
            String fullDescription = entity.getIssueDescription();
            if (entity.getReviewNote() != null) {
                fullDescription = fullDescription + "\n[Ghi chú tiếp nhận]: " + entity.getReviewNote();
            }

            CreateRepairDeviceRequest deviceReq = new CreateRepairDeviceRequest(
                    entity.getDeviceName(),
                    entity.getDeviceType(),
                    entity.getSerialNumber(),
                    false,
                    null,
                    fullDescription,
                    dto.assignedTo() != null ? dto.assignedTo().toString() : null
            );
            CreateRepairOrderRequest orderReq = new CreateRepairOrderRequest(
                    entity.getCustomerName(),
                    entity.getCustomerPhone(),
                    List.of(deviceReq),
                    entity.getCustomerId()
            );

            RepairOrderResponse createdOrder = repairService.create(orderReq, reviewerId);

            if (dto.assignedTo() != null) {
                Optional<UserEntity> assigneeOpt = userRepository.findByIdAndIsDeletedFalse(dto.assignedTo());
                boolean assignable = assigneeOpt
                        .map(u -> u.isActive() && (u.getRole() == UserRole.EMPLOYEE || u.getRole() == UserRole.TECHNICIAN))
                        .orElse(false);
                if (assignable) {
                    repairService.assign(
                            createdOrder.id(),
                            new AssignRequest(dto.assignedTo(), List.of(dto.assignedTo()), "Phân công từ yêu cầu " + entity.getRequestCode()),
                            reviewerId
                    );
                } else {
                    log.warn("Bỏ qua tự động phân công vì user {} không phải kỹ thuật viên/nhân viên đang hoạt động (đơn {})",
                            dto.assignedTo(), createdOrder.orderCode());
                }
            }

            // Gắn ảnh hiện trạng khách chụp vào đơn sửa chữa
            List<String> imageUrls = parseImages(entity.getImages());
            if (!imageUrls.isEmpty() && reviewerId != null) {
                for (String url : imageUrls) {
                    repairImageRepository.save(RepairImage.builder()
                            .orderId(createdOrder.id())
                            .imageUrl(url)
                            .mediaType(RepairMediaType.IMAGE)
                            .caption("Ảnh hiện trạng khách hàng gửi (" + entity.getRequestCode() + ")")
                            .uploadedBy(reviewerId)
                            .uploadedAt(now)
                            .build());
                    if (mediaLifecycleService != null) {
                        mediaLifecycleService.attachReferenceByUrl(
                                url,
                                com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType.REPAIR_IMAGE,
                                createdOrder.id().toString(),
                                null
                        );
                    }
                }
            }

            entity.setStatus(CustomerRepairRequestStatus.APPROVED);
            entity.setRejectionReason(null);
            entity.setLinkedOrderId(createdOrder.id());
            entity.setLinkedOrderCode(createdOrder.orderCode());

            CustomerRepairRequest saved = requestRepository.save(entity);
            notifyCustomerReviewed(saved, true);
            return toResponse(saved);
        }

        if (dto.rejectionReason() == null || dto.rejectionReason().isBlank()) {
            throw new BusinessException("Vui lòng nhập lý do từ chối yêu cầu sửa chữa");
        }
        entity.setStatus(CustomerRepairRequestStatus.REJECTED);
        entity.setRejectionReason(dto.rejectionReason().trim());

        CustomerRepairRequest saved = requestRepository.save(entity);
        notifyCustomerReviewed(saved, false);
        return toResponse(saved);
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private synchronized String generateRequestCode() {
        String today = LocalDate.now().format(DATE_FORMAT);
        String prefix = "RQ-" + today + "-";
        int seq = 1;
        String candidate = prefix + String.format("%03d", seq);
        while (requestRepository.existsByRequestCode(candidate)) {
            seq++;
            candidate = prefix + String.format("%03d", seq);
        }
        return candidate;
    }

    private String resolveReviewerName(UUID userId, String fallbackUsername) {
        if (userId != null) {
            Optional<UserEntity> userOpt = userRepository.findByIdAndIsDeletedFalse(userId);
            if (userOpt.isPresent() && userOpt.get().getFullName() != null && !userOpt.get().getFullName().isBlank()) {
                return userOpt.get().getFullName();
            }
        }
        return fallbackUsername != null && !fallbackUsername.isBlank() ? fallbackUsername : "Quản lý";
    }

    private List<String> parseImages(String raw) {
        if (raw == null || raw.isBlank()) return List.of();
        return Arrays.stream(raw.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .toList();
    }

    private void notifyManagersOfNewRequest(CustomerRepairRequest request) {
        if (notificationService == null) return;
        try {
            String urgentPrefix = "URGENT".equalsIgnoreCase(request.getPriority()) ? "[KHẨN] " : "";
            notificationService.sendToRoles(
                    MANAGER_ROLES,
                    NotificationType.CUSTOMER_REPAIR_REQUEST_CREATED,
                    urgentPrefix + "Khách gửi yêu cầu sửa chữa mới: " + request.getRequestCode(),
                    String.format("%s vừa gửi yêu cầu sửa %s. Vui lòng xem và duyệt tiếp nhận.",
                            request.getCustomerName(), request.getDeviceName()),
                    "CUSTOMER_REPAIR_REQUEST",
                    request.getId().toString(),
                    true
            );
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo yêu cầu sửa chữa {} tới quản lý: {}", request.getRequestCode(), ex.getMessage());
        }
    }

    private void notifyCustomerReviewed(CustomerRepairRequest request, boolean approved) {
        if (notificationService == null) return;
        try {
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(request.getCustomerId());
            String title = approved
                    ? "Yêu cầu sửa chữa " + request.getRequestCode() + " đã được tiếp nhận"
                    : "Yêu cầu sửa chữa " + request.getRequestCode() + " chưa được tiếp nhận";
            String body = approved
                    ? String.format("Thiết bị %s đã được duyệt tạo đơn sửa chữa %s. Bạn có thể theo dõi tiến độ ngay trên ứng dụng.",
                            request.getDeviceName(), request.getLinkedOrderCode())
                    : String.format("Yêu cầu sửa %s bị từ chối. Lý do: %s",
                            request.getDeviceName(), request.getRejectionReason());
            String refType = approved && request.getLinkedOrderId() != null ? "REPAIR_ORDER" : "CUSTOMER_REPAIR_REQUEST";
            String refId = approved && request.getLinkedOrderId() != null
                    ? request.getLinkedOrderId().toString()
                    : request.getId().toString();

            for (CustomerAccount account : accounts) {
                if (account.isActive()) {
                    notificationService.sendToUser(
                            account.getUserId(),
                            NotificationType.CUSTOMER_REPAIR_REQUEST_REVIEWED,
                            title,
                            body,
                            refType,
                            refId,
                            true
                    );
                }
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo kết quả duyệt yêu cầu {} cho khách: {}", request.getRequestCode(), ex.getMessage());
        }
    }

    private CustomerRepairRequestResponse toResponse(CustomerRepairRequest e) {
        return new CustomerRepairRequestResponse(
                e.getId(),
                e.getRequestCode(),
                e.getCustomerId(),
                e.getCustomerUserId(),
                e.getCustomerName(),
                e.getCustomerPhone(),
                e.getDeviceName(),
                e.getDeviceType(),
                e.getSerialNumber(),
                e.getIssueDescription(),
                parseImages(e.getImages()),
                e.getPriority(),
                "URGENT".equalsIgnoreCase(e.getPriority()),
                e.getStatus(),
                e.getStatus() != null ? e.getStatus().getLabel() : "",
                e.getReviewedBy(),
                e.getReviewedByName(),
                e.getReviewedAt(),
                e.getReviewNote(),
                e.getRejectionReason(),
                e.getLinkedOrderId(),
                e.getLinkedOrderCode(),
                e.getCreatedAt(),
                e.getUpdatedAt()
        );
    }
}
