package com.suachuabientan.system_internal.modules.repair.service;

import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerResponse;
import com.suachuabientan.system_internal.modules.customer.service.CustomerService;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.common.util.OrderCodeGenerator;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.repair.dto.request.AssignRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.CreateRepairDeviceRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.CreateRepairOrderRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.UpdateRepairOrderRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.ReorderRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.UpdateStatusRequest;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairDeviceResponse;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairOrderResponse;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairTimelineResponse;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline;
import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import java.util.Set;
import java.util.HashSet;
import java.util.Collections;

@Slf4j
@Service
@RequiredArgsConstructor
public class RepairService {
    private final RepairOrderRepository repairOrderRepository;
    private final RepairDeviceRepository repairDeviceRepository;
    private final RepairImageRepository repairImageRepository;
    private final RepairTimelineRepository repairTimelineRepository;
    private final UserRepository userRepository;
    private final OrderCodeGenerator orderCodeGenerator;
    private final NotificationService notificationService;
    private final RepairMediaStorageService repairMediaStorageService;
    private final CustomerService customerService;
    private MediaLifecycleService mediaLifecycleService;
    private RepairWorkflowService repairWorkflowService;
    private CustomerAccountRepository customerAccountRepository;

    @Autowired(required = false)
    public void setMediaLifecycleService(MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }

    @Autowired(required = false)
    public void setRepairWorkflowService(RepairWorkflowService repairWorkflowService) {
        this.repairWorkflowService = repairWorkflowService;
    }

    @Autowired(required = false)
    public void setCustomerAccountRepository(CustomerAccountRepository customerAccountRepository) {
        this.customerAccountRepository = customerAccountRepository;
    }

    // ── Tạo đơn ──────────────────────────────────────────────

    @Transactional
    public RepairOrderResponse create(CreateRepairOrderRequest request, UUID receivedByUserId) {
        CustomerResponse customer = request.customerId() == null ? null : customerService.requireActive(request.customerId());
        if (customer == null && (request.customerName() == null || request.customerName().isBlank())) {
            throw new BusinessException("Tên khách hàng không được để trống khi chưa chọn hồ sơ khách hàng");
        }
        String orderCode = orderCodeGenerator.generate();

        // Lấy thông tin thiết bị đầu tiên để điền vào các field backward-compat
        CreateRepairDeviceRequest firstDevice = request.devices().get(0);

        RepairWorkflowStep initialStep = repairWorkflowService != null
                ? repairWorkflowService.resolveStep(null, RepairStatus.PENDING)
                : null;

        RepairOrder order = RepairOrder.builder()
                .orderCode(orderCode)
                .deviceName(firstDevice.deviceName())
                .deviceType(firstDevice.deviceType())
                .serialNumber(firstDevice.serialNumber())
                .customerId(request.customerId())
                .customerName(customer == null ? request.customerName().strip() : customer.customerName())
                .customerPhone(customer == null ? request.customerPhone() : customer.phone())
                .description(firstDevice.description())
                .underWarranty(Boolean.TRUE.equals(firstDevice.underWarranty()))
                .status(RepairStatus.PENDING)
                .workflowStepId(initialStep != null ? initialStep.getId() : null)
                .priority(100)
                .receivedBy(receivedByUserId)
                .receivedAt(Instant.now())
                .build();

        RepairOrder saved = repairOrderRepository.save(order);

        // Lưu danh sách thiết bị
        List<RepairDevice> deviceEntities = request.devices().stream()
                .map(d -> buildDevice(d, saved))
                .toList();
        repairDeviceRepository.saveAll(deviceEntities);

        // Ghi timeline
        addTimeline(saved.getId(), "Tiếp nhận đơn",
                STR."Đơn \{orderCode} được tạo bởi \{getUserName(receivedByUserId)}",
                receivedByUserId,
                initialStep,
                RepairStatus.PENDING);

        log.info("Tạo đơn sửa chữa: orderCode={}, devices={}, by={}", orderCode, deviceEntities.size(), receivedByUserId);
        notifyNewRepairOrder(saved);
        return toResponse(saved);
    }

    // ── Danh sách & tìm kiếm ─────────────────────────────────

    @Transactional(readOnly = true)
    public Page<RepairOrderResponse> getAll(
            String keyword, RepairStatus status, UUID assignedTo, UUID customerId, Pageable pageable, CustomUserDetails userDetails) {
        return getAll(keyword, status, assignedTo, customerId, false, pageable, userDetails);
    }

    @Transactional(readOnly = true)
    public Page<RepairOrderResponse> getAll(
            String keyword, RepairStatus status, UUID assignedTo, UUID customerId, boolean unlinkedOnly,
            Pageable pageable, CustomUserDetails userDetails) {
        String staffIdStr = null;
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            staffIdStr = userDetails.getUserId().toString();
        }
        String statusStr = status != null ? status.name() : null;
        String assignedToStr = assignedTo != null ? assignedTo.toString() : null;
        return repairOrderRepository
                .searchOrders(keyword, statusStr, assignedToStr, staffIdStr,
                        customerId == null ? null : customerId.toString(), unlinkedOnly, pageable)
                .map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public RepairOrderResponse getById(UUID id, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(id);
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền truy cập đơn hàng này", 403);
            }
        }
        return toResponse(order);
    }

    // ── Phân công kỹ thuật viên ───────────────────────────────

    @Transactional
    public RepairOrderResponse assign(UUID orderId, AssignRequest request, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId);
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền phân công lại đơn hàng này", 403);
            }
        }
        return assignInternal(order, request, userDetails != null ? userDetails.getUserId() : null);
    }

    @Transactional
    public RepairOrderResponse assign(UUID orderId, AssignRequest request, UUID managerId) {
        RepairOrder order = findOrderById(orderId);
        return assignInternal(order, request, managerId);
    }

    private RepairOrderResponse assignInternal(RepairOrder order, AssignRequest request, UUID managerId) {
        // Lấy danh sách ID kỹ thuật viên cần phân công
        List<UUID> technicianIds = new ArrayList<>();
        if (request.technicianIds() != null) {
            technicianIds.addAll(request.technicianIds());
        }
        if (request.technicianId() != null && !technicianIds.contains(request.technicianId())) {
            technicianIds.add(request.technicianId());
        }

        // Lấy danh sách kỹ thuật viên đã được phân công trước đó để gửi thông báo chuyển đơn
        UUID previousAssignee = order.getAssignedTo();
        Set<UUID> previousAssignees = new HashSet<>();
        if (order.getAssignees() != null) {
            previousAssignees.addAll(order.getAssignees());
        }
        if (previousAssignee != null) {
            previousAssignees.add(previousAssignee);
        }

        // Cập nhật assignees
        if (order.getAssignees() == null) {
            order.setAssignees(new HashSet<>());
        }
        order.getAssignees().clear();

        String note;
        List<UserEntity> technicians = new ArrayList<>();
        if (technicianIds.isEmpty()) {
            order.setAssignedTo(null);
            note = "Hủy phân công người sửa chữa";
        } else {
            // Kiểm tra kỹ thuật viên hợp lệ
            for (UUID techId : technicianIds) {
                UserEntity technician = userRepository.findByIdAndIsDeletedFalse(techId)
                        .orElseThrow(() -> new ResourceNotFoundException(
                                STR."Không tìm thấy kỹ thuật viên: \{techId}"));
                if (technician.getRole() != UserRole.EMPLOYEE && technician.getRole() != UserRole.TECHNICIAN) {
                    throw new BusinessException(STR."Chỉ nhân viên hoặc kỹ thuật viên mới được phân công sửa chữa: \{technician.getFullName()}");
                }
                if (technician.getStatus() != UserStatus.ACTIVE) {
                    throw new BusinessException(STR."Nhân viên được phân công phải đang hoạt động: \{technician.getFullName()}");
                }
                technicians.add(technician);
            }

            order.getAssignees().addAll(technicianIds);
            order.setAssignedTo(technicianIds.get(0));

            List<String> names = technicians.stream().map(UserEntity::getFullName).toList();
            String namesJoined = String.join(", ", names);

            note = previousAssignee == null
                    ? STR."Phân công cho \{namesJoined}"
                    : STR."Thay đổi phân công sang \{namesJoined}";
        }

        if (request.note() != null) note += STR." — \{request.note()}";

        addTimeline(order.getId(), "Phân công kỹ thuật viên", note, managerId);
        log.info("Phân công đơn: orderId={}, technicians={}, by={}", order.getId(), technicianIds, managerId);

        RepairOrder saved = repairOrderRepository.save(order);

        // Đồng bộ người được phân công của đơn hàng với thiết bị
        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(saved.getId());
        if (!devices.isEmpty()) {
            for (RepairDevice d : devices) {
                d.setAssignedTo(saved.getAssignedTo());
            }
            repairDeviceRepository.saveAll(devices);
        }

        // Gửi thông báo cho nhân viên mới được phân công
        for (UserEntity technician : technicians) {
            notifyOrderAssigned(saved, technician);
        }

        // Gửi thông báo chuyển đơn cho những nhân viên bị xóa khỏi danh sách phân công
        Set<UUID> removedTechs = new HashSet<>(previousAssignees);
        removedTechs.removeAll(technicianIds);

        for (UUID techId : removedTechs) {
            notificationService.sendToUser(
                    techId,
                    NotificationType.ORDER_ASSIGNED,
                    "Chuyển đơn sửa chữa cho nhân viên khác",
                    STR."Đơn \{order.getOrderCode()} đã được chuyển giao cho nhân viên khác.",
                    "REPAIR_ORDER",
                    order.getId().toString(),
                    false);
        }

        return toResponse(saved);
    }

    // ── Cập nhật trạng thái ───────────────────────────────────

    @Transactional
    public RepairOrderResponse updateStatus(UUID orderId, UpdateStatusRequest request, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId);

        RepairWorkflowStep resolvedStep = null;
        if (repairWorkflowService != null) {
            if (request.workflowStepId() != null) {
                resolvedStep = repairWorkflowService.findRequiredActiveStep(request.workflowStepId());
            } else if (request.status() != null) {
                resolvedStep = repairWorkflowService.resolveStep(null, request.status());
            }
        }

        RepairStatus targetStatus = resolvedStep != null ? resolvedStep.getMappedStatus() : request.status();
        if (targetStatus == null) {
            throw new BusinessException("Vui lòng chọn trạng thái hoặc bước quy trình cần cập nhật", 400);
        }

        // Validate transition hợp lệ
        if (!order.canTransitionTo(targetStatus)) {
            String fromLabel = order.getStatus() != null ? order.getStatus().getLabel() : "Chưa xác định";
            String toLabel = targetStatus.getLabel();
            throw new BusinessException(
                    STR."Không thể chuyển từ \{fromLabel} sang \{toLabel}");
        }

        UUID userId = userDetails != null ? userDetails.getUserId() : null;
        boolean isManager = userDetails != null && userDetails.isManagerOrAbove();
        boolean isReceiver = userId != null && userId.equals(order.getReceivedBy());
        boolean isAssignee = userId != null && (userId.equals(order.getAssignedTo()) || (order.getAssignees() != null && order.getAssignees().contains(userId)));

        // Kiểm tra quyền: nhân viên phải có quyền quản lý, được phân công, hoặc là người/máy nhận đơn
        if (!isManager && !isReceiver && !isAssignee) {
            throw new BusinessException("Bạn không có quyền cập nhật trạng thái đơn hàng này", 403);
        }

        // Kiểm tra quyền: kỹ thuật viên được phân công, máy/người nhận đơn, hoặc quản lý có thể cập nhật CHECKING/IN_PROGRESS/COMPLETED
        if ((targetStatus == RepairStatus.CHECKING
                || targetStatus == RepairStatus.IN_PROGRESS
                || targetStatus == RepairStatus.COMPLETED)
                && !isManager && !isAssignee && !isReceiver) {
            throw new BusinessException("Chỉ kỹ thuật viên được phân công hoặc người/máy nhận đơn mới có thể cập nhật trạng thái này");
        }

        // Kiểm tra quyền hủy: ADMIN, SUPER_ADMIN, user có quyền REPAIR_CANCEL
        if (targetStatus == RepairStatus.CANCELLED) {
            boolean canCancel = userDetails != null && userDetails.hasPermission("REPAIR_CANCEL");
            if (!canCancel) {
                throw new BusinessException("Chỉ quản trị viên, người có quyền quản lý đơn hoặc người/máy nhận đơn mới có quyền hủy đơn hàng", 403);
            }
        }

        RepairStatus oldStatus = order.getStatus();
        order.setStatus(targetStatus);
        if (resolvedStep != null) {
            order.setWorkflowStepId(resolvedStep.getId());
        }

        // Đồng bộ trạng thái thiết bị của đơn hàng
        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(order.getId());
        if (!devices.isEmpty()) {
            for (RepairDevice d : devices) {
                d.setStatus(targetStatus);
            }
            repairDeviceRepository.saveAll(devices);
        }

        // Cập nhật mốc thời gian tương ứng
        switch (targetStatus) {
            case IN_PROGRESS -> {
                if (order.getStartedAt() == null) order.setStartedAt(Instant.now());
            }
            case COMPLETED -> order.setCompletedAt(Instant.now());
            case DELIVERED -> order.setDeliveredAt(Instant.now());
            default -> {
            }
        }

        repairOrderRepository.save(order);

        String action = resolvedStep != null ? resolvedStep.getName() : getStatusAction(targetStatus);
        RepairTimeline savedTimeline = addTimeline(orderId, action, request.note(), userId, resolvedStep, targetStatus);

        // Gắn các ảnh trạng thái cập nhật vào timeline & bước quy trình
        if (request.mediaIds() != null && !request.mediaIds().isEmpty()) {
            final RepairWorkflowStep finalStep = resolvedStep;
            final String defaultCaption = finalStep != null ? finalStep.getName() : targetStatus.getLabel();
            for (UUID mediaId : request.mediaIds()) {
                if (mediaId == null) continue;
                repairImageRepository.findById(mediaId).ifPresent(img -> {
                    if (!Boolean.TRUE.equals(img.getIsDeleted()) && orderId.equals(img.getOrderId())) {
                        if (savedTimeline != null) {
                            img.setTimelineId(savedTimeline.getId());
                        }
                        if (finalStep != null) {
                            img.setWorkflowStepId(finalStep.getId());
                        }
                        if (img.getCaption() == null || img.getCaption().isBlank()) {
                            img.setCaption(defaultCaption);
                        }
                        repairImageRepository.save(img);
                    }
                });
            }
        }

        log.info("Cập nhật trạng thái: orderId={}, {} → {} (step={}), mediaCount={}, by={}",
                orderId, oldStatus, targetStatus,
                resolvedStep != null ? resolvedStep.getName() : "-",
                request.mediaIds() != null ? request.mediaIds().size() : 0,
                userId);

        notifyStatusChanged(order, oldStatus, resolvedStep);
        return toResponse(order);
    }

    // ── Sắp xếp ưu tiên (kéo thả) ────────────────────────────

    @Transactional
    public void reorder(ReorderRequest request, UUID managerId) {
        request.items().forEach(item -> {
            repairOrderRepository.updatePriority(item.orderId(), item.priority());
            repairOrderRepository.findByIdAndIsDeletedFalse(item.orderId())
                    .filter(order -> order.getAssignedTo() != null)
                    .ifPresent(order -> notifyPriorityChanged(order, item.priority()));
        });

        log.info("Cập nhật priority {} đơn bởi managerId={}", request.items().size(), managerId);
        addTimeline(
                request.items().get(0).orderId(),
                "Thay đổi ưu tiên",
                STR."Manager sắp xếp lại thứ tự \{request.items().size()} đơn",
                managerId);
    }

    @Transactional
    public void reorder(ReorderRequest request, CustomUserDetails userDetails) {
        request.items().forEach(item -> getById(item.orderId(), userDetails));
        reorder(request, userDetails.getUserId());
    }

    // ── Timeline ──────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<RepairTimelineResponse> getTimeline(UUID orderId, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId); // Validate tồn tại
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền truy cập lịch sử đơn hàng này", 403);
            }
        }
        java.util.Map<UUID, List<RepairOrderResponse.ImageInfo>> mediaByTimelineId = loadTimelineMediaMap(orderId);
        return repairTimelineRepository.findByOrderIdOrderByCreatedAtDesc(orderId)
                .stream()
                .map(tl -> toTimelineResponse(tl, mediaByTimelineId.getOrDefault(tl.getId(), List.of())))
                .toList();
    }

    @Transactional
    public RepairOrderResponse.ImageInfo uploadStatusMedia(
            UUID orderId, MultipartFile file, String caption, CustomUserDetails userDetails) {
        return uploadStatusMedia(orderId, file, null, caption, userDetails);
    }

    @Transactional
    public RepairOrderResponse.ImageInfo uploadStatusMedia(
            UUID orderId,
            MultipartFile file,
            RepairMediaType requestedType,
            String caption,
            CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId);
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) &&
                    (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền tải ảnh hoặc video trạng thái cho đơn hàng này", 403);
            }
        }
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Vui lòng chọn tệp ảnh hoặc video hợp lệ", 400);
        }
        UUID uploadedBy = userDetails != null ? userDetails.getUserId() : null;
        RepairMediaType resolvedType = repairMediaStorageService.resolveStatusMediaType(file, requestedType);
        RepairMediaStorageService.StoredMedia storedMedia = repairMediaStorageService.store(file, resolvedType);

        RepairImage media = RepairImage.builder()
                .orderId(orderId)
                .imageUrl(storedMedia.publicUrl())
                .mediaType(resolvedType)
                .caption(caption != null && !caption.isBlank() ? caption.strip() : null)
                .uploadedBy(uploadedBy)
                .uploadedAt(Instant.now())
                .build();

        RepairImage saved = repairImageRepository.save(media);
        if (mediaLifecycleService != null) {
            mediaLifecycleService.attachReferenceByUrl(
                    saved.getImageUrl(),
                    MediaReferenceType.REPAIR_IMAGE,
                    saved.getId().toString());
        }

        return toImageInfo(saved);
    }

    // ── Ảnh đính kèm ─────────────────────────────────────────

    @Transactional
    public RepairOrderResponse.ImageInfo addImage(
            UUID orderId, String imageUrl, String caption, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId); // Validate tồn tại
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền thêm hình ảnh vào đơn hàng này", 403);
            }
        }
        UUID uploadedBy = userDetails != null ? userDetails.getUserId() : null;

        RepairImage image = RepairImage.builder()
                .orderId(orderId)
                .imageUrl(imageUrl)
                .mediaType(RepairMediaType.IMAGE)
                .caption(caption)
                .uploadedBy(uploadedBy)
                .uploadedAt(Instant.now())
                .build();

        RepairImage saved = repairImageRepository.save(image);
        if (mediaLifecycleService != null) {
            mediaLifecycleService.attachReferenceByUrl(
                    saved.getImageUrl(),
                    MediaReferenceType.REPAIR_IMAGE,
                    saved.getId().toString());
        }
        addTimeline(orderId, "Upload ảnh",
                caption != null ? caption : "Đính kèm ảnh mới", uploadedBy);

        return new RepairOrderResponse.ImageInfo(
                saved.getId(), saved.getImageUrl(), saved.getMediaType().name(), saved.getCaption(), saved.getUploadedAt());
    }

    @Transactional
    public RepairOrderResponse.ImageInfo addMedia(
            UUID orderId, MultipartFile file, RepairMediaType mediaType, String caption, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(orderId);
        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền tải phương tiện lên đơn hàng này", 403);
            }
        }
        UUID uploadedBy = userDetails != null ? userDetails.getUserId() : null;
        RepairMediaStorageService.StoredMedia storedMedia = repairMediaStorageService.store(file, mediaType);

        RepairImage media = RepairImage.builder()
                .orderId(orderId)
                .imageUrl(storedMedia.publicUrl())
                .mediaType(mediaType)
                .caption(caption)
                .uploadedBy(uploadedBy)
                .uploadedAt(Instant.now())
                .build();

        RepairImage saved = repairImageRepository.save(media);
        if (mediaLifecycleService != null) {
            mediaLifecycleService.attachReferenceByUrl(
                    saved.getImageUrl(),
                    MediaReferenceType.REPAIR_IMAGE,
                    saved.getId().toString());
        }
        String action = mediaType == RepairMediaType.VIDEO ? "Upload video" : mediaType == RepairMediaType.DOCUMENT ? "Upload tài liệu" : "Upload ảnh";
        addTimeline(orderId, action, caption != null ? caption : storedMedia.originalFileName(), uploadedBy);

        return new RepairOrderResponse.ImageInfo(
                saved.getId(), saved.getImageUrl(), saved.getMediaType().name(), saved.getCaption(), saved.getUploadedAt());
    }

    @Transactional
    public void deleteMedia(UUID mediaId, CustomUserDetails userDetails) {
        RepairImage image = repairImageRepository.findById(mediaId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy tệp đính kèm: " + mediaId));
        
        RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(image.getOrderId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa tương ứng"));

        UUID userId = userDetails.getUserId();
        if (!userDetails.isManagerOrAbove()
                && !userId.equals(image.getUploadedBy())
                && !userId.equals(order.getAssignedTo())
                && (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
            throw new BusinessException("Bạn không có quyền xóa tệp đính kèm này", 403);
        }

        image.softDelete(userId);
        repairImageRepository.save(image);
        if (mediaLifecycleService != null) {
            mediaLifecycleService.releaseReferenceByUrl(
                    image.getImageUrl(),
                    MediaReferenceType.REPAIR_IMAGE,
                    image.getId().toString());
        }
        
        String mediaLabel = image.getMediaType() == RepairMediaType.VIDEO ? "video" : image.getMediaType() == RepairMediaType.DOCUMENT ? "tài liệu" : "ảnh";
        addTimeline(order.getId(), STR."Xóa \{mediaLabel}", image.getCaption(), userId);
    }

    // ── Huỷ đơn ──────────────────────────────────────────────

    @Transactional
    public RepairOrderResponse cancel(UUID orderId, String reason, UUID userId) {
        RepairOrder order = findOrderById(orderId);

        if (!order.canTransitionTo(RepairStatus.CANCELLED)) {
            throw new BusinessException(
                    STR."Không thể huỷ đơn ở trạng thái: \{order.getStatus().name()}");
        }

        RepairStatus oldStatus = order.getStatus();
        RepairWorkflowStep cancelStep = repairWorkflowService != null
                ? repairWorkflowService.resolveStep(null, RepairStatus.CANCELLED)
                : null;

        order.setStatus(RepairStatus.CANCELLED);
        if (cancelStep != null) {
            order.setWorkflowStepId(cancelStep.getId());
        }
        
        // Đồng bộ trạng thái thiết bị của đơn hàng
        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(order.getId());
        if (!devices.isEmpty()) {
            for (RepairDevice d : devices) {
                d.setStatus(RepairStatus.CANCELLED);
            }
            repairDeviceRepository.saveAll(devices);
        }

        repairOrderRepository.save(order);
        String action = cancelStep != null ? cancelStep.getName() : "Huỷ đơn";
        addTimeline(orderId, action, reason, userId, cancelStep, RepairStatus.CANCELLED);

        log.info("Huỷ đơn: orderId={}, reason={}, by={}", orderId, reason, userId);
        notifyStatusChanged(order, oldStatus, cancelStep);
        return toResponse(order);
    }
    // ── Helpers ───────────────────────────────────────────────

    private java.util.Map<UUID, List<RepairOrderResponse.ImageInfo>> loadTimelineMediaMap(UUID orderId) {
        List<RepairImage> statusImages = repairImageRepository
                .findByOrderIdAndTimelineIdIsNotNullAndIsDeletedFalseOrderByUploadedAtAsc(orderId);
        if (statusImages == null || statusImages.isEmpty()) {
            return java.util.Collections.emptyMap();
        }
        java.util.Set<String> softDeletedUrls = mediaLifecycleService != null
                ? mediaLifecycleService.findSoftDeletedUrls(statusImages.stream().map(RepairImage::getImageUrl).toList())
                : java.util.Set.of();
        java.util.Map<UUID, List<RepairOrderResponse.ImageInfo>> map = new java.util.HashMap<>();
        for (RepairImage img : statusImages) {
            if (img.getTimelineId() == null) continue;
            if (img.getImageUrl() != null && softDeletedUrls.contains(img.getImageUrl().trim())) continue;
            map.computeIfAbsent(img.getTimelineId(), k -> new ArrayList<>()).add(toImageInfo(img));
        }
        return map;
    }

    private RepairOrderResponse.ImageInfo toImageInfo(RepairImage img) {
        return new RepairOrderResponse.ImageInfo(
                img.getId(),
                img.getImageUrl(),
                img.getMediaType() != null ? img.getMediaType().name() : RepairMediaType.IMAGE.name(),
                img.getCaption(),
                img.getUploadedAt(),
                img.getTimelineId(),
                img.getWorkflowStepId()
        );
    }

    private RepairTimelineResponse toTimelineResponse(
            RepairTimeline tl, List<RepairOrderResponse.ImageInfo> attachedMedia) {
        RepairTimelineResponse.PerformerInfo performer = tl.getPerformedBy() != null
                ? userRepository.findByIdAndIsDeletedFalse(tl.getPerformedBy())
                        .map(u -> new RepairTimelineResponse.PerformerInfo(
                                u.getId(), u.getFullName(), u.getEmployeeCode(), u.getAvatarUrl()))
                        .orElse(null)
                : null;

        String statusField = tl.getStatusCode() != null ? tl.getStatusCode() : tl.getAction();
        return new RepairTimelineResponse(
                tl.getId(),
                tl.getAction(),
                tl.getNote(),
                tl.getCreatedAt(),
                performer,
                statusField,
                performer != null ? performer.fullName() : "Hệ thống",
                tl.getCreatedAt(),
                tl.getWorkflowStepId(),
                tl.getWorkflowStepKey(),
                tl.getWorkflowStepName(),
                tl.getStatusCode(),
                attachedMedia != null ? attachedMedia : List.of()
        );
    }

    private String getStatusAction(RepairStatus status) {
        if (status == null) return "Cập nhật trạng thái";
        return switch (status) {
            case PENDING -> "Chưa kiểm tra";
            case WAITING_FOR_CHECK -> "Chờ kiểm tra";
            case CHECKING -> "Đang kiểm tra";
            case CHECKED -> "Đã kiểm tra";
            case IN_PROGRESS -> "Đang sửa";
            case COMPLETED -> "Hoàn thành";
            case DELIVERED -> "Có thể hoàn thành";
            case CANCELLED -> "Đã hủy";
            case RETURNED -> "Đã trả hàng";
        };
    }

    private RepairOrder findOrderById(UUID id) {
        return repairOrderRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn sửa chữa: " + id));
    }

    private String getUserName(UUID userId) {
        if (userId == null) return "Hệ thống";
        return userRepository.findByIdAndIsDeletedFalse(userId)
                .map(UserEntity::getFullName)
                .orElse("Không xác định");
    }

    private RepairOrderResponse toResponse(RepairOrder order) {
        List<RepairImage> rawImages = repairImageRepository
                .findByOrderIdAndIsDeletedFalseOrderByUploadedAtAsc(order.getId());
        java.util.Set<String> softDeletedUrls = (mediaLifecycleService != null && !rawImages.isEmpty())
                ? mediaLifecycleService.findSoftDeletedUrls(rawImages.stream().map(RepairImage::getImageUrl).toList())
                : java.util.Set.of();
        List<RepairOrderResponse.ImageInfo> images = rawImages.stream()
                .filter(img -> img.getImageUrl() == null || !softDeletedUrls.contains(img.getImageUrl().trim()))
                .map(this::toImageInfo)
                .toList();

        List<RepairOrderResponse.UserSummary> assigneesList = java.util.Collections.emptyList();
        if (order.getAssignees() != null && !order.getAssignees().isEmpty()) {
            assigneesList = order.getAssignees().stream()
                    .map(this::toUserSummary)
                    .filter(Objects::nonNull)
                    .toList();
        }

        // Map danh sách thiết bị
        List<RepairDeviceResponse> deviceResponses = repairDeviceRepository
                .findByOrderIdOrderByCreatedAtAsc(order.getId())
                .stream()
                .map(d -> new RepairDeviceResponse(
                        d.getId(),
                        d.getDeviceName(),
                        d.getDeviceType(),
                        d.getSerialNumber(),
                        d.getUnderWarranty(),
                        d.getWarrantyExpiry(),
                        d.getDescription(),
                        d.getStatus().name(),
                        toUserSummary(d.getAssignedTo()),
                        d.getCreatedAt()))
                .toList();

        List<RepairTimeline> timeline = repairTimelineRepository.findByOrderIdOrderByCreatedAtDesc(order.getId());
        String latestNote = "";
        for (RepairTimeline tl : timeline) {
            if (tl.getNote() != null && !tl.getNote().isBlank()) {
                String rawNote = tl.getNote();
                String action = tl.getAction();
                if (rawNote.contains(" — ")) {
                    latestNote = rawNote.substring(rawNote.lastIndexOf(" — ") + 3).trim();
                    break;
                } else if (!"Chỉnh sửa thông tin".equals(action) && 
                           !"Phân công kỹ thuật viên".equals(action) && 
                           !"Xóa đơn hàng".equals(action) &&
                           !"Tiếp nhận đơn".equals(action) &&
                           !"Thay đổi ưu tiên".equals(action) &&
                           !"Upload ảnh".equals(action) &&
                           !"Upload anh".equals(action) &&
                           !"Upload video".equals(action) &&
                           !"Xóa ảnh".equals(action) &&
                           !"Xóa video".equals(action)) {
                    latestNote = rawNote;
                    break;
                }
            }
        }

        RepairWorkflowStep step = repairWorkflowService != null
                ? repairWorkflowService.resolveStep(order.getWorkflowStepId(), order.getStatus())
                : null;

        return new RepairOrderResponse(
                order.getId(),
                order.getOrderCode(),
                order.getDeviceName(),
                order.getDeviceType(),
                order.getSerialNumber(),
                order.getCustomerName(),
                order.getCustomerPhone(),
                order.getDescription(),
                order.getStatus().name(),
                order.getPriority(),
                toUserSummary(order.getReceivedBy()),
                toUserSummary(order.getAssignedTo()),
                assigneesList,
                order.getReceivedAt(),
                order.getEstimatedDone(),
                order.getStartedAt(),
                order.getCompletedAt(),
                order.getDeliveredAt(),
                order.getUnderWarranty(),
                images,
                order.getCreatedAt(),
                deviceResponses,
                latestNote,
                order.getCustomerId(),
                step != null ? step.getId() : order.getWorkflowStepId(),
                step != null ? step.getStepKey() : null,
                step != null ? step.getName() : (order.getStatus() != null ? order.getStatus().getLabel() : null),
                step != null ? step.getColor() : null,
                step != null && step.getStepType() != null ? step.getStepType().name() : null,
                order.getMediaCleanedAt()
        );
    }

    private RepairOrderResponse.UserSummary toUserSummary(UUID userId) {
        if (userId == null) return null;
        return userRepository.findByIdAndIsDeletedFalse(userId)
                .map(u -> new RepairOrderResponse.UserSummary(
                        u.getId(), u.getFullName(), u.getEmployeeCode(), u.getAvatarUrl()))
                .orElse(null);
    }

    private RepairTimeline addTimeline(UUID orderId, String action, String note, UUID performedBy) {
        return addTimeline(orderId, action, note, performedBy, null, null);
    }

    private RepairTimeline addTimeline(
            UUID orderId,
            String action,
            String note,
            UUID performedBy,
            RepairWorkflowStep step,
            RepairStatus status) {
        RepairTimeline entity = RepairTimeline.builder()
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
                .build();
        return repairTimelineRepository.save(entity);
    }

    private void notifyNewRepairOrder(RepairOrder order) {
        notificationService.sendToRoles(
                managerRoles(),
                NotificationType.NEW_REPAIR_ORDER,
                "Đơn sửa chữa mới",
                STR."Đơn \{order.getOrderCode()} của khách \{order.getCustomerName()} đang chờ phân công.",
                "REPAIR_ORDER",
                order.getId().toString(),
                true);
    }

    private void notifyOrderAssigned(RepairOrder order, UserEntity technician) {
        notificationService.sendToUser(
                technician.getId(),
                NotificationType.ORDER_ASSIGNED,
                "Bạn được phân công đơn mới",
                STR."Đơn \{order.getOrderCode()} - \{order.getDeviceName()} đã được phân công cho bạn.",
                "REPAIR_ORDER",
                order.getId().toString(),
                true);
    }

    private void notifyStatusChanged(RepairOrder order, RepairStatus oldStatus, RepairWorkflowStep resolvedStep) {
        String newStatusLabel = resolvedStep != null
                ? resolvedStep.getName()
                : (order.getStatus() != null ? order.getStatus().getLabel() : "Chưa xác định");
        String oldStatusLabel = oldStatus != null ? oldStatus.getLabel() : "Chưa xác định";

        if (order.getStatus() == RepairStatus.COMPLETED && order.getReceivedBy() != null) {
            notificationService.sendToUser(
                    order.getReceivedBy(),
                    NotificationType.ORDER_COMPLETED,
                    "Đơn sửa chữa đã hoàn thành",
                    STR."Đơn \{order.getOrderCode()} đã chuyển sang trạng thái \{newStatusLabel}.",
                    "REPAIR_ORDER",
                    order.getId().toString(),
                    true);
        } else if (order.getAssignees() != null && !Objects.equals(oldStatus, order.getStatus())) {
            for (UUID techId : order.getAssignees()) {
                notificationService.sendToUser(
                        techId,
                        NotificationType.ORDER_STATUS_CHANGED,
                        "Trạng thái đơn đã thay đổi",
                        STR."Đơn \{order.getOrderCode()} chuyển từ \{oldStatusLabel} sang \{newStatusLabel}.",
                        "REPAIR_ORDER",
                        order.getId().toString(),
                        false);
            }
        }

        // Gửi thông báo tiến độ tới tài khoản khách hàng liên kết
        if (customerAccountRepository != null && order.getCustomerId() != null) {
            try {
                List<CustomerAccount> accounts = customerAccountRepository
                        .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(order.getCustomerId());
                for (CustomerAccount acc : accounts) {
                    if (acc.isActive()) {
                        notificationService.sendToUser(
                                acc.getUserId(),
                                NotificationType.CUSTOMER_ORDER_UPDATED,
                                "Cập nhật trạng thái đơn " + order.getOrderCode(),
                                "Đơn " + order.getOrderCode() + " đã chuyển sang bước: " + newStatusLabel + ".",
                                "REPAIR_ORDER",
                                order.getId().toString(),
                                true);
                    }
                }
            } catch (Exception ex) {
                log.warn("Không thể gửi thông báo cập nhật trạng thái đơn {} cho khách hàng: {}", order.getOrderCode(), ex.getMessage());
            }
        }
    }

    private void notifyPriorityChanged(RepairOrder order, Integer priority) {
        if (order.getAssignees() != null) {
            for (UUID techId : order.getAssignees()) {
                notificationService.sendToUser(
                        techId,
                        NotificationType.ORDER_PRIORITY_CHANGED,
                        "Ưu tiên đơn đã thay đổi",
                        STR."Đơn \{order.getOrderCode()} được cập nhật mức ưu tiên \{priority}.",
                        "REPAIR_ORDER",
                        order.getId().toString(),
                        false);
            }
        }
    }

    @Transactional
    public RepairOrderResponse update(UUID id, UpdateRepairOrderRequest request, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(id);

        if (userDetails != null && !userDetails.hasPermission("REPAIR_ASSIGN")
                && request.devices() != null && request.devices().size() > 1) {
            var existingDevices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(id);
            // The first device inherits the order assignee below; subsequent devices
            // must not change assignment through the general edit endpoint.
            for (int index = 1; index < request.devices().size(); index++) {
                String requested = request.devices().get(index).assignedToId();
                requested = requested == null || requested.isBlank() ? null : requested.strip();
                UUID existing = index < existingDevices.size() ? existingDevices.get(index).getAssignedTo() : null;
                if (!java.util.Objects.equals(requested, existing == null ? null : existing.toString())) {
                    throw new BusinessException("REPAIR_ASSIGN required", 403);
                }
            }
        }

        if (userDetails != null && !userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo()) && 
                (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền chỉnh sửa thông tin đơn hàng này", 403);
            }
        }

        // Cập nhật thông tin khách hàng
        if (order.getCustomerId() == null) {
            order.setCustomerName(request.customerName());
            order.setCustomerPhone(request.customerPhone());
        }

        // Cập nhật backward-compat fields từ thiết bị đầu tiên
        if (request.devices() != null && !request.devices().isEmpty()) {
            CreateRepairDeviceRequest first = request.devices().get(0);
            order.setDeviceName(first.deviceName());
            order.setDeviceType(first.deviceType());
            order.setSerialNumber(first.serialNumber());
            order.setDescription(first.description());
            order.setUnderWarranty(Boolean.TRUE.equals(first.underWarranty()));
        }

        RepairOrder saved = repairOrderRepository.save(order);

        // Xóa devices cũ và tạo lại
        if (request.devices() != null && !request.devices().isEmpty()) {
            repairDeviceRepository.deleteByOrderId(saved.getId());
            List<RepairDevice> newDevices = request.devices().stream()
                    .map(d -> buildDevice(d, saved))
                    .toList();
            if (!newDevices.isEmpty()) {
                newDevices.get(0).setAssignedTo(saved.getAssignedTo());
            }
            repairDeviceRepository.saveAll(newDevices);
        }

        UUID performerId = userDetails != null ? userDetails.getUserId() : null;
        String timelineNote = STR."Thông tin đơn \{order.getOrderCode()} đã được chỉnh sửa bởi \{getUserName(performerId)}";
        if (request.note() != null) {
            timelineNote += STR." — \{request.note()}";
        }
        addTimeline(order.getId(), "Chỉnh sửa thông tin", timelineNote, performerId);

        log.info("Chỉnh sửa thông tin đơn: id={}, by={}", id, performerId);
        return toResponse(saved);
    }

    @Transactional
    public RepairOrderResponse linkCustomer(UUID id, UUID customerId, String reason, CustomUserDetails userDetails) {
        if (userDetails == null || (!userDetails.hasPermission("CUSTOMER_ASSIGN") && !userDetails.hasPermission("CUSTOMER_TRANSFER"))) {
            throw new BusinessException("Bạn không có quyền gán khách hàng cho đơn", 403);
        }
        if (customerId == null || reason == null || reason.isBlank()) {
            throw new BusinessException("Phải chọn khách hàng và nhập lý do gán hồ sơ");
        }
        RepairOrder order = findOrderById(id);
        if (!userDetails.hasPermission(order.getCustomerId() == null ? "CUSTOMER_ASSIGN" : "CUSTOMER_TRANSFER")) {
            throw new BusinessException("Bạn không có quyền thực hiện thao tác gán/chuyển khách hàng này", 403);
        }
        if (!userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo())
                    && (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền chỉnh sửa đơn hàng này", 403);
            }
        }
        CustomerResponse customer = customerService.requireActive(customerId);
        UUID previousCustomerId = order.getCustomerId();
        String previousCustomerName = order.getCustomerName();
        if (Objects.equals(previousCustomerId, customerId)) return toResponse(order);
        order.setCustomerId(customerId);
        order.setCustomerName(customer.customerName());
        order.setCustomerPhone(customer.phone());
        repairOrderRepository.save(order);
        addTimeline(id, "Gán khách hàng", "Khách hàng: " + previousCustomerName + " (" + previousCustomerId
                + ") -> " + customer.customerName() + " (" + customerId + ")"
                + ". Lý do: " + reason.strip(), userDetails.getUserId());
        return toResponse(order);
    }

    @Transactional
    public void delete(UUID id, CustomUserDetails userDetails) {
        RepairOrder order = findOrderById(id);

        if (userDetails == null || !userDetails.hasPermission("REPAIR_DELETE")) {
            throw new BusinessException("Chỉ quản lý mới có quyền xóa đơn hàng", 403);
        }
        if (!userDetails.isManagerOrAbove()) {
            UUID userId = userDetails.getUserId();
            if (!userId.equals(order.getReceivedBy()) && !userId.equals(order.getAssignedTo())
                    && (order.getAssignees() == null || !order.getAssignees().contains(userId))) {
                throw new BusinessException("Bạn không có quyền xóa đơn hàng này", 403);
            }
        }

        UUID performerId = userDetails != null ? userDetails.getUserId() : null;
        order.softDelete(performerId);
        repairOrderRepository.save(order);

        // Ghi timeline
        addTimeline(order.getId(), "Xóa đơn hàng",
                STR."Đơn \{order.getOrderCode()} đã bị xóa bởi \{getUserName(performerId)}",
                performerId);
        log.info("Xóa đơn sửa chữa: id={}, by={}", id, performerId);
    }

    private List<UserRole> managerRoles() {
        return List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER);
    }

    /** Xây dựng RepairDevice entity từ DTO request */
    private RepairDevice buildDevice(CreateRepairDeviceRequest d, RepairOrder order) {
        UUID assignedToId = null;
        if (d.assignedToId() != null && !d.assignedToId().isBlank()) {
            try { assignedToId = UUID.fromString(d.assignedToId()); } catch (Exception ignored) {}
        }
        return RepairDevice.builder()
                .order(order)
                .deviceName(d.deviceName())
                .deviceType(d.deviceType())
                .serialNumber(d.serialNumber())
                .underWarranty(Boolean.TRUE.equals(d.underWarranty()))
                .warrantyExpiry(d.warrantyExpiry())
                .description(d.description())
                .status(RepairStatus.PENDING)
                .assignedTo(assignedToId)
                .priority(100)
                .createdAt(Instant.now())
                .build();
    }
}

