package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.*;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerFeedback;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerFeedbackReply;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerFeedbackReplyRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerFeedbackRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType;
import com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import jakarta.persistence.criteria.Predicate;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.Instant;
import java.util.*;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerFeedbackService {

    private static final Set<String> ALLOWED_CHANNELS = Set.of("PORTAL", "EMAIL", "ZALO", "IN_APP_CHAT");

    private final CustomerFeedbackRepository feedbackRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final CustomerRepository customerRepository;
    private final UserRepository userRepository;

    private CustomerFeedbackReplyRepository feedbackReplyRepository;
    private CustomerEmailService customerEmailService;
    private ZaloDispatchService zaloDispatchService;
    private CustomerSupportChatService customerSupportChatService;
    private PortalSupportConfigService portalSupportConfigService;
    private MediaLifecycleService mediaLifecycleService;
    private NotificationService notificationService;

    @Autowired(required = false)
    public void setFeedbackReplyRepository(CustomerFeedbackReplyRepository feedbackReplyRepository) {
        this.feedbackReplyRepository = feedbackReplyRepository;
    }

    @Autowired(required = false)
    public void setCustomerEmailService(CustomerEmailService customerEmailService) {
        this.customerEmailService = customerEmailService;
    }

    @Autowired(required = false)
    public void setZaloDispatchService(ZaloDispatchService zaloDispatchService) {
        this.zaloDispatchService = zaloDispatchService;
    }

    @Autowired(required = false)
    public void setCustomerSupportChatService(CustomerSupportChatService customerSupportChatService) {
        this.customerSupportChatService = customerSupportChatService;
    }

    @Autowired(required = false)
    public void setPortalSupportConfigService(PortalSupportConfigService portalSupportConfigService) {
        this.portalSupportConfigService = portalSupportConfigService;
    }

    @Autowired(required = false)
    public void setMediaLifecycleService(MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }

    @Autowired(required = false)
    public void setNotificationService(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    @Transactional(readOnly = true)
    public FeedbackChannelStatusResponse getChannelStatus() {
        boolean emailConfigured = customerEmailService != null && customerEmailService.isConfigured();
        String mailFrom = customerEmailService != null ? customerEmailService.getMailFrom() : null;
        String zaloMode = zaloDispatchService != null ? zaloDispatchService.getMode() : ZaloDispatchService.MODE_DEEP_LINK;
        String supportEmail = null;
        String zaloUrl = null;
        if (portalSupportConfigService != null) {
            try {
                PortalSupportConfigResponse cfg = portalSupportConfigService.getSupportConfig();
                if (cfg != null) {
                    supportEmail = cfg.getAboutEmail();
                    zaloUrl = cfg.getZaloUrl();
                }
            } catch (Exception ignored) {
            }
        }
        return new FeedbackChannelStatusResponse(
                emailConfigured,
                mailFrom,
                zaloMode,
                true,
                supportEmail,
                zaloUrl
        );
    }

    @Transactional
    public CustomerFeedbackResponse createFeedback(UUID userId, CreateCustomerFeedbackRequest request) {
        final CustomerFeedback feedback = new CustomerFeedback();
        feedback.setOrderCode(StringUtils.hasText(request.getOrderCode()) ? request.getOrderCode().trim() : "Ý kiến chung");
        feedback.setDeviceModel(request.getDeviceModel());
        feedback.setRating(request.getRating());
        feedback.setType(request.getType() != null ? request.getType() : "SERVICE_QUALITY");

        String typeName = request.getTypeName();
        if (!StringUtils.hasText(typeName)) {
            if ("WARRANTY_ISSUE".equalsIgnoreCase(request.getType())) {
                typeName = "Khiếu nại / Bảo hành";
            } else if ("SUGGESTION".equalsIgnoreCase(request.getType())) {
                typeName = "Đóng góp ý kiến";
            } else {
                typeName = "Đánh giá chất lượng";
            }
        }
        feedback.setTypeName(typeName);

        if (request.getTags() != null && !request.getTags().isEmpty()) {
            feedback.setTags(String.join(",", request.getTags()));
        }
        feedback.setContent(request.getContent());

        if (request.getImages() != null && !request.getImages().isEmpty()) {
            feedback.setImages(String.join(",", request.getImages()));
        }

        String preferredChannel = normalizeChannel(request.getPreferredChannel(), "IN_APP_CHAT");
        feedback.setPreferredChannel(preferredChannel);
        feedback.setUrgent(request.isUrgent());
        feedback.setStatus("PENDING");
        feedback.setStatusName("Chờ tiếp nhận");

        String suppliedEmail = trimToNull(request.getContactEmail());
        String suppliedPhone = trimToNull(request.getContactPhone());

        // Resolve Customer Info & backfill missing email/phone when customer provides them
        Optional<CustomerAccount> accountOpt = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId);
        if (accountOpt.isPresent()) {
            CustomerAccount account = accountOpt.get();
            feedback.setCustomerId(account.getCustomerId());
            if (StringUtils.hasText(account.getEmail())) {
                feedback.setCustomerEmail(account.getEmail().trim());
            }
            if (StringUtils.hasText(account.getPhone())) {
                feedback.setCustomerPhone(account.getPhone().trim());
            }

            customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId()).ifPresent(c -> {
                feedback.setCustomerName(c.getCustomerName());
                feedback.setCustomerCode(c.getCustomerCode());
                if (!StringUtils.hasText(feedback.getCustomerPhone()) && StringUtils.hasText(c.getPhone())) {
                    feedback.setCustomerPhone(c.getPhone().trim());
                }
                if (!StringUtils.hasText(feedback.getCustomerEmail()) && StringUtils.hasText(c.getEmail())) {
                    feedback.setCustomerEmail(c.getEmail().trim());
                }
                boolean customerChanged = false;
                if (suppliedPhone != null && !StringUtils.hasText(c.getPhone())) {
                    c.setPhone(suppliedPhone);
                    customerChanged = true;
                }
                if (suppliedEmail != null && !StringUtils.hasText(c.getEmail())) {
                    c.setEmail(suppliedEmail);
                    customerChanged = true;
                }
                if (customerChanged) {
                    customerRepository.save(c);
                }
            });

            boolean accountChanged = false;
            if (suppliedPhone != null && !StringUtils.hasText(account.getPhone())) {
                account.setPhone(suppliedPhone);
                accountChanged = true;
            }
            if (suppliedEmail != null && !StringUtils.hasText(account.getEmail())) {
                account.setEmail(suppliedEmail);
                accountChanged = true;
            }
            if (accountChanged) {
                customerAccountRepository.save(account);
            }
        }

        userRepository.findByIdAndIsDeletedFalse(userId).ifPresent(u -> {
            if (!StringUtils.hasText(feedback.getCustomerName())) {
                feedback.setCustomerName(StringUtils.hasText(u.getFullName()) ? u.getFullName() : u.getUsername());
            }
            if (!StringUtils.hasText(feedback.getCustomerPhone()) && StringUtils.hasText(u.getPhone())) {
                feedback.setCustomerPhone(u.getPhone().trim());
            }
            if (!StringUtils.hasText(feedback.getCustomerEmail()) && StringUtils.hasText(u.getEmail())) {
                feedback.setCustomerEmail(u.getEmail().trim());
            }
        });

        if (suppliedPhone != null) {
            feedback.setCustomerPhone(suppliedPhone);
        }
        if (suppliedEmail != null) {
            feedback.setCustomerEmail(suppliedEmail);
        }
        if (!StringUtils.hasText(feedback.getCustomerName())) {
            feedback.setCustomerName("Khách hàng LikeNew");
        }

        CustomerFeedback saved = feedbackRepository.save(feedback);
        if (mediaLifecycleService != null && request.getImages() != null) {
            for (String imageUrl : request.getImages()) {
                if (StringUtils.hasText(imageUrl)) {
                    mediaLifecycleService.attachReferenceByUrl(
                            imageUrl.trim(),
                            MediaReferenceType.CUSTOMER_FEEDBACK,
                            saved.getId().toString());
                }
            }
        }

        notifyStaffNewFeedback(saved);

        // Nếu khách chọn nhận phản hồi qua EMAIL và SMTP đã cấu hình -> gửi email xác nhận tiếp nhận
        if ("EMAIL".equalsIgnoreCase(preferredChannel)
                && StringUtils.hasText(saved.getCustomerEmail())
                && customerEmailService != null
                && customerEmailService.isConfigured()) {
            try {
                customerEmailService.sendFeedbackConfirmationEmail(
                        saved.getCustomerEmail(),
                        saved.getCustomerName(),
                        saved.getOrderCode(),
                        saved.getTypeName(),
                        saved.getContent()
                );
            } catch (Exception ex) {
                log.warn("Không thể gửi email xác nhận tiếp nhận phản hồi {}: {}", saved.getId(), ex.getMessage());
            }
        }

        return mapToResponse(saved, List.of(), null, null);
    }

    @Transactional(readOnly = true)
    public Page<CustomerFeedbackResponse> getMyFeedbacks(UUID userId, Pageable pageable) {
        Page<CustomerFeedback> page;
        Optional<CustomerAccount> accountOpt = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId);
        if (accountOpt.isPresent()) {
            page = feedbackRepository.findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(accountOpt.get().getCustomerId(), pageable);
        } else {
            Specification<CustomerFeedback> spec = (root, query, cb) ->
                    cb.and(cb.equal(root.get("isDeleted"), false), cb.equal(root.get("createdBy"), userId));
            page = feedbackRepository.findAll(spec, pageable);
        }
        return mapPageWithReplies(page);
    }

    @Transactional(readOnly = true)
    public Page<CustomerFeedbackResponse> getAllFeedbacks(
            String keyword,
            String status,
            String type,
            Boolean isUrgent,
            UUID customerId,
            Pageable pageable) {

        Specification<CustomerFeedback> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("isDeleted"), false));

            if (status != null && !status.isBlank() && !"ALL".equalsIgnoreCase(status)) {
                predicates.add(cb.equal(root.get("status"), status));
            }

            if (type != null && !type.isBlank() && !"ALL".equalsIgnoreCase(type)) {
                predicates.add(cb.equal(root.get("type"), type));
            }

            if (isUrgent != null) {
                predicates.add(cb.equal(root.get("isUrgent"), isUrgent));
            }

            if (customerId != null) {
                predicates.add(cb.equal(root.get("customerId"), customerId));
            }

            if (keyword != null && !keyword.isBlank()) {
                String pattern = "%" + keyword.toLowerCase().trim() + "%";
                Predicate matchName = cb.like(cb.lower(root.get("customerName")), pattern);
                Predicate matchOrder = cb.like(cb.lower(root.get("orderCode")), pattern);
                Predicate matchDevice = cb.like(cb.lower(root.get("deviceModel")), pattern);
                Predicate matchContent = cb.like(cb.lower(root.get("content")), pattern);
                Predicate matchCode = cb.like(cb.lower(root.get("customerCode")), pattern);
                Predicate matchEmail = cb.like(cb.lower(root.get("customerEmail")), pattern);
                predicates.add(cb.or(matchName, matchOrder, matchDevice, matchContent, matchCode, matchEmail));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };

        return mapPageWithReplies(feedbackRepository.findAll(spec, pageable));
    }

    @Transactional
    public CustomerFeedbackResponse replyFeedback(UUID id, ReplyCustomerFeedbackRequest request, String defaultReplier) {
        return replyFeedback(id, request, null, defaultReplier);
    }

    @Transactional
    public CustomerFeedbackResponse replyFeedback(
            UUID id,
            ReplyCustomerFeedbackRequest request,
            UUID staffUserId,
            String defaultReplier) {
        CustomerFeedback feedback = feedbackRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy phản hồi: " + id));

        String newStatus = request.getStatus() != null ? request.getStatus() : "IN_PROGRESS";
        applyStatus(feedback, newStatus);

        String replierName = StringUtils.hasText(request.getRepliedBy()) ? request.getRepliedBy().trim() : defaultReplier;
        String replyText = request.getReply().trim();
        List<String> requestedChannels = resolveReplyChannels(request.getChannels());

        String targetEmail = resolveCustomerEmail(feedback, request.getOverrideEmail());
        String targetPhone = resolveCustomerPhone(feedback, request.getOverridePhone());
        if (StringUtils.hasText(targetEmail) && !StringUtils.hasText(feedback.getCustomerEmail())) {
            feedback.setCustomerEmail(targetEmail);
        }
        if (StringUtils.hasText(targetPhone) && !StringUtils.hasText(feedback.getCustomerPhone())) {
            feedback.setCustomerPhone(targetPhone);
        }

        // Dispatch Email
        String emailStatus = "NOT_SENT";
        String emailError = null;
        if (requestedChannels.contains("EMAIL")) {
            if (customerEmailService == null) {
                emailStatus = "FAILED";
                emailError = "Dịch vụ gửi Email chưa được kích hoạt";
            } else {
                CustomerEmailService.EmailDeliveryResult res = customerEmailService.sendFeedbackReplyEmail(
                        targetEmail,
                        feedback.getCustomerName(),
                        feedback.getOrderCode(),
                        feedback.getTypeName(),
                        replyText,
                        replierName,
                        feedback.getStatusName()
                );
                emailStatus = res.sent() ? "SENT" : "FAILED";
                emailError = res.error();
            }
        }

        // Dispatch Zalo (Deep-link + formatted message adapter)
        String zaloStatus = "NOT_SENT";
        String zaloDeepLink = null;
        String zaloFormattedMessage = null;
        String normalizedZaloPhone = null;
        if (requestedChannels.contains("ZALO")) {
            ZaloDispatchService service = zaloDispatchService != null ? zaloDispatchService : new ZaloDispatchService();
            ZaloDispatchService.ZaloDispatchResult zaloRes = service.prepareReplyAction(
                    targetPhone,
                    feedback.getCustomerName(),
                    feedback.getOrderCode(),
                    replyText
            );
            zaloStatus = zaloRes.status();
            zaloDeepLink = zaloRes.deepLink();
            zaloFormattedMessage = zaloRes.formattedMessage();
            normalizedZaloPhone = zaloRes.normalizedPhone();
        }

        // Dispatch Direct In-App Chat
        String chatStatus = "NOT_SENT";
        UUID chatConversationId = null;
        UUID chatMessageId = null;
        if (requestedChannels.contains("IN_APP_CHAT")) {
            if (customerSupportChatService == null) {
                chatStatus = "FAILED";
            } else {
                CustomerSupportChatService.ChatDispatchResult chatRes = customerSupportChatService
                        .pushFeedbackReplyToCustomerChat(
                                feedback.getCustomerId(),
                                staffUserId,
                                feedback.getOrderCode(),
                                feedback.getTypeName(),
                                replyText
                        );
                chatConversationId = chatRes.conversationId();
                chatMessageId = chatRes.messageId();
                chatStatus = chatRes.sent() ? "SENT" : "FAILED";
            }
        }

        // Persist reply timeline entry
        if (feedbackReplyRepository != null) {
            CustomerFeedbackReply replyEntry = CustomerFeedbackReply.builder()
                    .feedbackId(feedback.getId())
                    .senderType("STAFF")
                    .senderUserId(staffUserId)
                    .senderName(replierName)
                    .message(replyText)
                    .channels(String.join(",", requestedChannels))
                    .emailRecipient(requestedChannels.contains("EMAIL") ? targetEmail : null)
                    .emailStatus(emailStatus)
                    .emailError(emailError)
                    .zaloPhone(requestedChannels.contains("ZALO") ? (normalizedZaloPhone != null ? normalizedZaloPhone : targetPhone) : null)
                    .zaloStatus(zaloStatus)
                    .zaloDeepLink(zaloDeepLink)
                    .chatConversationId(chatConversationId)
                    .chatMessageId(chatMessageId)
                    .chatStatus(chatStatus)
                    .build();
            feedbackReplyRepository.save(replyEntry);
        }

        // Maintain latest reply fields on parent feedback for backwards compatibility
        feedback.setReply(replyText);
        feedback.setReplyAt(Instant.now());
        feedback.setRepliedBy(replierName);
        feedback.setLastReplyChannels(String.join(",", requestedChannels));

        feedback = feedbackRepository.save(feedback);

        notifyCustomerFeedbackUpdate(
                feedback,
                "Phản hồi CSKH cho " + feedback.getOrderCode(),
                replyText.length() > 140 ? replyText.substring(0, 140) + "…" : replyText
        );

        List<CustomerFeedbackReply> allReplies = loadRepliesForFeedback(feedback.getId());
        return mapToResponse(feedback, allReplies, zaloDeepLink, zaloFormattedMessage);
    }

    @Transactional
    public CustomerFeedbackResponse retryReplyEmail(UUID feedbackId, UUID replyId, String overrideEmail) {
        if (feedbackReplyRepository == null) {
            throw new BusinessException("Lịch sử phản hồi chưa sẵn sàng", 500);
        }
        CustomerFeedback feedback = feedbackRepository.findByIdAndIsDeletedFalse(feedbackId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy phản hồi: " + feedbackId));
        CustomerFeedbackReply reply = feedbackReplyRepository.findByIdAndFeedbackIdAndIsDeletedFalse(replyId, feedbackId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy lượt phản hồi: " + replyId));

        String recipient = trimToNull(overrideEmail);
        if (recipient == null) {
            recipient = trimToNull(reply.getEmailRecipient());
        }
        if (recipient == null) {
            recipient = resolveCustomerEmail(feedback, null);
        }
        if (recipient == null) {
            throw new BusinessException("Khách hàng chưa có địa chỉ Email để gửi lại", 400);
        }

        if (customerEmailService == null || !customerEmailService.isConfigured()) {
            throw new BusinessException("Máy chủ chưa cấu hình SMTP Email (MAIL_USERNAME / MAIL_PASSWORD)", 503);
        }

        CustomerEmailService.EmailDeliveryResult res = customerEmailService.sendFeedbackReplyEmail(
                recipient,
                feedback.getCustomerName(),
                feedback.getOrderCode(),
                feedback.getTypeName(),
                reply.getMessage(),
                reply.getSenderName(),
                feedback.getStatusName()
        );
        reply.setEmailRecipient(recipient);
        reply.setEmailStatus(res.sent() ? "SENT" : "FAILED");
        reply.setEmailError(res.error());
        if (!reply.getChannels().contains("EMAIL")) {
            reply.setChannels(reply.getChannels() + ",EMAIL");
        }
        feedbackReplyRepository.save(reply);

        if (!StringUtils.hasText(feedback.getCustomerEmail())) {
            feedback.setCustomerEmail(recipient);
            feedbackRepository.save(feedback);
        }

        if (!res.sent()) {
            throw new BusinessException("Gửi lại email thất bại: " + (res.error() != null ? res.error() : "Lỗi SMTP"), 502);
        }

        return mapToResponse(feedback, loadRepliesForFeedback(feedback.getId()), null, null);
    }

    @Transactional
    public CustomerFeedbackResponse updateStatus(UUID id, String status) {
        CustomerFeedback feedback = feedbackRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy phản hồi: " + id));

        applyStatus(feedback, status);
        feedback = feedbackRepository.save(feedback);

        notifyCustomerFeedbackUpdate(
                feedback,
                "Cập nhật trạng thái phản hồi (" + feedback.getOrderCode() + ")",
                "Yêu cầu của bạn đã chuyển sang trạng thái: " + feedback.getStatusName()
        );
        return mapToResponse(feedback, loadRepliesForFeedback(feedback.getId()), null, null);
    }

    private void applyStatus(CustomerFeedback feedback, String status) {
        feedback.setStatus(status);
        if ("RESOLVED".equalsIgnoreCase(status)) {
            feedback.setStatusName("Đã giải quyết");
        } else if ("PENDING".equalsIgnoreCase(status)) {
            feedback.setStatusName("Chờ tiếp nhận");
        } else {
            feedback.setStatusName("Đang xử lý");
        }
    }

    private List<String> resolveReplyChannels(List<String> rawChannels) {
        LinkedHashSet<String> set = new LinkedHashSet<>();
        set.add("PORTAL");
        if (rawChannels != null) {
            for (String ch : rawChannels) {
                if (!StringUtils.hasText(ch)) continue;
                String normalized = ch.trim().toUpperCase(Locale.ROOT);
                if (ALLOWED_CHANNELS.contains(normalized)) {
                    set.add(normalized);
                }
            }
        }
        return new ArrayList<>(set);
    }

    private String normalizeChannel(String raw, String fallback) {
        if (!StringUtils.hasText(raw)) return fallback;
        String upper = raw.trim().toUpperCase(Locale.ROOT);
        return ALLOWED_CHANNELS.contains(upper) ? upper : fallback;
    }

    private String resolveCustomerEmail(CustomerFeedback feedback, String overrideEmail) {
        String custom = trimToNull(overrideEmail);
        if (custom != null) return custom;
        if (StringUtils.hasText(feedback.getCustomerEmail())) return feedback.getCustomerEmail().trim();
        if (feedback.getCustomerId() != null) {
            Customer customer = customerRepository.findByIdAndIsDeletedFalse(feedback.getCustomerId()).orElse(null);
            if (customer != null && StringUtils.hasText(customer.getEmail())) {
                return customer.getEmail().trim();
            }
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(feedback.getCustomerId());
            for (CustomerAccount acc : accounts) {
                if (StringUtils.hasText(acc.getEmail())) {
                    return acc.getEmail().trim();
                }
            }
        }
        return null;
    }

    private String resolveCustomerPhone(CustomerFeedback feedback, String overridePhone) {
        String custom = trimToNull(overridePhone);
        if (custom != null) return custom;
        if (StringUtils.hasText(feedback.getCustomerPhone())) return feedback.getCustomerPhone().trim();
        if (feedback.getCustomerId() != null) {
            Customer customer = customerRepository.findByIdAndIsDeletedFalse(feedback.getCustomerId()).orElse(null);
            if (customer != null && StringUtils.hasText(customer.getPhone())) {
                return customer.getPhone().trim();
            }
        }
        return null;
    }

    private String trimToNull(String value) {
        return StringUtils.hasText(value) ? value.trim() : null;
    }

    private List<CustomerFeedbackReply> loadRepliesForFeedback(UUID feedbackId) {
        if (feedbackReplyRepository == null || feedbackId == null) {
            return List.of();
        }
        return feedbackReplyRepository.findByFeedbackIdAndIsDeletedFalseOrderByCreatedAtAsc(feedbackId);
    }

    private Page<CustomerFeedbackResponse> mapPageWithReplies(Page<CustomerFeedback> page) {
        List<UUID> ids = page.getContent().stream().map(CustomerFeedback::getId).toList();
        Map<UUID, List<CustomerFeedbackReply>> repliesMap = new HashMap<>();
        if (feedbackReplyRepository != null && !ids.isEmpty()) {
            for (CustomerFeedbackReply r : feedbackReplyRepository.findByFeedbackIdInAndIsDeletedFalseOrderByCreatedAtAsc(ids)) {
                repliesMap.computeIfAbsent(r.getFeedbackId(), k -> new ArrayList<>()).add(r);
            }
        }
        return page.map(f -> mapToResponse(f, repliesMap.getOrDefault(f.getId(), List.of()), null, null));
    }

    private void notifyStaffNewFeedback(CustomerFeedback feedback) {
        if (notificationService == null) {
            return;
        }
        try {
            String prefix = feedback.isUrgent() ? "[Khẩn cấp] " : "";
            String title = prefix + feedback.getTypeName() + " — " + feedback.getCustomerName();
            String content = feedback.getContent() != null ? feedback.getContent() : "";
            String body = feedback.getOrderCode() + ": " + (content.length() > 140 ? content.substring(0, 140) + "…" : content);
            notificationService.sendToRoles(
                    List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER),
                    NotificationType.CUSTOMER_FEEDBACK_CREATED,
                    title,
                    body,
                    "CUSTOMER_FEEDBACK",
                    feedback.getId().toString(),
                    true
            );
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo phản hồi mới {}: {}", feedback.getId(), ex.getMessage());
        }
    }

    private void notifyCustomerFeedbackUpdate(CustomerFeedback feedback, String title, String body) {
        if (notificationService == null || feedback.getCustomerId() == null) {
            return;
        }
        try {
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(feedback.getCustomerId());
            for (CustomerAccount acc : accounts) {
                if (acc.isActive()) {
                    notificationService.sendToUser(
                            acc.getUserId(),
                            NotificationType.CUSTOMER_FEEDBACK_REPLIED,
                            title,
                            body,
                            "CUSTOMER_FEEDBACK",
                            feedback.getId().toString(),
                            true
                    );
                }
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo trả lời phản hồi {} cho khách hàng: {}", feedback.getId(), ex.getMessage());
        }
    }

    private CustomerFeedbackResponse mapToResponse(
            CustomerFeedback f,
            List<CustomerFeedbackReply> replies,
            String latestZaloDeepLink,
            String latestZaloMessage) {
        List<String> tagsList = f.getTags() != null && !f.getTags().isBlank()
                ? Arrays.stream(f.getTags().split(",")).map(String::trim).filter(s -> !s.isEmpty()).collect(Collectors.toList())
                : Collections.emptyList();

        List<String> imagesList = f.getImages() != null && !f.getImages().isBlank()
                ? Arrays.stream(f.getImages().split(",")).map(String::trim).filter(s -> !s.isEmpty()).collect(Collectors.toList())
                : Collections.emptyList();

        List<String> lastChannels = f.getLastReplyChannels() != null && !f.getLastReplyChannels().isBlank()
                ? Arrays.stream(f.getLastReplyChannels().split(",")).map(String::trim).filter(s -> !s.isEmpty()).collect(Collectors.toList())
                : Collections.emptyList();

        List<CustomerFeedbackReplyResponse> replyDtos = replies == null
                ? Collections.emptyList()
                : replies.stream().map(this::mapReplyToResponse).toList();

        String resolvedEmail = StringUtils.hasText(f.getCustomerEmail())
                ? f.getCustomerEmail()
                : resolveCustomerEmail(f, null);

        return CustomerFeedbackResponse.builder()
                .id(f.getId())
                .orderCode(f.getOrderCode())
                .customerId(f.getCustomerId())
                .customerName(f.getCustomerName())
                .customerPhone(f.getCustomerPhone())
                .customerEmail(resolvedEmail)
                .customerCode(f.getCustomerCode())
                .deviceModel(f.getDeviceModel())
                .rating(f.getRating())
                .type(f.getType())
                .typeName(f.getTypeName())
                .tags(tagsList)
                .content(f.getContent())
                .images(imagesList)
                .status(f.getStatus())
                .statusName(f.getStatusName())
                .reply(f.getReply())
                .replyAt(f.getReplyAt())
                .repliedBy(f.getRepliedBy())
                .preferredChannel(StringUtils.hasText(f.getPreferredChannel()) ? f.getPreferredChannel() : "IN_APP_CHAT")
                .lastReplyChannels(lastChannels)
                .replies(replyDtos)
                .latestZaloDeepLink(latestZaloDeepLink)
                .latestZaloMessage(latestZaloMessage)
                .isUrgent(f.isUrgent())
                .createdAt(f.getCreatedAt())
                .updatedAt(f.getUpdatedAt())
                .build();
    }

    private CustomerFeedbackReplyResponse mapReplyToResponse(CustomerFeedbackReply r) {
        List<String> channelList = r.getChannels() != null && !r.getChannels().isBlank()
                ? Arrays.stream(r.getChannels().split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList()
                : List.of("PORTAL");

        return CustomerFeedbackReplyResponse.builder()
                .id(r.getId())
                .feedbackId(r.getFeedbackId())
                .senderType(r.getSenderType())
                .senderUserId(r.getSenderUserId())
                .senderName(r.getSenderName())
                .message(r.getMessage())
                .channels(channelList)
                .emailRecipient(r.getEmailRecipient())
                .emailStatus(r.getEmailStatus())
                .emailError(r.getEmailError())
                .zaloPhone(r.getZaloPhone())
                .zaloStatus(r.getZaloStatus())
                .zaloDeepLink(r.getZaloDeepLink())
                .chatConversationId(r.getChatConversationId())
                .chatMessageId(r.getChatMessageId())
                .chatStatus(r.getChatStatus())
                .createdAt(r.getCreatedAt())
                .build();
    }
}
