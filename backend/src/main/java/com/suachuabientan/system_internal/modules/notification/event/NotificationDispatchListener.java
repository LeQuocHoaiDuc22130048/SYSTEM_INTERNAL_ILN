package com.suachuabientan.system_internal.modules.notification.event;

import com.suachuabientan.system_internal.config.AsyncConfig;
import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationResponse;
import com.suachuabientan.system_internal.modules.notification.service.FcmService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.util.List;

@Slf4j
@Component
@RequiredArgsConstructor
public class NotificationDispatchListener {

    private final SimpMessagingTemplate messagingTemplate;
    private final FcmService fcmService;

    @Async(AsyncConfig.NOTIFICATION_EXECUTOR)
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onNotificationDispatch(NotificationDispatchEvent event) {
        if (event == null) {
            return;
        }

        if (event.inAppNotifications() != null) {
            for (NotificationResponse response : event.inAppNotifications()) {
                try {
                    messagingTemplate.convertAndSendToUser(
                            response.recipientId().toString(),
                            "/queue/notifications",
                            response
                    );
                } catch (Exception ex) {
                    log.warn("Failed to publish STOMP notification id={} to user {}: {}",
                            response.id(), response.recipientId(), ex.getMessage());
                }
            }
        }

        List<String> tokens = event.fcmTokens();
        if (tokens != null && !tokens.isEmpty()) {
            if (tokens.size() == 1) {
                fcmService.sendToDevice(tokens.get(0), event.pushTitle(), event.pushBody(), event.pushData());
            } else {
                fcmService.sendToMultipleDevices(tokens, event.pushTitle(), event.pushBody(), event.pushData());
            }
        }
    }
}
