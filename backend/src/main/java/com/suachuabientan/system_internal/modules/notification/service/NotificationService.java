package com.suachuabientan.system_internal.modules.notification.service;

import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationResponse;
import com.suachuabientan.system_internal.modules.notification.entity.Notification;
import com.suachuabientan.system_internal.modules.notification.entity.NotificationTemplate;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.event.NotificationDispatchEvent;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationRepository;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationTemplateRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class NotificationService {
    private final NotificationRepository notificationRepository;
    private final UserRepository userRepository;
    private final FcmService fcmService;
    private final SimpMessagingTemplate messagingTemplate;

    private NotificationTemplateRepository notificationTemplateRepository;
    private ApplicationEventPublisher eventPublisher;

    @Autowired(required = false)
    public void setNotificationTemplateRepository(NotificationTemplateRepository notificationTemplateRepository) {
        this.notificationTemplateRepository = notificationTemplateRepository;
    }

    @Autowired(required = false)
    public void setEventPublisher(ApplicationEventPublisher eventPublisher) {
        this.eventPublisher = eventPublisher;
    }

    @Transactional(readOnly = true)
    public Page<NotificationResponse> getMyNotifications(UUID recipientId, Pageable pageable) {
        return notificationRepository.findByRecipient(recipientId, pageable)
                .map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public long countUnread(UUID recipientId) {
        return notificationRepository.countUnread(recipientId);
    }

    @Transactional
    public NotificationResponse markAsRead(UUID notificationId, UUID recipientId) {
        Notification notification = notificationRepository
                .findByIdAndRecipientIdAndIsDeletedFalse(notificationId, recipientId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông báo: " + notificationId));

        notification.setIsRead(true);
        return toResponse(notificationRepository.save(notification));
    }

    @Transactional
    public long markAllAsRead(UUID recipientId) {
        long unreadBeforeUpdate = notificationRepository.countUnread(recipientId);
        notificationRepository.markAllAsRead(recipientId);
        return unreadBeforeUpdate;
    }

    @Transactional
    public void updateDeviceToken(UUID userId, String deviceToken) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + userId));
        user.setDeviceToken(deviceToken);
        userRepository.save(user);
    }

    @Transactional
    public void clearDeviceToken(UUID userId) {
        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người dùng: " + userId));
        user.setDeviceToken(null);
        userRepository.save(user);
    }

    @Transactional
    public NotificationResponse sendToUser(
            UUID recipientId,
            NotificationType type,
            String title,
            String body,
            String refType,
            String refId,
            boolean pushEnabled) {
        ResolvedContent resolved = resolveContent(type, title, body, refType, refId, pushEnabled);
        if (resolved == null) {
            log.debug("Notification type {} is disabled by admin template config; skipping user {}", type, recipientId);
            return null;
        }

        UserEntity recipient = userRepository.findByIdAndIsDeletedFalse(recipientId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy người nhận: " + recipientId));

        Notification notification = Notification.builder()
                .recipientId(recipientId)
                .type(type)
                .title(resolved.title())
                .body(resolved.body())
                .refType(refType)
                .refId(refId)
                .isRead(false)
                .build();

        Notification saved = notificationRepository.save(notification);
        NotificationResponse response = toResponse(saved);

        List<String> fcmTokens = (resolved.pushEnabled() && StringUtils.hasText(recipient.getDeviceToken()))
                ? List.of(recipient.getDeviceToken())
                : List.of();
        Map<String, String> pushData = Map.of(
                "notificationId", saved.getId().toString(),
                "type", type.name(),
                "refType", refType == null ? "" : refType,
                "refId", refId == null ? "" : refId
        );

        dispatchAfterCommit(List.of(response), fcmTokens, resolved.title(), resolved.body(), pushData);
        return response;
    }

    @Transactional
    public List<NotificationResponse> sendToUsers(
            Collection<UUID> recipientIds,
            NotificationType type,
            String title,
            String body,
            String refType,
            String refId,
            boolean pushEnabled) {
        if (recipientIds == null || recipientIds.isEmpty()) {
            return List.of();
        }

        ResolvedContent resolved = resolveContent(type, title, body, refType, refId, pushEnabled);
        if (resolved == null) {
            log.debug("Notification type {} is disabled by admin template config; skipping batch", type);
            return List.of();
        }

        List<UUID> distinctIds = new ArrayList<>(new LinkedHashSet<>(recipientIds));
        List<UserEntity> recipients = userRepository.findAllById(distinctIds).stream()
                .filter(user -> !Boolean.TRUE.equals(user.getIsDeleted()))
                .toList();
        if (recipients.isEmpty()) {
            return List.of();
        }

        List<Notification> toSave = recipients.stream()
                .map(user -> Notification.builder()
                        .recipientId(user.getId())
                        .type(type)
                        .title(resolved.title())
                        .body(resolved.body())
                        .refType(refType)
                        .refId(refId)
                        .isRead(false)
                        .build())
                .toList();

        List<Notification> savedList = notificationRepository.saveAll(toSave);
        List<NotificationResponse> responses = savedList.stream().map(this::toResponse).toList();

        List<String> fcmTokens = resolved.pushEnabled()
                ? recipients.stream()
                        .map(UserEntity::getDeviceToken)
                        .filter(StringUtils::hasText)
                        .distinct()
                        .toList()
                : List.of();

        Map<String, String> pushData = Map.of(
                "type", type.name(),
                "refType", refType == null ? "" : refType,
                "refId", refId == null ? "" : refId
        );

        dispatchAfterCommit(responses, fcmTokens, resolved.title(), resolved.body(), pushData);
        return responses;
    }

    private ResolvedContent resolveContent(
            NotificationType type,
            String title,
            String body,
            String refType,
            String refId,
            boolean pushEnabled) {
        String rawTitle = title == null ? "" : title;
        String rawBody = body == null ? "" : body;
        String effectiveTitle = rawTitle;
        String effectiveBody = rawBody;
        boolean effectivePush = pushEnabled;

        if (notificationTemplateRepository != null && type != NotificationType.SYSTEM_ANNOUNCEMENT) {
            Optional<NotificationTemplate> templateOpt = notificationTemplateRepository.findByTypeAndIsDeletedFalse(type);
            if (templateOpt.isPresent()) {
                NotificationTemplate template = templateOpt.get();
                if (!Boolean.TRUE.equals(template.getEnabled())) {
                    return null;
                }
                effectiveTitle = renderTemplate(template.getTitleTemplate(), rawTitle, rawTitle, rawBody, refType, refId, 200);
                effectiveBody = renderTemplate(template.getBodyTemplate(), rawBody, rawTitle, rawBody, refType, refId, 4000);
                effectivePush = pushEnabled && Boolean.TRUE.equals(template.getPushEnabled());
            }
        }
        return new ResolvedContent(effectiveTitle, effectiveBody, effectivePush);
    }

    private void dispatchAfterCommit(
            List<NotificationResponse> responses,
            List<String> fcmTokens,
            String title,
            String body,
            Map<String, String> pushData) {
        if (eventPublisher != null) {
            eventPublisher.publishEvent(new NotificationDispatchEvent(responses, fcmTokens, title, body, pushData));
            return;
        }
        // Fallback for unit tests instantiating NotificationService without ApplicationEventPublisher
        for (NotificationResponse response : responses) {
            publishInApp(response);
        }
        if (!fcmTokens.isEmpty()) {
            if (fcmTokens.size() == 1) {
                fcmService.sendToDevice(fcmTokens.get(0), title, body, pushData);
            } else {
                fcmService.sendToMultipleDevices(fcmTokens, title, body, pushData);
            }
        }
    }

    static String renderTemplate(
            String template,
            String fallbackValue,
            String originalTitle,
            String originalBody,
            String refType,
            String refId,
            int maxLength) {
        if (!StringUtils.hasText(template)) {
            String safeFallback = fallbackValue == null ? "" : fallbackValue;
            return safeFallback.length() > maxLength ? safeFallback.substring(0, maxLength) : safeFallback;
        }
        String rendered = template
                .replace("{{title}}", originalTitle == null ? "" : originalTitle)
                .replace("{{body}}", originalBody == null ? "" : originalBody)
                .replace("{{refType}}", refType == null ? "" : refType)
                .replace("{{refId}}", refId == null ? "" : refId)
                .trim();
        if (rendered.length() > maxLength) {
            return rendered.substring(0, maxLength);
        }
        return rendered;
    }

    /** Backwards-compatible overload for any direct caller/test */
    static String renderTemplate(
            String template,
            String originalTitle,
            String originalBody,
            String refType,
            String refId,
            int maxLength) {
        return renderTemplate(template, originalTitle, originalTitle, originalBody, refType, refId, maxLength);
    }

    @Transactional
    public List<NotificationResponse> sendToRoles(
            Collection<UserRole> roles,
            NotificationType type,
            String title,
            String body,
            String refType,
            String refId,
            boolean pushEnabled) {
        List<UUID> recipientIds = userRepository
                .findByRoleInAndStatusAndIsDeletedFalse(roles, UserStatus.ACTIVE)
                .stream()
                .map(UserEntity::getId)
                .toList();

        return sendToUsers(recipientIds, type, title, body, refType, refId, pushEnabled);
    }

    private void publishInApp(NotificationResponse response) {
        messagingTemplate.convertAndSendToUser(
                response.recipientId().toString(),
                "/queue/notifications",
                response);
    }

    private NotificationResponse toResponse(Notification notification) {
        return new NotificationResponse(
                notification.getId(),
                notification.getRecipientId(),
                notification.getType().name(),
                notification.getTitle(),
                notification.getBody(),
                notification.getRefType(),
                notification.getRefId(),
                notification.getIsRead(),
                notification.getCreatedAt()
        );
    }

    private record ResolvedContent(String title, String body, boolean pushEnabled) {}
}
