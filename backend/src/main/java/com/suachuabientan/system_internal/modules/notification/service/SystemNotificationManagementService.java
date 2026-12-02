package com.suachuabientan.system_internal.modules.notification.service;

import com.suachuabientan.system_internal.common.exception.BadRequestException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationTemplateRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpsertSystemAnnouncementRequest;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationTemplateResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.SystemAnnouncementResponse;
import com.suachuabientan.system_internal.modules.notification.entity.NotificationTemplate;
import com.suachuabientan.system_internal.modules.notification.entity.SystemAnnouncement;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.enums.SystemAnnouncementAudience;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationRepository;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationTemplateRepository;
import com.suachuabientan.system_internal.modules.notification.repository.SystemAnnouncementRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.*;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class SystemNotificationManagementService {

    public static final String REF_TYPE_ANNOUNCEMENT = "SYSTEM_ANNOUNCEMENT";
    private static final String STATUS_DRAFT = "DRAFT";
    private static final String STATUS_SENT = "SENT";

    private record DefaultTemplateSpec(
            NotificationType type,
            String category,
            String displayName,
            String description,
            String defaultTitle,
            String defaultBody
    ) {}

    private static final List<DefaultTemplateSpec> DEFAULT_TEMPLATE_SPECS = List.of(
            // CUSTOMER & QUOTATION
            new DefaultTemplateSpec(NotificationType.CUSTOMER_ORDER_UPDATED, "CUSTOMER", "Cập nhật tiến độ đơn khách hàng",
                    "Gửi cho khách hàng khi đơn sửa chữa thay đổi trạng thái hoặc có cập nhật kỹ thuật.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_MEDIA_PUBLISHED, "CUSTOMER", "Công khai ảnh kiểm tra & nghiệm thu",
                    "Gửi cho khách hàng khi kỹ thuật viên đăng tải ảnh bo mạch, đo kiểm hoặc nghiệm thu.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_SENT, "CUSTOMER", "Gửi báo giá sửa chữa cho khách hàng",
                    "Thông báo cho khách hàng khi có báo giá sửa chữa mới cần duyệt.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_RESPONDED, "CUSTOMER", "Khách hàng phản hồi báo giá",
                    "Thông báo cho quản trị/kỹ thuật khi khách hàng duyệt hoặc từ chối báo giá.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.PAYMENT_PROOF_SUBMITTED, "CUSTOMER", "Khách hàng gửi biên lai thanh toán",
                    "Thông báo cho kế toán/quản trị khi khách hàng tải lên ảnh chuyển khoản.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.PAYMENT_PROOF_VERIFIED, "CUSTOMER", "Xác nhận thanh toán thành công",
                    "Thông báo cho khách hàng khi biên lai thanh toán đã được đối soát.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_FEEDBACK_CREATED, "CUSTOMER", "Khách hàng gửi đánh giá / phản hồi mới",
                    "Thông báo cho bộ phận CSKH khi có đánh giá đơn hàng hoặc khiếu nại mới.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_FEEDBACK_REPLIED, "CUSTOMER", "CSKH phản hồi đánh giá khách hàng",
                    "Thông báo cho khách hàng khi kỹ sư/CSKH trả lời phản hồi.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_REPAIR_REQUEST_CREATED, "CUSTOMER", "Yêu cầu sửa chữa / Đặt dịch vụ mới",
                    "Thông báo cho nhân viên khi khách hàng gửi yêu cầu sửa chữa hoặc đặt dịch vụ.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_REPAIR_REQUEST_REVIEWED, "CUSTOMER", "Kết quả xử lý yêu cầu dịch vụ",
                    "Thông báo cho khách hàng khi yêu cầu sửa chữa/dịch vụ đã được tiếp nhận hoặc phản hồi.", "{{title}}", "{{body}}"),

            // REPAIR ORDERS
            new DefaultTemplateSpec(NotificationType.NEW_REPAIR_ORDER, "REPAIR", "Đơn sửa chữa mới được tạo",
                    "Thông báo cho quản lý & kỹ thuật khi xưởng tiếp nhận đơn sửa chữa mới.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_ASSIGNED, "REPAIR", "Phân công kỹ thuật viên sửa chữa",
                    "Thông báo cho kỹ thuật viên khi được phân công hoặc chuyển giao đơn.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_STATUS_CHANGED, "REPAIR", "Đơn sửa chữa chuyển trạng thái",
                    "Thông báo nội bộ khi trạng thái đơn sửa chữa thay đổi.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_COMPLETED, "REPAIR", "Đơn sửa chữa hoàn thành",
                    "Thông báo khi kỹ thuật viên hoàn tất sửa chữa và nghiệm thu tải.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_PRIORITY_CHANGED, "REPAIR", "Thay đổi mức độ ưu tiên đơn",
                    "Thông báo cho người phụ trách khi đơn được nâng/hạ mức độ ưu tiên.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_PENDING_APPROVAL, "REPAIR", "Báo giá chờ quản trị duyệt",
                    "Thông báo cho quản trị viên khi nhân viên gửi báo giá cần phê duyệt nội bộ.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_APPROVAL_REVIEWED, "REPAIR", "Kết quả phê duyệt báo giá nội bộ",
                    "Thông báo cho người lập báo giá sau khi quản trị viên duyệt hoặc yêu cầu chỉnh sửa.", "{{title}}", "{{body}}"),

            // WAREHOUSE
            new DefaultTemplateSpec(NotificationType.PART_LOW_STOCK_ALERT, "WAREHOUSE", "Cảnh báo linh kiện sắp hết kho",
                    "Cảnh báo cho bộ phận kho & quản lý khi tồn kho linh kiện chạm ngưỡng tối thiểu.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.BOARD_LOW_STOCK_ALERT, "WAREHOUSE", "Cảnh báo bo mạch sắp hết kho",
                    "Cảnh báo khi số lượng bo mạch sẵn sàng xuống dưới định mức.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.BOARD_OVERDUE, "WAREHOUSE", "Bo mạch mượn quá hạn trả",
                    "Nhắc nhở khi phiếu mượn bo mạch vượt quá thời gian quy định.", "{{title}}", "{{body}}"),

            // ATTENDANCE & HR
            new DefaultTemplateSpec(NotificationType.FIELD_WORK_PENDING, "ATTENDANCE", "Đề xuất công tác ngoài chờ duyệt",
                    "Thông báo cho quản lý khi nhân viên gửi yêu cầu chấm công công tác.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.FIELD_WORK_REVIEWED, "ATTENDANCE", "Kết quả duyệt công tác ngoài",
                    "Thông báo cho nhân viên sau khi yêu cầu công tác được phê duyệt/từ chối.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_DEVICE_DISCONNECTED, "ATTENDANCE", "Thiết bị chấm công mất kết nối",
                    "Cảnh báo quản trị khi máy tính bảng chấm công mất kết nối mạng.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_DEVICE_RECONNECTED, "ATTENDANCE", "Thiết bị chấm công kết nối lại",
                    "Thông báo khi thiết bị chấm công hoạt động bình thường trở lại.", "{{title}}", "{{body}}"),

            // SYSTEM & ACCOUNTS
            new DefaultTemplateSpec(NotificationType.ACCOUNT_PENDING, "SYSTEM", "Tài khoản đăng ký mới chờ duyệt",
                    "Thông báo cho quản trị viên khi có tài khoản mới yêu cầu kích hoạt.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ACCOUNT_APPROVED, "SYSTEM", "Tài khoản đã được phê duyệt",
                    "Thông báo cho người dùng khi tài khoản được kích hoạt thành công.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ACCOUNT_REJECTED, "SYSTEM", "Tài khoản bị từ chối",
                    "Thông báo khi yêu cầu đăng ký tài khoản không được phê duyệt.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.APP_UPDATE, "SYSTEM", "Thông báo phiên bản ứng dụng mới",
                    "Thông báo phát hành bản cập nhật mới cho ứng dụng di động.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.NEW_MESSAGE, "SYSTEM", "Tin nhắn mới trong hệ thống",
                    "Thông báo khi có tin nhắn mới từ khách hàng hoặc nội bộ.", "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.MEDIA_CLEANUP_ALERT, "SYSTEM", "Cảnh báo dung lượng & dọn dẹp media",
                    "Thông báo cho quản trị về báo cáo dung lượng hoặc lịch dọn dẹp tệp.", "{{title}}", "{{body}}")
    );

    private final SystemAnnouncementRepository announcementRepository;
    private final NotificationTemplateRepository templateRepository;
    private final NotificationRepository notificationRepository;
    private final UserRepository userRepository;
    private final NotificationService notificationService;

    // =========================================================================
    // 1. SYSTEM BROADCAST ANNOUNCEMENTS (CRUD + LIVE EDIT SYNC + RESEND)
    // =========================================================================

    @Transactional(readOnly = true)
    public List<SystemAnnouncementResponse> listAnnouncements(String keyword, String audience, String status) {
        String kw = keyword == null ? "" : keyword.trim().toLowerCase(Locale.ROOT);
        String audFilter = audience == null ? "" : audience.trim().toUpperCase(Locale.ROOT);
        String statusFilter = status == null ? "" : status.trim().toUpperCase(Locale.ROOT);

        return announcementRepository.findByIsDeletedFalseOrderByCreatedAtDesc().stream()
                .filter(a -> kw.isEmpty()
                        || a.getTitle().toLowerCase(Locale.ROOT).contains(kw)
                        || a.getBody().toLowerCase(Locale.ROOT).contains(kw))
                .filter(a -> audFilter.isEmpty() || "ALL_FILTER".equals(audFilter) || a.getAudience().name().equals(audFilter))
                .filter(a -> statusFilter.isEmpty() || "ALL".equals(statusFilter) || a.getStatus().equalsIgnoreCase(statusFilter))
                .map(this::toAnnouncementResponse)
                .toList();
    }

    @Transactional
    public SystemAnnouncementResponse createAnnouncement(
            UpsertSystemAnnouncementRequest req,
            UUID actorId,
            String actorName) {
        SystemAnnouncementAudience audience = req.audience() != null ? req.audience() : SystemAnnouncementAudience.ALL;
        List<UserRole> roles = resolveTargetRoles(audience, req.targetRoles());
        boolean pushEnabled = req.pushEnabled() == null || req.pushEnabled();
        boolean sendNow = req.sendNow() == null || req.sendNow();

        SystemAnnouncement entity = SystemAnnouncement.builder()
                .title(req.title().trim())
                .body(req.body().trim())
                .audience(audience)
                .targetRoles(audience == SystemAnnouncementAudience.ROLES ? joinRoles(roles) : null)
                .pushEnabled(pushEnabled)
                .status(sendNow ? STATUS_SENT : STATUS_DRAFT)
                .sentCount(0)
                .createdByName(actorName)
                .updatedByName(actorName)
                .build();

        entity = announcementRepository.save(entity);

        if (sendNow) {
            int delivered = dispatchAnnouncement(entity, roles);
            entity.setSentCount(delivered);
            entity.setSentAt(Instant.now());
            entity = announcementRepository.save(entity);
        }

        return toAnnouncementResponse(entity);
    }

    @Transactional
    public SystemAnnouncementResponse updateAnnouncement(
            UUID id,
            UpsertSystemAnnouncementRequest req,
            UUID actorId,
            String actorName) {
        SystemAnnouncement entity = announcementRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo hệ thống: " + id));

        SystemAnnouncementAudience audience = req.audience() != null ? req.audience() : entity.getAudience();
        List<UserRole> roles = resolveTargetRoles(audience, req.targetRoles());
        boolean pushEnabled = req.pushEnabled() != null ? req.pushEnabled() : Boolean.TRUE.equals(entity.getPushEnabled());

        entity.setTitle(req.title().trim());
        entity.setBody(req.body().trim());
        entity.setAudience(audience);
        entity.setTargetRoles(audience == SystemAnnouncementAudience.ROLES ? joinRoles(roles) : null);
        entity.setPushEnabled(pushEnabled);
        entity.setUpdatedByName(actorName);

        boolean sendNow = Boolean.TRUE.equals(req.sendNow());
        if (STATUS_SENT.equals(entity.getStatus())) {
            // Live-sync edited title & body to all already-delivered user notifications
            notificationRepository.updateContentByRef(
                    REF_TYPE_ANNOUNCEMENT,
                    entity.getId().toString(),
                    entity.getTitle(),
                    entity.getBody(),
                    Instant.now());
        } else if (sendNow) {
            entity.setStatus(STATUS_SENT);
            int delivered = dispatchAnnouncement(entity, roles);
            entity.setSentCount(delivered);
            entity.setSentAt(Instant.now());
        }

        entity = announcementRepository.save(entity);
        return toAnnouncementResponse(entity);
    }

    @Transactional
    public SystemAnnouncementResponse resendAnnouncement(UUID id, UUID actorId, String actorName) {
        SystemAnnouncement entity = announcementRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo hệ thống: " + id));

        List<String> storedRoles = parseRoles(entity.getTargetRoles());
        List<UserRole> roles = resolveTargetRoles(entity.getAudience(), storedRoles);

        int delivered = dispatchAnnouncement(entity, roles);
        entity.setStatus(STATUS_SENT);
        entity.setSentCount(delivered);
        entity.setSentAt(Instant.now());
        entity.setUpdatedByName(actorName);
        entity = announcementRepository.save(entity);
        return toAnnouncementResponse(entity);
    }

    @Transactional
    public void deleteAnnouncement(UUID id, UUID actorId) {
        SystemAnnouncement entity = announcementRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo hệ thống: " + id));

        Instant now = Instant.now();
        entity.softDelete(actorId);
        announcementRepository.save(entity);

        // Revoke delivered notifications so users no longer see recalled announcements
        notificationRepository.softDeleteByRef(REF_TYPE_ANNOUNCEMENT, id.toString(), now);
    }

    // =========================================================================
    // 2. EDITABLE SYSTEM NOTIFICATION TEMPLATES
    // =========================================================================

    @Transactional
    public List<NotificationTemplateResponse> listTemplates() {
        ensureDefaultTemplatesSeeded();
        return templateRepository.findByIsDeletedFalseOrderByCategoryAscDisplayNameAsc().stream()
                .map(this::toTemplateResponse)
                .toList();
    }

    @Transactional
    public NotificationTemplateResponse updateTemplate(
            NotificationType type,
            UpdateNotificationTemplateRequest req,
            UUID actorId) {
        ensureDefaultTemplatesSeeded();
        NotificationTemplate template = templateRepository.findByTypeAndIsDeletedFalse(type)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy mẫu thông báo: " + type));

        if (StringUtils.hasText(req.displayName())) {
            template.setDisplayName(req.displayName().trim());
        }
        if (req.description() != null) {
            template.setDescription(req.description().trim());
        }
        template.setTitleTemplate(req.titleTemplate().trim());
        template.setBodyTemplate(req.bodyTemplate().trim());
        if (req.enabled() != null) {
            template.setEnabled(req.enabled());
        }
        if (req.pushEnabled() != null) {
            template.setPushEnabled(req.pushEnabled());
        }
        template.setUpdatedBy(actorId);

        template = templateRepository.save(template);
        return toTemplateResponse(template);
    }

    @Transactional
    public NotificationTemplateResponse resetTemplate(NotificationType type, UUID actorId) {
        ensureDefaultTemplatesSeeded();
        NotificationTemplate template = templateRepository.findByTypeAndIsDeletedFalse(type)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy mẫu thông báo: " + type));

        template.setTitleTemplate(template.getDefaultTitleTemplate());
        template.setBodyTemplate(template.getDefaultBodyTemplate());
        template.setEnabled(true);
        template.setPushEnabled(true);
        template.setUpdatedBy(actorId);

        template = templateRepository.save(template);
        return toTemplateResponse(template);
    }

    private void ensureDefaultTemplatesSeeded() {
        List<NotificationTemplate> existing = templateRepository.findByIsDeletedFalseOrderByCategoryAscDisplayNameAsc();
        Set<NotificationType> existingTypes = existing.stream()
                .map(NotificationTemplate::getType)
                .collect(Collectors.toSet());

        List<NotificationTemplate> missing = new ArrayList<>();
        for (DefaultTemplateSpec spec : DEFAULT_TEMPLATE_SPECS) {
            if (!existingTypes.contains(spec.type())) {
                missing.add(NotificationTemplate.builder()
                        .type(spec.type())
                        .category(spec.category())
                        .displayName(spec.displayName())
                        .description(spec.description())
                        .defaultTitleTemplate(spec.defaultTitle())
                        .defaultBodyTemplate(spec.defaultBody())
                        .titleTemplate(spec.defaultTitle())
                        .bodyTemplate(spec.defaultBody())
                        .enabled(true)
                        .pushEnabled(true)
                        .build());
            }
        }
        if (!missing.isEmpty()) {
            templateRepository.saveAll(missing);
        }
    }

    // =========================================================================
    // HELPERS
    // =========================================================================

    private List<UserRole> resolveTargetRoles(SystemAnnouncementAudience audience, List<String> requestedRoles) {
        return switch (audience) {
            case ALL -> Arrays.asList(UserRole.values());
            case CUSTOMERS -> List.of(UserRole.CUSTOMER);
            case STAFF -> Arrays.stream(UserRole.values())
                    .filter(r -> r != UserRole.CUSTOMER && r != UserRole.ATTENDANCE)
                    .toList();
            case ROLES -> {
                if (requestedRoles == null || requestedRoles.isEmpty()) {
                    throw new BadRequestException("Vui lòng chọn ít nhất một vai trò nhận thông báo.");
                }
                List<UserRole> parsed = new ArrayList<>();
                for (String raw : requestedRoles) {
                    if (!StringUtils.hasText(raw)) continue;
                    try {
                        parsed.add(UserRole.valueOf(raw.trim().toUpperCase(Locale.ROOT)));
                    } catch (IllegalArgumentException ex) {
                        throw new BadRequestException("Vai trò không hợp lệ: " + raw);
                    }
                }
                if (parsed.isEmpty()) {
                    throw new BadRequestException("Vui lòng chọn ít nhất một vai trò nhận thông báo.");
                }
                yield parsed.stream().distinct().toList();
            }
        };
    }

    private int dispatchAnnouncement(SystemAnnouncement entity, List<UserRole> roles) {
        List<UUID> recipientIds = userRepository
                .findByRoleInAndStatusAndIsDeletedFalse(roles, UserStatus.ACTIVE)
                .stream()
                .map(UserEntity::getId)
                .distinct()
                .toList();

        if (recipientIds.isEmpty()) {
            return 0;
        }

        return notificationService.sendToUsers(
                recipientIds,
                NotificationType.SYSTEM_ANNOUNCEMENT,
                entity.getTitle(),
                entity.getBody(),
                REF_TYPE_ANNOUNCEMENT,
                entity.getId().toString(),
                Boolean.TRUE.equals(entity.getPushEnabled())
        ).size();
    }

    private String joinRoles(List<UserRole> roles) {
        return roles.stream().map(Enum::name).collect(Collectors.joining(","));
    }

    private List<String> parseRoles(String raw) {
        if (!StringUtils.hasText(raw)) return List.of();
        return Arrays.stream(raw.split(","))
                .map(String::trim)
                .filter(StringUtils::hasText)
                .toList();
    }

    private SystemAnnouncementResponse toAnnouncementResponse(SystemAnnouncement entity) {
        String refId = entity.getId() != null ? entity.getId().toString() : "";
        long delivered = StringUtils.hasText(refId)
                ? notificationRepository.countByRefTypeAndRefIdAndIsDeletedFalse(REF_TYPE_ANNOUNCEMENT, refId)
                : 0L;
        long read = StringUtils.hasText(refId)
                ? notificationRepository.countByRefTypeAndRefIdAndIsReadTrueAndIsDeletedFalse(REF_TYPE_ANNOUNCEMENT, refId)
                : 0L;

        return new SystemAnnouncementResponse(
                entity.getId(),
                entity.getTitle(),
                entity.getBody(),
                entity.getAudience(),
                parseRoles(entity.getTargetRoles()),
                Boolean.TRUE.equals(entity.getPushEnabled()),
                entity.getStatus(),
                entity.getSentCount() != null ? entity.getSentCount() : 0,
                delivered,
                read,
                entity.getSentAt(),
                entity.getCreatedByName(),
                entity.getUpdatedByName(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
    }

    private NotificationTemplateResponse toTemplateResponse(NotificationTemplate template) {
        boolean customized = !Objects.equals(template.getTitleTemplate(), template.getDefaultTitleTemplate())
                || !Objects.equals(template.getBodyTemplate(), template.getDefaultBodyTemplate())
                || !Boolean.TRUE.equals(template.getEnabled())
                || !Boolean.TRUE.equals(template.getPushEnabled());

        return new NotificationTemplateResponse(
                template.getId(),
                template.getType(),
                template.getCategory(),
                template.getDisplayName(),
                template.getDescription(),
                template.getDefaultTitleTemplate(),
                template.getDefaultBodyTemplate(),
                template.getTitleTemplate(),
                template.getBodyTemplate(),
                Boolean.TRUE.equals(template.getEnabled()),
                Boolean.TRUE.equals(template.getPushEnabled()),
                customized,
                template.getUpdatedAt()
        );
    }
}
