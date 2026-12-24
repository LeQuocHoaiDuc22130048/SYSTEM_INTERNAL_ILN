package com.suachuabientan.system_internal.modules.notification.service;

import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.notification.entity.Notification;
import com.suachuabientan.system_internal.modules.notification.entity.NotificationTemplate;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.event.NotificationDispatchEvent;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationRepository;
import com.suachuabientan.system_internal.modules.notification.repository.NotificationTemplateRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class NotificationServiceOptimizationTest {

    @Test
    void renderTemplateUsesOriginalTitleAndFallsBackToOriginalBodyWhenBodyTemplateIsBlank() {
        NotificationRepository notifRepo = mock(NotificationRepository.class);
        UserRepository userRepo = mock(UserRepository.class);
        FcmService fcmService = mock(FcmService.class);
        SimpMessagingTemplate stomp = mock(SimpMessagingTemplate.class);
        NotificationTemplateRepository templateRepo = mock(NotificationTemplateRepository.class);
        ApplicationEventPublisher publisher = mock(ApplicationEventPublisher.class);

        NotificationService service = new NotificationService(notifRepo, userRepo, fcmService, stomp);
        service.setNotificationTemplateRepository(templateRepo);
        service.setEventPublisher(publisher);

        NotificationTemplate template = new NotificationTemplate();
        template.setType(NotificationType.ORDER_ASSIGNED);
        template.setEnabled(true);
        template.setPushEnabled(true);
        template.setTitleTemplate("[NEW] {{title}}");
        template.setBodyTemplate(""); // blank -> must fall back to originalBody, NOT rendered title!

        UUID userId = UUID.randomUUID();
        UserEntity user = new UserEntity();
        user.setId(userId);
        user.setDeviceToken("fcm-tok-1");

        when(templateRepo.findByTypeAndIsDeletedFalse(NotificationType.ORDER_ASSIGNED))
                .thenReturn(Optional.of(template));
        when(userRepo.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(user));
        when(notifRepo.save(any())).thenAnswer(inv -> {
            Notification n = inv.getArgument(0);
            n.setId(UUID.randomUUID());
            return n;
        });

        var response = service.sendToUser(userId, NotificationType.ORDER_ASSIGNED,
                "Don moi", "Noi dung chi tiet", "ORDER", "RO-1", true);

        assertEquals("[NEW] Don moi", response.title());
        assertEquals("Noi dung chi tiet", response.body());

        // Dispatched via ApplicationEventPublisher (AFTER_COMMIT), NOT synchronously inside tx
        ArgumentCaptor<NotificationDispatchEvent> eventCaptor = ArgumentCaptor.forClass(NotificationDispatchEvent.class);
        verify(publisher).publishEvent(eventCaptor.capture());
        verifyNoInteractions(stomp);
        verifyNoInteractions(fcmService);
        assertEquals(List.of("fcm-tok-1"), eventCaptor.getValue().fcmTokens());
    }

    @Test
    void sendToUsersBatchesDbQueriesAndPublishesSingleMulticastEvent() {
        NotificationRepository notifRepo = mock(NotificationRepository.class);
        UserRepository userRepo = mock(UserRepository.class);
        FcmService fcmService = mock(FcmService.class);
        SimpMessagingTemplate stomp = mock(SimpMessagingTemplate.class);
        ApplicationEventPublisher publisher = mock(ApplicationEventPublisher.class);

        NotificationService service = new NotificationService(notifRepo, userRepo, fcmService, stomp);
        service.setEventPublisher(publisher);

        UUID u1Id = UUID.randomUUID();
        UUID u2Id = UUID.randomUUID();
        UserEntity u1 = new UserEntity();
        u1.setId(u1Id);
        u1.setDeviceToken("tok-a");
        UserEntity u2 = new UserEntity();
        u2.setId(u2Id);
        u2.setDeviceToken("tok-b");

        when(userRepo.findAllById(any())).thenReturn(List.of(u1, u2));
        when(notifRepo.saveAll(any())).thenAnswer(inv -> {
            List<Notification> list = inv.getArgument(0);
            list.forEach(n -> n.setId(UUID.randomUUID()));
            return list;
        });

        var responses = service.sendToUsers(List.of(u1Id, u2Id, u1Id), NotificationType.ORDER_ASSIGNED,
                "Phan cong", "Ban duoc giao don", "ORDER", "RO-9", true);

        assertEquals(2, responses.size());
        verify(userRepo, times(1)).findAllById(any());
        verify(userRepo, never()).findByIdAndIsDeletedFalse(any());
        verify(notifRepo, times(1)).saveAll(any());

        ArgumentCaptor<NotificationDispatchEvent> captor = ArgumentCaptor.forClass(NotificationDispatchEvent.class);
        verify(publisher, times(1)).publishEvent(captor.capture());
        assertEquals(2, captor.getValue().inAppNotifications().size());
        assertEquals(List.of("tok-a", "tok-b"), captor.getValue().fcmTokens());
    }
}
