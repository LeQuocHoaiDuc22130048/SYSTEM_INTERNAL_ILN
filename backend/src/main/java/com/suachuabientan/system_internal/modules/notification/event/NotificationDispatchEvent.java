package com.suachuabientan.system_internal.modules.notification.event;

import com.suachuabientan.system_internal.modules.notification.dto.response.NotificationResponse;

import java.util.List;
import java.util.Map;

/**
 * Published inside a DB transaction and consumed asynchronously AFTER_COMMIT so
 * WebSocket STOMP frames and blocking Firebase FCM HTTP calls never hold open
 * HikariCP connections or fire for rolled-back transactions.
 */
public record NotificationDispatchEvent(
        List<NotificationResponse> inAppNotifications,
        List<String> fcmTokens,
        String pushTitle,
        String pushBody,
        Map<String, String> pushData
) {}
