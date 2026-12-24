package com.suachuabientan.system_internal.modules.notification.service;

import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.*;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
public class FcmService {
    private static final int MAX_MULTICAST_BATCH = 500;

    private UserRepository userRepository;
    private TransactionTemplate transactionTemplate;

    @Autowired(required = false)
    public void setUserRepository(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Autowired(required = false)
    public void setTransactionTemplate(TransactionTemplate transactionTemplate) {
        this.transactionTemplate = transactionTemplate;
    }

    /**
     * Gửi push notification đến một thiết bị.
     */
    public void sendToDevice(String deviceToken, String title, String body,
                             Map<String, String> data) {
        if (deviceToken == null || deviceToken.isBlank()) {
            log.debug("Bỏ qua push — deviceToken trống");
            return;
        }

        if (!isFirebaseReady()) {
            log.warn("Firebase chưa được cấu hình — bỏ qua push notification: title={}", title);
            return;
        }

        try {
            Message.Builder messageBuilder = Message.builder()
                    .setToken(deviceToken)
                    .setNotification(Notification.builder()
                            .setTitle(title)
                            .setBody(body)
                            .build())
                    .setAndroidConfig(AndroidConfig.builder()
                            .setPriority(AndroidConfig.Priority.HIGH)
                            .setNotification(AndroidNotification.builder()
                                    .setSound("default")
                                    .setClickAction("FLUTTER_NOTIFICATION_CLICK")
                                    .setChannelId("system_inverter_notifications")
                                    .build())
                            .build())
                    .setApnsConfig(ApnsConfig.builder()
                            .setAps(Aps.builder()
                                    .setSound("default")
                                    .setBadge(1)
                                    .build())
                            .build());

            if (data != null && !data.isEmpty()) {
                messageBuilder.putAllData(data);
            }

            String messageId = FirebaseMessaging.getInstance()
                    .send(messageBuilder.build());

            log.debug("Push notification gửi thành công: messageId={}, title={}", messageId, title);

        } catch (FirebaseMessagingException e) {
            handleFcmException(e, deviceToken);
        } catch (Exception e) {
            log.error("Lỗi gửi push notification: {}", e.getMessage());
        }
    }

    /**
     * Gửi notification đến nhiều thiết bị cùng lúc (tự động chia lô tối đa 500 token/lần)
     * và tự động dọn dẹp các token hết hạn / đã gỡ app.
     */
    public void sendToMultipleDevices(List<String> deviceTokens,
                                      String title, String body,
                                      Map<String, String> data) {
        if (deviceTokens == null || deviceTokens.isEmpty()) return;
        if (!isFirebaseReady()) return;

        List<String> distinctTokens = deviceTokens.stream()
                .filter(t -> t != null && !t.isBlank())
                .distinct()
                .toList();
        if (distinctTokens.isEmpty()) return;

        List<String> invalidTokens = new ArrayList<>();

        for (int start = 0; start < distinctTokens.size(); start += MAX_MULTICAST_BATCH) {
            List<String> chunk = distinctTokens.subList(start, Math.min(start + MAX_MULTICAST_BATCH, distinctTokens.size()));
            try {
                MulticastMessage.Builder builder = MulticastMessage.builder()
                        .addAllTokens(chunk)
                        .setNotification(Notification.builder()
                                .setTitle(title)
                                .setBody(body)
                                .build())
                        .setAndroidConfig(AndroidConfig.builder()
                                .setPriority(AndroidConfig.Priority.HIGH)
                                .setNotification(AndroidNotification.builder()
                                        .setSound("default")
                                        .setClickAction("FLUTTER_NOTIFICATION_CLICK")
                                        .setChannelId("system_inverter_notifications")
                                        .build())
                                .build())
                        .setApnsConfig(ApnsConfig.builder()
                                .setAps(Aps.builder()
                                        .setSound("default")
                                        .setBadge(1)
                                        .build())
                                .build());

                if (data != null && !data.isEmpty()) {
                    builder.putAllData(data);
                }

                BatchResponse response = FirebaseMessaging.getInstance()
                        .sendEachForMulticast(builder.build());

                log.info("Multicast push batch ({} tokens): success={}, failure={}",
                        chunk.size(), response.getSuccessCount(), response.getFailureCount());

                if (response.getFailureCount() > 0) {
                    List<SendResponse> responses = response.getResponses();
                    for (int i = 0; i < responses.size() && i < chunk.size(); i++) {
                        SendResponse sendResponse = responses.get(i);
                        if (!sendResponse.isSuccessful() && sendResponse.getException() != null) {
                            MessagingErrorCode code = sendResponse.getException().getMessagingErrorCode();
                            if (isInvalidTokenError(code)) {
                                invalidTokens.add(chunk.get(i));
                            }
                        }
                    }
                }
            } catch (FirebaseMessagingException e) {
                log.error("Lỗi gửi multicast push: code={}, message={}",
                        e.getMessagingErrorCode(), e.getMessage());
            } catch (Exception e) {
                log.error("Lỗi gửi multicast push: {}", e.getMessage());
            }
        }

        if (!invalidTokens.isEmpty()) {
            cleanupInvalidTokens(invalidTokens);
        }
    }

    // ── Helpers ───────────────────────────────────────────────

    private boolean isFirebaseReady() {
        return !FirebaseApp.getApps().isEmpty();
    }

    private boolean isInvalidTokenError(MessagingErrorCode code) {
        return code == MessagingErrorCode.UNREGISTERED || code == MessagingErrorCode.INVALID_ARGUMENT;
    }

    private void handleFcmException(FirebaseMessagingException e, String deviceToken) {
        MessagingErrorCode code = e.getMessagingErrorCode();

        if (isInvalidTokenError(code)) {
            log.warn("FCM token không hợp lệ, tiến hành xoá khỏi DB: token={}...{}",
                    deviceToken.substring(0, Math.min(10, deviceToken.length())),
                    deviceToken.substring(Math.max(0, deviceToken.length() - 5)));
            cleanupInvalidTokens(List.of(deviceToken));
        } else {
            log.error("FCM error: code={}, message={}", code, e.getMessage());
        }
    }

    void cleanupInvalidTokens(List<String> invalidTokens) {
        if (userRepository == null || invalidTokens == null || invalidTokens.isEmpty()) {
            return;
        }
        try {
            int cleared;
            if (transactionTemplate != null) {
                Integer res = transactionTemplate.execute(status -> userRepository.clearDeviceTokens(invalidTokens));
                cleared = res != null ? res : 0;
            } else {
                cleared = userRepository.clearDeviceTokens(invalidTokens);
            }
            if (cleared > 0) {
                log.info("Đã dọn dẹp {} FCM device token không còn hợp lệ", cleared);
            }
        } catch (Exception ex) {
            log.warn("Không thể dọn dẹp FCM device token không hợp lệ: {}", ex.getMessage());
        }
    }
}
