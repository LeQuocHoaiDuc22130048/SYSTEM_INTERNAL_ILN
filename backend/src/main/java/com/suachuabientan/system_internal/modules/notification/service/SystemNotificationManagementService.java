package com.suachuabientan.system_internal.modules.notification.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationItemRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationTemplateRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpsertSystemAnnouncementRequest;
import com.suachuabientan.system_internal.modules.notification.dto.response.AdminNotificationItemResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationTemplateResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.SystemAnnouncementResponse;
import com.suachuabientan.system_internal.modules.notification.entity.Notification;
import com.suachuabientan.system_internal.modules.notification.entity.NotificationTemplate;
import com.suachuabientan.system_internal.modules.notification.entity.SystemAnnouncement;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.enums.SystemAnnouncementAudience;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationRepository;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationTemplateRepository;
import com.suachuabientan.system_internal.modules.notification.repository.SystemAnnouncementRepository;
import jakarta.persistence.criteria.Predicate;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.*;
import java.util.function.Function;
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
            String sampleTitle,
            String sampleBody,
            String defaultTitle,
            String defaultBody
    ) {}

    private static final List<DefaultTemplateSpec> DEFAULT_TEMPLATE_SPECS = List.of(
            // CUSTOMER & QUOTATION
            new DefaultTemplateSpec(NotificationType.CUSTOMER_ORDER_UPDATED, "CUSTOMER",
                    "Cập nhật tiến độ đơn khách hàng",
                    "Gửi cho khách hàng khi đơn sửa chữa thay đổi trạng thái hoặc có cập nhật kỹ thuật.",
                    "Cập nhật trạng thái đơn RO-2026-001",
                    "Đơn RO-2026-001 đã chuyển sang bước: Đang sửa chữa.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_MEDIA_PUBLISHED, "CUSTOMER",
                    "Công khai ảnh kiểm tra & nghiệm thu",
                    "Gửi cho khách hàng khi kỹ thuật viên đăng tải ảnh bo mạch, đo kiểm hoặc nghiệm thu.",
                    "Hình ảnh mới cho đơn RO-2026-001",
                    "Kỹ thuật viên vừa công khai ảnh kiểm tra bo công suất & xung kích IGBT.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_SENT, "CUSTOMER",
                    "Gửi báo giá sửa chữa cho khách hàng",
                    "Thông báo cho khách hàng khi có báo giá sửa chữa mới hoặc cập nhật chi tiết giá.",
                    "Bạn có báo giá mới cần xác nhận",
                    "Báo giá BG-2026-001 (2 thiết bị) đang chờ bạn duyệt.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_RESPONDED, "CUSTOMER",
                    "Khách hàng phản hồi báo giá",
                    "Thông báo cho quản trị/kỹ thuật khi khách hàng duyệt hoặc từ chối báo giá.",
                    "Khách hàng đã phản hồi báo giá BG-2026-001",
                    "Công ty ABC: 2/2 thiết bị đồng ý sửa (Tổng: 4.500.000 đ).",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.PAYMENT_PROOF_SUBMITTED, "CUSTOMER",
                    "Khách hàng gửi biên lai thanh toán",
                    "Thông báo cho kế toán/quản trị khi khách hàng tải lên chứng từ chuyển khoản.",
                    "Khách đã gửi chứng từ thanh toán",
                    "Công ty ABC đã tải lên chứng từ cho báo giá BG-2026-001 (4.500.000 đ).",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.PAYMENT_PROOF_VERIFIED, "CUSTOMER",
                    "Xác nhận thanh toán thành công",
                    "Thông báo cho khách hàng khi xưởng đã xác nhận hoặc từ chối biên lai thanh toán.",
                    "Đã xác nhận thanh toán",
                    "Xưởng đã xác nhận thanh toán cho báo giá BG-2026-001.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_FEEDBACK_CREATED, "CUSTOMER",
                    "Khách hàng gửi đánh giá / phản hồi mới",
                    "Thông báo cho bộ phận CSKH khi có đánh giá đơn hàng hoặc khiếu nại bảo hành mới.",
                    "Đánh giá chất lượng — Công ty ABC",
                    "RO-2026-001: Máy chạy rất êm & ổn định, kỹ thuật hỗ trợ nhiệt tình.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_FEEDBACK_REPLIED, "CUSTOMER",
                    "CSKH phản hồi đánh giá khách hàng",
                    "Thông báo cho khách hàng khi kỹ sư/CSKH trả lời hoặc cập nhật tiến độ phản hồi.",
                    "Cập nhật trạng thái phản hồi (RO-2026-001)",
                    "Yêu cầu của bạn đã chuyển sang trạng thái: Đã giải quyết.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_REPAIR_REQUEST_CREATED, "CUSTOMER",
                    "Yêu cầu sửa chữa / Đặt dịch vụ mới",
                    "Thông báo cho nhân viên khi khách hàng gửi yêu cầu sửa chữa hoặc đặt dịch vụ.",
                    "Khách gửi yêu cầu sửa chữa mới: REQ-2026-001",
                    "Công ty ABC vừa gửi yêu cầu sửa Biến tần Yaskawa A1000 15kW. Vui lòng xem và duyệt tiếp nhận.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.CUSTOMER_REPAIR_REQUEST_REVIEWED, "CUSTOMER",
                    "Kết quả xử lý yêu cầu dịch vụ",
                    "Thông báo cho khách hàng khi yêu cầu sửa chữa/dịch vụ được tiếp nhận hoặc phản hồi.",
                    "Yêu cầu REQ-2026-001 đã được tiếp nhận",
                    "Xưởng đã tiếp nhận yêu cầu sửa chữa của bạn và tạo đơn theo dõi.",
                    "{{title}}", "{{body}}"),

            // REPAIR ORDERS
            new DefaultTemplateSpec(NotificationType.NEW_REPAIR_ORDER, "REPAIR",
                    "Đơn sửa chữa mới được tạo",
                    "Thông báo cho quản lý & kỹ thuật khi xưởng tiếp nhận đơn sửa chữa mới.",
                    "Đơn sửa chữa mới",
                    "Đơn RO-2026-001 của khách Công ty ABC đang chờ phân công.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_ASSIGNED, "REPAIR",
                    "Phân công kỹ thuật viên sửa chữa",
                    "Thông báo cho kỹ thuật viên khi được phân công mới hoặc chuyển giao đơn.",
                    "Bạn được phân công đơn mới",
                    "Đơn RO-2026-001 - Biến tần Yaskawa A1000 đã được phân công cho bạn.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_STATUS_CHANGED, "REPAIR",
                    "Đơn sửa chữa chuyển trạng thái",
                    "Thông báo nội bộ khi trạng thái đơn sửa chữa thay đổi.",
                    "Trạng thái đơn đã thay đổi",
                    "Đơn RO-2026-001 chuyển từ Đang kiểm tra sang Đang sửa chữa.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_COMPLETED, "REPAIR",
                    "Đơn sửa chữa hoàn thành",
                    "Thông báo khi kỹ thuật viên hoàn tất sửa chữa và nghiệm thu tải.",
                    "Đơn sửa chữa đã hoàn thành",
                    "Đơn RO-2026-001 đã chuyển sang trạng thái Hoàn thành.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ORDER_PRIORITY_CHANGED, "REPAIR",
                    "Thay đổi mức độ ưu tiên đơn",
                    "Thông báo cho người phụ trách khi đơn được nâng/hạ mức độ ưu tiên.",
                    "Ưu tiên đơn đã thay đổi",
                    "Đơn RO-2026-001 được cập nhật mức ưu tiên Gấp.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_PENDING_APPROVAL, "REPAIR",
                    "Báo giá chờ quản trị duyệt",
                    "Thông báo cho quản trị viên khi nhân viên gửi báo giá cần phê duyệt nội bộ.",
                    "Có báo giá mới chờ duyệt: BG-2026-001",
                    "Báo giá BG-2026-001 cho khách hàng Công ty ABC (2 thiết bị, dự kiến 4.500.000 đ). Vui lòng kiểm tra và duyệt trước khi gửi khách.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.QUOTATION_APPROVAL_REVIEWED, "REPAIR",
                    "Kết quả phê duyệt báo giá nội bộ",
                    "Thông báo cho người lập báo giá sau khi quản trị viên duyệt hoặc yêu cầu chỉnh sửa.",
                    "Báo giá BG-2026-001 đã được phê duyệt",
                    "Quản trị viên đã duyệt báo giá BG-2026-001 và gửi tự động tới khách hàng.",
                    "{{title}}", "{{body}}"),

            // WAREHOUSE
            new DefaultTemplateSpec(NotificationType.PART_LOW_STOCK_ALERT, "WAREHOUSE",
                    "Cảnh báo linh kiện sắp hết kho",
                    "Cảnh báo cho bộ phận kho & quản lý khi tồn kho linh kiện chạm ngưỡng tối thiểu.",
                    "Cảnh báo linh kiện sắp hết: IGBT Fuji 100A",
                    "Tồn kho linh kiện IGBT Fuji 100A chỉ còn 2 chiếc (ngưỡng tối thiểu: 5).",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.BOARD_LOW_STOCK_ALERT, "WAREHOUSE",
                    "Cảnh báo bo mạch sắp hết kho",
                    "Cảnh báo khi số lượng bo mạch sẵn sàng xuống dưới định mức.",
                    "Cảnh báo bo mạch sắp hết: Bo nguồn ATV310",
                    "Số lượng bo mạch Bo nguồn ATV310 sẵn sàng trong kho đã chạm ngưỡng tối thiểu.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.BOARD_OVERDUE, "WAREHOUSE",
                    "Bo mạch mượn quá hạn trả",
                    "Nhắc nhở khi phiếu mượn bo mạch vượt quá thời gian quy định.",
                    "Bo mạch mượn quá hạn hoàn trả",
                    "Phiếu mượn bo điều khiển Yaskawa đã quá hạn trả kho, vui lòng kiểm tra.",
                    "{{title}}", "{{body}}"),

            // ATTENDANCE & HR
            new DefaultTemplateSpec(NotificationType.FIELD_WORK_PENDING, "ATTENDANCE",
                    "Đề xuất công tác ngoài chờ duyệt",
                    "Thông báo cho quản lý khi nhân viên gửi yêu cầu chấm công công tác.",
                    "Yêu cầu công tác ngoài chờ duyệt",
                    "Nhân viên Nguyễn Văn A đã gửi đề xuất công tác ngoài ngày 02/12/2026.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.FIELD_WORK_REVIEWED, "ATTENDANCE",
                    "Kết quả duyệt công tác ngoài",
                    "Thông báo cho nhân viên sau khi yêu cầu công tác được phê duyệt/từ chối.",
                    "Đề xuất công tác ngoài đã được duyệt",
                    "Quản lý đã phê duyệt lịch công tác ngoài ngày 02/12/2026 của bạn.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_DEVICE_DISCONNECTED, "ATTENDANCE",
                    "Thiết bị chấm công mất kết nối",
                    "Cảnh báo quản trị khi máy tính bảng chấm công mất kết nối mạng.",
                    "Thiết bị chấm công mất kết nối",
                    "Máy chấm công Cổng chính đã ngừng gửi tín hiệu heartbeat quá thời gian quy định.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_DEVICE_RECONNECTED, "ATTENDANCE",
                    "Thiết bị chấm công kết nối lại",
                    "Thông báo khi thiết bị chấm công hoạt động bình thường trở lại.",
                    "Thiết bị chấm công đã kết nối lại",
                    "Máy chấm công Cổng chính đã trực tuyến và đồng bộ bình thường.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_SYNC_FAILED, "ATTENDANCE",
                    "Cảnh báo đồng bộ chấm công offline",
                    "Cảnh báo khi log chấm công offline từ máy tính bảng gặp lỗi đồng bộ.",
                    "Cần kiểm tra chấm công offline",
                    "Log offline bị từ chối vì nhân viên không hợp lệ hoặc đã bị xóa.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_FACE_FRR_ALERT, "ATTENDANCE",
                    "Cảnh báo nhận diện khuôn mặt chấm công",
                    "Cảnh báo khi tỷ lệ từ chối sai (FRR) của AI nhận diện khuôn mặt tăng bất thường.",
                    "Cần kiểm tra nhận diện khuôn mặt",
                    "Tỷ lệ không nhận diện được khuôn mặt trên máy chấm công vượt ngưỡng cho phép.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ATTENDANCE_BACKUP_FAILED, "ATTENDANCE",
                    "Cảnh báo sao lưu dữ liệu chấm công thất bại",
                    "Cảnh báo khi tiến trình sao lưu tự động embedding/log chấm công gặp lỗi.",
                    "Backup chấm công thất bại",
                    "Không tạo được bản sao lưu embedding/log chấm công tự động.",
                    "{{title}}", "{{body}}"),

            // SYSTEM & ACCOUNTS
            new DefaultTemplateSpec(NotificationType.ACCOUNT_PENDING, "SYSTEM",
                    "Tài khoản đăng ký mới chờ duyệt",
                    "Thông báo cho quản trị viên khi có tài khoản mới yêu cầu kích hoạt.",
                    "Tài khoản mới chờ duyệt",
                    "Nguyễn Văn A vừa đăng ký tài khoản và đang chờ duyệt.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ACCOUNT_APPROVED, "SYSTEM",
                    "Tài khoản đã được phê duyệt",
                    "Thông báo cho người dùng khi tài khoản được kích hoạt thành công.",
                    "Tài khoản đã được duyệt",
                    "Tài khoản của bạn đã được duyệt. Bạn có thể đăng nhập hệ thống.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.ACCOUNT_REJECTED, "SYSTEM",
                    "Tài khoản bị từ chối",
                    "Thông báo khi yêu cầu đăng ký tài khoản không được phê duyệt.",
                    "Tài khoản bị từ chối",
                    "Tài khoản của bạn bị từ chối. Lý do: Thông tin chưa khớp hồ sơ nhân sự.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.PASSWORD_RESET_OTP, "SYSTEM",
                    "Mã OTP khôi phục mật khẩu",
                    "Thông báo khi có yêu cầu cấp mã xác thực OTP đặt lại mật khẩu.",
                    "Yêu cầu đặt lại mật khẩu",
                    "Mã OTP xác thực đặt lại mật khẩu có hiệu lực trong 5 phút.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.APP_UPDATE, "SYSTEM",
                    "Thông báo phiên bản ứng dụng mới",
                    "Thông báo phát hành bản cập nhật mới cho ứng dụng di động.",
                    "Có bản cập nhật Android mới (v1.1.32)",
                    "Nâng cấp giao diện Dark Mode, đặt dịch vụ và đánh giá đơn hàng.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.NEW_MESSAGE, "SYSTEM",
                    "Tin nhắn mới trong hệ thống",
                    "Thông báo khi có tin nhắn mới từ khách hàng hoặc hội thoại nội bộ.",
                    "Tin nhắn mới",
                    "Khách hàng Công ty ABC vừa gửi một tin nhắn hỗ trợ kỹ thuật.",
                    "{{title}}", "{{body}}"),
            new DefaultTemplateSpec(NotificationType.MEDIA_CLEANUP_ALERT, "SYSTEM",
                    "Cảnh báo dung lượng & dọn dẹp media",
                    "Thông báo cho quản trị về báo cáo lỗi hoặc lịch dọn dẹp tệp media S3.",
                    "Cảnh báo dọn dẹp Media S3",
                    "Phiên dọn dẹp JOB-001 có 2 tệp vượt quá số lần retry tối đa. Vui lòng kiểm tra nhật ký Media Cleanup.",
                    "{{title}}", "{{body}}")
    );

    private static final Map<NotificationType, DefaultTemplateSpec> SPEC_BY_TYPE = DEFAULT_TEMPLATE_SPECS.stream()
            .collect(Collectors.toMap(DefaultTemplateSpec::type, Function.identity()));

    private final SystemAnnouncementRepository announcementRepository;
    private final NotificationTemplateRepository templateRepository;
    private final NotificationRepository notificationRepository;
    private final UserRepository userRepository;
    private final NotificationService notificationService;

    // =========================================================================
    // 1. ALL SYSTEM NOTIFICATIONS MANAGEMENT (VIEW, SEARCH, EDIT, DELETE)
    // =========================================================================

    @Transactional(readOnly = true)
    public Page<AdminNotificationItemResponse> listAllNotifications(
            String keyword,
            String type,
            Boolean isRead,
            int page,
            int size) {
        int safePage = Math.max(0, page);
        int safeSize = Math.min(Math.max(1, size), 100);
        Pageable pageable = PageRequest.of(safePage, safeSize, Sort.by(Sort.Direction.DESC, "createdAt"));

        Specification<Notification> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("isDeleted"), false));

            if (StringUtils.hasText(type) && !"ALL".equalsIgnoreCase(type.trim())) {
                try {
                    NotificationType parsedType = NotificationType.valueOf(type.trim().toUpperCase(Locale.ROOT));
                    predicates.add(cb.equal(root.get("type"), parsedType));
                } catch (IllegalArgumentException ignored) {
                    // ignore unknown filter value
                }
            }

            if (isRead != null) {
                predicates.add(cb.equal(root.get("isRead"), isRead));
            }

            if (StringUtils.hasText(keyword)) {
                String like = "%" + keyword.trim().toLowerCase(Locale.ROOT) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("title")), like),
                        cb.like(cb.lower(root.get("body")), like),
                        cb.like(cb.lower(cb.coalesce(root.get("refId"), "")), like)
                ));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };

        Page<Notification> pageResult = notificationRepository.findAll(spec, pageable);
        Set<UUID> recipientIds = pageResult.getContent().stream()
                .map(Notification::getRecipientId)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());

        Map<UUID, UserEntity> usersById = recipientIds.isEmpty()
                ? Map.of()
                : userRepository.findAllById(recipientIds).stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity()));

        return pageResult.map(n -> toAdminNotificationItem(n, usersById.get(n.getRecipientId())));
    }

    @Transactional
    public AdminNotificationItemResponse updateNotificationItem(
            UUID id,
            UpdateNotificationItemRequest req,
            UUID actorId) {
        Notification notification = notificationRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo: " + id));

        notification.setTitle(req.title().trim());
        notification.setBody(req.body().trim());
        notification.setUpdatedBy(actorId);
        notification = notificationRepository.save(notification);

        UserEntity recipient = notification.getRecipientId() != null
                ? userRepository.findByIdAndIsDeletedFalse(notification.getRecipientId()).orElse(null)
                : null;
        return toAdminNotificationItem(notification, recipient);
    }

    @Transactional
    public void deleteNotificationItem(UUID id, UUID actorId) {
        Notification notification = notificationRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo: " + id));
        notification.softDelete(actorId);
        notificationRepository.save(notification);
    }

    // =========================================================================
    // 2. SYSTEM BROADCAST ANNOUNCEMENTS (CRUD + LIVE EDIT SYNC + RESEND)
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

        notificationRepository.softDeleteByRef(REF_TYPE_ANNOUNCEMENT, id.toString(), now);
    }

    // =========================================================================
    // 3. EDITABLE SYSTEM NOTIFICATION TEMPLATES (ALL 34 LEGACY + CURRENT TYPES)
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
                    throw new BusinessException("Vui lòng chọn ít nhất một vai trò nhận thông báo.");
                }
                List<UserRole> parsed = new ArrayList<>();
                for (String raw : requestedRoles) {
                    if (!StringUtils.hasText(raw)) continue;
                    try {
                        parsed.add(UserRole.valueOf(raw.trim().toUpperCase(Locale.ROOT)));
                    } catch (IllegalArgumentException ex) {
                        throw new BusinessException("Vai trò không hợp lệ: " + raw);
                    }
                }
                if (parsed.isEmpty()) {
                    throw new BusinessException("Vui lòng chọn ít nhất một vai trò nhận thông báo.");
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

    private String resolveTypeDisplayName(NotificationType type) {
        if (type == NotificationType.SYSTEM_ANNOUNCEMENT) {
            return "Thông báo chung hệ thống";
        }
        DefaultTemplateSpec spec = SPEC_BY_TYPE.get(type);
        return spec != null ? spec.displayName() : type.name();
    }

    private AdminNotificationItemResponse toAdminNotificationItem(Notification n, UserEntity user) {
        String fullName = user != null && StringUtils.hasText(user.getFullName())
                ? user.getFullName()
                : (user != null ? user.getUsername() : "Người dùng");
        String username = user != null ? user.getUsername() : "";
        String role = user != null && user.getRole() != null ? user.getRole().name() : "";

        return new AdminNotificationItemResponse(
                n.getId(),
                n.getRecipientId(),
                fullName,
                username,
                role,
                n.getType().name(),
                resolveTypeDisplayName(n.getType()),
                n.getTitle(),
                n.getBody(),
                n.getRefType(),
                n.getRefId(),
                Boolean.TRUE.equals(n.getIsRead()),
                n.getCreatedAt(),
                n.getUpdatedAt()
        );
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

        DefaultTemplateSpec spec = SPEC_BY_TYPE.get(template.getType());
        String sampleTitle = spec != null ? spec.sampleTitle() : template.getDisplayName();
        String sampleBody = spec != null ? spec.sampleBody() : (template.getDescription() != null ? template.getDescription() : "");
        long totalSent = notificationRepository.countByTypeAndIsDeletedFalse(template.getType());

        return new NotificationTemplateResponse(
                template.getId(),
                template.getType(),
                template.getCategory(),
                template.getDisplayName(),
                template.getDescription(),
                sampleTitle,
                sampleBody,
                template.getDefaultTitleTemplate(),
                template.getDefaultBodyTemplate(),
                template.getTitleTemplate(),
                template.getBodyTemplate(),
                Boolean.TRUE.equals(template.getEnabled()),
                Boolean.TRUE.equals(template.getPushEnabled()),
                customized,
                totalSent,
                template.getUpdatedAt()
        );
    }
}
