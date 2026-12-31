package com.suachuabientan.system_internal.modules.servicecatalog.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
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
public class ServiceRequestService {

    private static final DateTimeFormatter DATE_FORMAT = DateTimeFormatter.ofPattern("yyyyMMdd");
    private static final List<UserRole> MANAGER_ROLES = List.of(
            UserRole.SUPER_ADMIN,
            UserRole.ADMIN,
            UserRole.MANAGER
    );

    private static final Map<ServiceRequestStatus, Set<ServiceRequestStatus>> ALLOWED_TRANSITIONS = Map.of(
            ServiceRequestStatus.PENDING, Set.of(
                    ServiceRequestStatus.CONFIRMED,
                    ServiceRequestStatus.IN_PROGRESS,
                    ServiceRequestStatus.REJECTED
            ),
            ServiceRequestStatus.CONFIRMED, Set.of(
                    ServiceRequestStatus.CONFIRMED,
                    ServiceRequestStatus.IN_PROGRESS,
                    ServiceRequestStatus.COMPLETED,
                    ServiceRequestStatus.REJECTED
            ),
            ServiceRequestStatus.IN_PROGRESS, Set.of(
                    ServiceRequestStatus.IN_PROGRESS,
                    ServiceRequestStatus.COMPLETED,
                    ServiceRequestStatus.REJECTED
            )
    );

    private final ServiceRequestRepository requestRepository;
    private final ServiceCatalogRepository serviceCatalogRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final CustomerRepository customerRepository;
    private final UserRepository userRepository;

    private NotificationService notificationService;

    @Autowired(required = false)
    public void setNotificationService(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    // ── Customer Portal APIs ──────────────────────────────────────────────────

    @Transactional
    public ServiceRequestResponse createRequest(UUID customerUserId, CreateServiceRequestDto dto) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng hoặc đã bị khóa", 403));

        Customer customer = customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng"));
        if (!customer.isActive()) {
            throw new BusinessException("Hồ sơ khách hàng đang tạm khóa, không thể gửi yêu cầu dịch vụ", 403);
        }

        String suppliedPhone = trimToNull(dto.contactPhone());
        String resolvedPhone = suppliedPhone != null
                ? suppliedPhone
                : (trimToNull(account.getPhone()) != null ? account.getPhone().trim() : trimToNull(customer.getPhone()));
        if (resolvedPhone == null) {
            throw new BusinessException("Vui lòng bổ sung số điện thoại liên hệ trước khi đặt dịch vụ", 400);
        }
        if (suppliedPhone != null) {
            if (trimToNull(account.getPhone()) == null) {
                account.setPhone(suppliedPhone);
                customerAccountRepository.save(account);
            }
            if (trimToNull(customer.getPhone()) == null) {
                customer.setPhone(suppliedPhone);
                customerRepository.save(customer);
            }
            userRepository.findByIdAndIsDeletedFalse(customerUserId).ifPresent(u -> {
                if (trimToNull(u.getPhone()) == null) {
                    u.setPhone(suppliedPhone);
                    userRepository.save(u);
                }
            });
        }

        ServiceCatalogItem catalogItem = resolveCatalogItem(dto.serviceCatalogId(), dto.serviceCode());
        UUID resolvedCatalogId = catalogItem != null ? catalogItem.getId() : dto.serviceCatalogId();
        String resolvedServiceCode = catalogItem != null ? catalogItem.getCode() : trimToNull(dto.serviceCode());
        String resolvedServiceTitle = catalogItem != null ? catalogItem.getTitle() : trimToNull(dto.serviceTitle());
        if (resolvedServiceTitle == null) {
            throw new BusinessException("Vui lòng chọn dịch vụ cần đặt", 400);
        }

        String normalizedPriority = "URGENT".equalsIgnoreCase(dto.priority()) ? "URGENT" : "NORMAL";

        ServiceRequest entity = ServiceRequest.builder()
                .requestCode(generateRequestCode())
                .customerId(customer.getId())
                .customerUserId(customerUserId)
                .customerName(customer.getCustomerName())
                .customerPhone(resolvedPhone)
                .serviceCatalogId(resolvedCatalogId)
                .serviceCode(resolvedServiceCode)
                .serviceTitle(resolvedServiceTitle)
                .equipmentScope(trimToNull(dto.equipmentScope()))
                .preferredSchedule(trimToNull(dto.preferredSchedule()))
                .serviceAddress(trimToNull(dto.serviceAddress()))
                .notes(dto.notes().trim())
                .priority(normalizedPriority)
                .status(ServiceRequestStatus.PENDING)
                .build();

        ServiceRequest saved = requestRepository.save(entity);
        notifyManagersOfNewRequest(saved);
        return toResponse(saved);
    }

    @Transactional(readOnly = true)
    public Page<ServiceRequestResponse> getMyRequests(UUID customerUserId, Pageable pageable) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng", 403));
        return requestRepository
                .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(account.getCustomerId(), pageable)
                .map(this::toResponse);
    }

    @Transactional
    public ServiceRequestResponse cancelMyRequest(UUID customerUserId, UUID requestId) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết hồ sơ khách hàng", 403));

        ServiceRequest entity = requestRepository
                .findByIdAndCustomerIdAndIsDeletedFalse(requestId, account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu dịch vụ: " + requestId));

        if (entity.getStatus() != ServiceRequestStatus.PENDING) {
            throw new BusinessException("Chỉ có thể hủy yêu cầu dịch vụ đang ở trạng thái Chờ tiếp nhận");
        }
        entity.setStatus(ServiceRequestStatus.CANCELLED);
        return toResponse(requestRepository.save(entity));
    }

    // ── Admin / Manager APIs ──────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public Page<ServiceRequestResponse> searchRequests(
            String keyword,
            ServiceRequestStatus status,
            String serviceCode,
            String priority,
            UUID customerId,
            Pageable pageable) {
        Specification<ServiceRequest> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.isFalse(root.get("isDeleted")));

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }
            if (serviceCode != null && !serviceCode.isBlank()) {
                predicates.add(cb.equal(cb.lower(cb.coalesce(root.get("serviceCode"), "")),
                        serviceCode.trim().toLowerCase(Locale.ROOT)));
            }
            if (priority != null && !priority.isBlank()) {
                predicates.add(cb.equal(cb.upper(root.get("priority")),
                        priority.trim().toUpperCase(Locale.ROOT)));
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
                        cb.like(cb.lower(root.get("serviceTitle")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("equipmentScope"), "")), pattern),
                        cb.like(cb.lower(cb.coalesce(root.get("serviceAddress"), "")), pattern),
                        cb.like(cb.lower(root.get("notes")), pattern)
                ));
            }
            query.orderBy(cb.desc(root.get("createdAt")));
            return cb.and(predicates.toArray(new Predicate[0]));
        };

        return requestRepository.findAll(spec, pageable).map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public ServiceRequestResponse getById(UUID requestId) {
        ServiceRequest entity = requestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu dịch vụ: " + requestId));
        return toResponse(entity);
    }

    @Transactional(readOnly = true)
    public Map<String, Long> getSummary() {
        long pending = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.PENDING);
        long confirmed = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.CONFIRMED);
        long inProgress = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.IN_PROGRESS);
        long completed = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.COMPLETED);
        long rejected = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.REJECTED);
        long cancelled = requestRepository.countByStatusAndIsDeletedFalse(ServiceRequestStatus.CANCELLED);
        long urgentPending = requestRepository.countByStatusAndPriorityIgnoreCaseAndIsDeletedFalse(
                ServiceRequestStatus.PENDING, "URGENT");

        Map<String, Long> summary = new LinkedHashMap<>();
        summary.put("total", pending + confirmed + inProgress + completed + rejected + cancelled);
        summary.put("pending", pending);
        summary.put("confirmed", confirmed);
        summary.put("inProgress", inProgress);
        summary.put("completed", completed);
        summary.put("rejected", rejected);
        summary.put("cancelled", cancelled);
        summary.put("urgentPending", urgentPending);
        return summary;
    }

    @Transactional
    public ServiceRequestResponse updateStatus(
            UUID requestId,
            UpdateServiceRequestStatusDto dto,
            CustomUserDetails actor) {
        ServiceRequest entity = requestRepository.findByIdAndIsDeletedFalse(requestId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy yêu cầu dịch vụ: " + requestId));

        ServiceRequestStatus currentStatus = entity.getStatus();
        ServiceRequestStatus targetStatus = dto.status();

        if (targetStatus == ServiceRequestStatus.CANCELLED) {
            throw new BusinessException("Quản trị viên không thể chuyển sang trạng thái Khách đã hủy; vui lòng chọn Từ chối", 400);
        }

        Set<ServiceRequestStatus> allowedNext = ALLOWED_TRANSITIONS.get(currentStatus);
        if (allowedNext == null || !allowedNext.contains(targetStatus)) {
            throw new BusinessException(
                    "Không thể chuyển trạng thái từ \"" + currentStatus.getLabel()
                            + "\" sang \"" + targetStatus.getLabel() + "\"",
                    400
            );
        }

        if (targetStatus == ServiceRequestStatus.REJECTED) {
            String reason = trimToNull(dto.rejectionReason());
            if (reason == null) {
                throw new BusinessException("Vui lòng nhập lý do từ chối yêu cầu dịch vụ", 400);
            }
            entity.setRejectionReason(reason);
        } else {
            entity.setRejectionReason(null);
        }

        if (dto.assignedTo() != null) {
            UserEntity assignee = userRepository.findByIdAndIsDeletedFalse(dto.assignedTo())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy nhân sự phụ trách: " + dto.assignedTo()));
            if (!assignee.isActive()
                    || assignee.getRole() == UserRole.CUSTOMER
                    || assignee.getRole() == UserRole.ATTENDANCE) {
                throw new BusinessException("Nhân sự được chọn không hợp lệ để phụ trách dịch vụ", 400);
            }
            entity.setAssignedTo(assignee.getId());
            entity.setAssignedToName(resolveDisplayName(assignee));
        }

        String schedule = trimToNull(dto.preferredSchedule());
        if (schedule != null) {
            entity.setPreferredSchedule(schedule);
        }

        if (dto.adminNote() != null) {
            entity.setAdminNote(trimToNull(dto.adminNote()));
        }

        UUID actorId = actor != null ? actor.getUserId() : null;
        String actorName = resolveActorName(actorId, actor != null ? actor.getUsername() : null);

        entity.setStatus(targetStatus);
        entity.setHandledBy(actorId);
        entity.setHandledByName(actorName);
        entity.setHandledAt(Instant.now());

        ServiceRequest saved = requestRepository.save(entity);
        notifyCustomerUpdated(saved);
        return toResponse(saved);
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private ServiceCatalogItem resolveCatalogItem(UUID catalogId, String serviceCode) {
        if (catalogId != null) {
            Optional<ServiceCatalogItem> byId = serviceCatalogRepository.findById(catalogId)
                    .filter(item -> !Boolean.TRUE.equals(item.getIsDeleted()));
            if (byId.isPresent()) {
                return byId.get();
            }
        }
        String code = trimToNull(serviceCode);
        if (code != null) {
            return serviceCatalogRepository.findByCodeIgnoreCase(code).orElse(null);
        }
        return null;
    }

    private synchronized String generateRequestCode() {
        String today = LocalDate.now().format(DATE_FORMAT);
        String prefix = "DV-" + today + "-";
        int seq = 1;
        String candidate = prefix + String.format("%03d", seq);
        while (requestRepository.existsByRequestCode(candidate)) {
            seq++;
            candidate = prefix + String.format("%03d", seq);
        }
        return candidate;
    }

    private String resolveActorName(UUID userId, String fallbackUsername) {
        if (userId != null) {
            Optional<UserEntity> userOpt = userRepository.findByIdAndIsDeletedFalse(userId);
            if (userOpt.isPresent()) {
                return resolveDisplayName(userOpt.get());
            }
        }
        return trimToNull(fallbackUsername) != null ? fallbackUsername.trim() : "Quản lý";
    }

    private String resolveDisplayName(UserEntity user) {
        if (trimToNull(user.getFullName()) != null) {
            return user.getFullName().trim();
        }
        return trimToNull(user.getUsername()) != null ? user.getUsername().trim() : "Nhân viên";
    }

    private String trimToNull(String value) {
        if (value == null) return null;
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private void notifyManagersOfNewRequest(ServiceRequest request) {
        if (notificationService == null) return;
        try {
            String urgentPrefix = "URGENT".equalsIgnoreCase(request.getPriority()) ? "[KHẨN] " : "";
            notificationService.sendToRoles(
                    MANAGER_ROLES,
                    NotificationType.SERVICE_REQUEST_CREATED,
                    urgentPrefix + "Khách đặt dịch vụ mới: " + request.getRequestCode(),
                    String.format("%s vừa đặt dịch vụ \"%s\". Vui lòng xử lý tại trang Quản lý dịch vụ.",
                            request.getCustomerName(), request.getServiceTitle()),
                    "SERVICE_REQUEST",
                    request.getId().toString(),
                    true
            );
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo yêu cầu dịch vụ {} tới quản lý: {}", request.getRequestCode(), ex.getMessage());
        }
    }

    private void notifyCustomerUpdated(ServiceRequest request) {
        if (notificationService == null) return;
        try {
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(request.getCustomerId());
            String title = "Cập nhật yêu cầu dịch vụ " + request.getRequestCode();
            String body = switch (request.getStatus()) {
                case CONFIRMED -> String.format(
                        "Yêu cầu dịch vụ \"%s\" đã được xác nhận lịch%s.",
                        request.getServiceTitle(),
                        request.getPreferredSchedule() != null ? " (" + request.getPreferredSchedule() + ")" : ""
                );
                case IN_PROGRESS -> String.format(
                        "Yêu cầu dịch vụ \"%s\" đang được đội ngũ kỹ thuật triển khai.",
                        request.getServiceTitle()
                );
                case COMPLETED -> String.format(
                        "Yêu cầu dịch vụ \"%s\" đã hoàn thành. Cảm ơn quý khách đã tin tưởng LikeNew.",
                        request.getServiceTitle()
                );
                case REJECTED -> String.format(
                        "Yêu cầu dịch vụ \"%s\" chưa thể tiếp nhận. Lý do: %s",
                        request.getServiceTitle(),
                        request.getRejectionReason()
                );
                default -> String.format(
                        "Trạng thái yêu cầu dịch vụ \"%s\": %s.",
                        request.getServiceTitle(),
                        request.getStatus().getLabel()
                );
            };

            for (CustomerAccount account : accounts) {
                if (account.isActive()) {
                    notificationService.sendToUser(
                            account.getUserId(),
                            NotificationType.SERVICE_REQUEST_UPDATED,
                            title,
                            body,
                            "SERVICE_REQUEST",
                            request.getId().toString(),
                            true
                    );
                }
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo cập nhật yêu cầu dịch vụ {} cho khách: {}", request.getRequestCode(), ex.getMessage());
        }
    }

    private ServiceRequestResponse toResponse(ServiceRequest e) {
        return new ServiceRequestResponse(
                e.getId(),
                e.getRequestCode(),
                e.getCustomerId(),
                e.getCustomerUserId(),
                e.getCustomerName(),
                e.getCustomerPhone(),
                e.getServiceCatalogId(),
                e.getServiceCode(),
                e.getServiceTitle(),
                e.getEquipmentScope(),
                e.getPreferredSchedule(),
                e.getServiceAddress(),
                e.getNotes(),
                e.getPriority(),
                "URGENT".equalsIgnoreCase(e.getPriority()),
                e.getStatus(),
                e.getStatus() != null ? e.getStatus().getLabel() : "",
                e.getAssignedTo(),
                e.getAssignedToName(),
                e.getHandledBy(),
                e.getHandledByName(),
                e.getHandledAt(),
                e.getAdminNote(),
                e.getRejectionReason(),
                e.getCreatedAt(),
                e.getUpdatedAt()
        );
    }
}
