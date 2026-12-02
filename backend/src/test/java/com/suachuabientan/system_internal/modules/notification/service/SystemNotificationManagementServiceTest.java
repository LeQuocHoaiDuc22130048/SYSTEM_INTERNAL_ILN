package com.suachuabientan.system_internal.modules.notification.service;

import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationItemRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpdateNotificationTemplateRequest;
import com.suachuabientan.system_internal.modules.notification.dto.request.UpsertSystemAnnouncementRequest;
import com.suachuabientan.system_internal.modules.notification.dto.response.AdminNotificationItemResponse;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationResponse;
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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class SystemNotificationManagementServiceTest {

    @Mock
    private SystemAnnouncementRepository announcementRepository;
    @Mock
    private NotificationTemplateRepository templateRepository;
    @Mock
    private NotificationRepository notificationRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private NotificationService notificationService;
    @Mock
    private FcmService fcmService;
    @Mock
    private SimpMessagingTemplate messagingTemplate;

    private SystemNotificationManagementService service;

    @BeforeEach
    void setUp() {
        service = new SystemNotificationManagementService(
                announcementRepository,
                templateRepository,
                notificationRepository,
                userRepository,
                notificationService
        );
    }

    @Test
    void createAnnouncement_sendsToCustomerAudience_andTracksSentCount() {
        UUID adminId = UUID.randomUUID();
        UUID announcementId = UUID.randomUUID();
        UUID customerUserId = UUID.randomUUID();

        UserEntity customer = new UserEntity();
        customer.setId(customerUserId);
        customer.setRole(UserRole.CUSTOMER);
        customer.setStatus(UserStatus.ACTIVE);

        when(announcementRepository.save(any(SystemAnnouncement.class))).thenAnswer(inv -> {
            SystemAnnouncement a = inv.getArgument(0);
            if (a.getId() == null) {
                a.setId(announcementId);
            }
            return a;
        });
        when(userRepository.findByRoleInAndStatusAndIsDeletedFalse(List.of(UserRole.CUSTOMER), UserStatus.ACTIVE))
                .thenReturn(List.of(customer));
        when(notificationService.sendToUsers(
                eq(List.of(customerUserId)),
                eq(NotificationType.SYSTEM_ANNOUNCEMENT),
                eq("Thông báo lịch nghỉ lễ"),
                eq("Xưởng nghỉ lễ từ 30/04 đến 01/05."),
                eq(SystemNotificationManagementService.REF_TYPE_ANNOUNCEMENT),
                eq(announcementId.toString()),
                eq(true)))
                .thenReturn(List.of(new NotificationResponse(
                        UUID.randomUUID(), customerUserId, "SYSTEM_ANNOUNCEMENT",
                        "Thông báo lịch nghỉ lễ", "Xưởng nghỉ lễ từ 30/04 đến 01/05.",
                        "SYSTEM_ANNOUNCEMENT", announcementId.toString(), false, Instant.now()
                )));
        when(notificationRepository.countByRefTypeAndRefIdAndIsDeletedFalse(anyString(), anyString())).thenReturn(1L);
        when(notificationRepository.countByRefTypeAndRefIdAndIsReadTrueAndIsDeletedFalse(anyString(), anyString())).thenReturn(0L);

        UpsertSystemAnnouncementRequest req = new UpsertSystemAnnouncementRequest(
                "Thông báo lịch nghỉ lễ",
                "Xưởng nghỉ lễ từ 30/04 đến 01/05.",
                SystemAnnouncementAudience.CUSTOMERS,
                null,
                true,
                true
        );

        SystemAnnouncementResponse response = service.createAnnouncement(req, adminId, "admin");

        assertEquals(announcementId, response.id());
        assertEquals("SENT", response.status());
        assertEquals(1, response.sentCount());
        assertEquals(1L, response.deliveredCount());
        assertEquals(SystemAnnouncementAudience.CUSTOMERS, response.audience());
    }

    @Test
    void updateSentAnnouncement_syncsDeliveredNotifications() {
        UUID announcementId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();

        SystemAnnouncement existing = SystemAnnouncement.builder()
                .title("Tiêu đề cũ")
                .body("Nội dung cũ")
                .audience(SystemAnnouncementAudience.ALL)
                .pushEnabled(true)
                .status("SENT")
                .sentCount(5)
                .build();
        existing.setId(announcementId);

        when(announcementRepository.findByIdAndIsDeletedFalse(announcementId)).thenReturn(Optional.of(existing));
        when(announcementRepository.save(any(SystemAnnouncement.class))).thenAnswer(inv -> inv.getArgument(0));
        when(notificationRepository.countByRefTypeAndRefIdAndIsDeletedFalse(anyString(), anyString())).thenReturn(5L);
        when(notificationRepository.countByRefTypeAndRefIdAndIsReadTrueAndIsDeletedFalse(anyString(), anyString())).thenReturn(2L);

        UpsertSystemAnnouncementRequest req = new UpsertSystemAnnouncementRequest(
                "Tiêu đề đã chỉnh sửa",
                "Nội dung cập nhật mới nhất",
                SystemAnnouncementAudience.ALL,
                null,
                true,
                false
        );

        SystemAnnouncementResponse updated = service.updateAnnouncement(announcementId, req, adminId, "admin");

        assertEquals("Tiêu đề đã chỉnh sửa", updated.title());
        assertEquals("Nội dung cập nhật mới nhất", updated.body());
        verify(notificationRepository).updateContentByRef(
                eq(SystemNotificationManagementService.REF_TYPE_ANNOUNCEMENT),
                eq(announcementId.toString()),
                eq("Tiêu đề đã chỉnh sửa"),
                eq("Nội dung cập nhật mới nhất"),
                any(Instant.class)
        );
    }

    @Test
    void deleteAnnouncement_softDeletesAndRevokesDeliveredNotifications() {
        UUID announcementId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();

        SystemAnnouncement existing = SystemAnnouncement.builder()
                .title("Thông báo bảo trì")
                .body("Nội dung")
                .audience(SystemAnnouncementAudience.ALL)
                .status("SENT")
                .build();
        existing.setId(announcementId);

        when(announcementRepository.findByIdAndIsDeletedFalse(announcementId)).thenReturn(Optional.of(existing));
        when(announcementRepository.save(any(SystemAnnouncement.class))).thenAnswer(inv -> inv.getArgument(0));

        service.deleteAnnouncement(announcementId, adminId);

        assertTrue(existing.getIsDeleted());
        verify(notificationRepository).softDeleteByRef(
                eq(SystemNotificationManagementService.REF_TYPE_ANNOUNCEMENT),
                eq(announcementId.toString()),
                any(Instant.class)
        );
    }

    @Test
    void updateAndResetTemplate_modifiesAndRestoresDefaults() {
        UUID adminId = UUID.randomUUID();
        NotificationTemplate template = NotificationTemplate.builder()
                .type(NotificationType.QUOTATION_SENT)
                .category("CUSTOMER")
                .displayName("Gửi báo giá sửa chữa cho khách hàng")
                .description("Mô tả")
                .defaultTitleTemplate("{{title}}")
                .defaultBodyTemplate("{{body}}")
                .titleTemplate("{{title}}")
                .bodyTemplate("{{body}}")
                .enabled(true)
                .pushEnabled(true)
                .build();
        template.setId(UUID.randomUUID());

        when(templateRepository.findByIsDeletedFalseOrderByCategoryAscDisplayNameAsc()).thenReturn(List.of(template));
        when(templateRepository.findByTypeAndIsDeletedFalse(NotificationType.QUOTATION_SENT)).thenReturn(Optional.of(template));
        when(templateRepository.save(any(NotificationTemplate.class))).thenAnswer(inv -> inv.getArgument(0));
        when(notificationRepository.countByTypeAndIsDeletedFalse(NotificationType.QUOTATION_SENT)).thenReturn(12L);

        NotificationTemplateResponse updated = service.updateTemplate(
                NotificationType.QUOTATION_SENT,
                new UpdateNotificationTemplateRequest(
                        null,
                        null,
                        "[LikeNew] {{title}}",
                        "{{body}} — Vui lòng duyệt trên ứng dụng.",
                        true,
                        false
                ),
                adminId
        );

        assertEquals("[LikeNew] {{title}}", updated.titleTemplate());
        assertEquals("Bạn có báo giá mới cần xác nhận", updated.sampleTitle());
        assertEquals(12L, updated.totalSentCount());
        assertFalse(updated.pushEnabled());
        assertTrue(updated.customized());

        NotificationTemplateResponse reset = service.resetTemplate(NotificationType.QUOTATION_SENT, adminId);
        assertEquals("{{title}}", reset.titleTemplate());
        assertEquals("{{body}}", reset.bodyTemplate());
        assertTrue(reset.enabled());
        assertTrue(reset.pushEnabled());
        assertFalse(reset.customized());
    }

    @Test
    void notificationService_appliesCustomTemplateAndRespectsDisabledFlag() {
        NotificationService realNotificationService = new NotificationService(
                notificationRepository,
                userRepository,
                fcmService,
                messagingTemplate
        );
        realNotificationService.setNotificationTemplateRepository(templateRepository);

        UUID userId = UUID.randomUUID();
        UserEntity user = new UserEntity();
        user.setId(userId);
        user.setDeviceToken("fcm-token-123");

        NotificationTemplate customTemplate = NotificationTemplate.builder()
                .type(NotificationType.ORDER_COMPLETED)
                .titleTemplate("[LikeNew] {{title}}")
                .bodyTemplate("{{body}} (Mã: {{refId}})")
                .enabled(true)
                .pushEnabled(false)
                .build();

        when(templateRepository.findByTypeAndIsDeletedFalse(NotificationType.ORDER_COMPLETED))
                .thenReturn(Optional.of(customTemplate));
        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(user));
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> {
            Notification n = inv.getArgument(0);
            n.setId(UUID.randomUUID());
            return n;
        });

        NotificationResponse res = realNotificationService.sendToUser(
                userId,
                NotificationType.ORDER_COMPLETED,
                "Đơn đã hoàn thành",
                "Biến tần đã test tải xong",
                "REPAIR_ORDER",
                "RO-001",
                true
        );

        assertNotNull(res);
        ArgumentCaptor<Notification> captor = ArgumentCaptor.forClass(Notification.class);
        verify(notificationRepository).save(captor.capture());
        assertEquals("[LikeNew] Đơn đã hoàn thành", captor.getValue().getTitle());
        assertEquals("Biến tần đã test tải xong (Mã: RO-001)", captor.getValue().getBody());
        verify(fcmService, never()).sendToDevice(any(), any(), any(), any());

        // Now disable the template -> notification must be skipped
        customTemplate.setEnabled(false);
        NotificationResponse skipped = realNotificationService.sendToUser(
                userId,
                NotificationType.ORDER_COMPLETED,
                "Đơn đã hoàn thành",
                "Biến tần đã test tải xong",
                "REPAIR_ORDER",
                "RO-001",
                true
        );
        assertNull(skipped);
    }

    @Test
    void updateAndDeleteAnySystemNotificationItem_worksForLegacyNotifications() {
        UUID notifId = UUID.randomUUID();
        UUID recipientId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();

        Notification existing = Notification.builder()
                .recipientId(recipientId)
                .type(NotificationType.ORDER_STATUS_CHANGED)
                .title("Trạng thái đơn đã thay đổi")
                .body("Đơn RO-001 chuyển trạng thái.")
                .refType("REPAIR_ORDER")
                .refId("ord-1")
                .isRead(false)
                .build();
        existing.setId(notifId);

        UserEntity recipient = new UserEntity();
        recipient.setId(recipientId);
        recipient.setUsername("ktv01");
        recipient.setFullName("KTV Minh");
        recipient.setRole(UserRole.TECHNICIAN);

        when(notificationRepository.findByIdAndIsDeletedFalse(notifId)).thenReturn(Optional.of(existing));
        when(notificationRepository.save(any(Notification.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findByIdAndIsDeletedFalse(recipientId)).thenReturn(Optional.of(recipient));

        AdminNotificationItemResponse edited = service.updateNotificationItem(
                notifId,
                new UpdateNotificationItemRequest("Cập nhật mới đơn RO-001", "Nội dung đã được quản trị chỉnh sửa."),
                adminId
        );

        assertEquals("Cập nhật mới đơn RO-001", edited.title());
        assertEquals("Nội dung đã được quản trị chỉnh sửa.", edited.body());
        assertEquals("KTV Minh", edited.recipientName());
        assertEquals("Đơn sửa chữa chuyển trạng thái", edited.typeDisplayName());

        service.deleteNotificationItem(notifId, adminId);
        assertTrue(existing.getIsDeleted());
    }
}
