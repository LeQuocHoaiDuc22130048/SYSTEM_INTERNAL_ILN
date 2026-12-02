package com.suachuabientan.system_internal.modules.notification.repository;

import com.suachuabientan.system_internal.modules.notification.entity.Notification;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface NotificationRepository extends JpaRepository<Notification, UUID>, JpaSpecificationExecutor<Notification> {
    /**
     * Danh sách thông báo của user — mới nhất trước.
     */
    @Query(value = """
            SELECT * FROM notifications n
            WHERE n.recipient_id = :recipientId
              AND n.is_deleted = false
            ORDER BY n.created_at DESC
            """,
            countQuery = """
            SELECT COUNT(*) FROM notifications n
            WHERE n.recipient_id = :recipientId
              AND n.is_deleted = false
            """,
            nativeQuery = true)
    Page<Notification> findByRecipient(
            @Param("recipientId") UUID recipientId,
            Pageable pageable);

    /**
     * Đếm thông báo chưa đọc — hiển thị badge.
     */
    @Query("""
            SELECT COUNT(n) FROM Notification n
            WHERE n.recipientId = :recipientId
              AND n.isRead = false
              AND n.isDeleted = false
            """)
    long countUnread(@Param("recipientId") UUID recipientId);

    /**
     * Đánh dấu một thông báo đã đọc.
     */
    @Modifying
    @Query("""
            UPDATE Notification n
            SET n.isRead = true
            WHERE n.id = :id
              AND n.recipientId = :recipientId
              AND n.isDeleted = false
            """)
    void markAsRead(@Param("id") UUID id, @Param("recipientId") UUID recipientId);

    /**
     * Đánh dấu tất cả thông báo của user đã đọc.
     */
    @Modifying
    @Query("""
            UPDATE Notification n
            SET n.isRead = true
            WHERE n.recipientId = :recipientId
              AND n.isRead = false
              AND n.isDeleted = false
            """)
    void markAllAsRead(@Param("recipientId") UUID recipientId);

    Optional<Notification> findByIdAndRecipientIdAndIsDeletedFalse(UUID id, UUID recipientId);

    @Modifying
    @Query("""
            UPDATE Notification n
            SET n.title = :title,
                n.body = :body,
                n.updatedAt = :updatedAt
            WHERE n.refType = :refType
              AND n.refId = :refId
              AND n.isDeleted = false
            """)
    int updateContentByRef(
            @Param("refType") String refType,
            @Param("refId") String refId,
            @Param("title") String title,
            @Param("body") String body,
            @Param("updatedAt") Instant updatedAt);

    @Modifying
    @Query("""
            UPDATE Notification n
            SET n.isDeleted = true,
                n.deletedAt = :deletedAt,
                n.updatedAt = :deletedAt
            WHERE n.refType = :refType
              AND n.refId = :refId
              AND n.isDeleted = false
            """)
    int softDeleteByRef(
            @Param("refType") String refType,
            @Param("refId") String refId,
            @Param("deletedAt") Instant deletedAt);

    long countByRefTypeAndRefIdAndIsDeletedFalse(String refType, String refId);

    long countByRefTypeAndRefIdAndIsReadTrueAndIsDeletedFalse(String refType, String refId);

    long countByTypeAndIsDeletedFalse(NotificationType type);

    Optional<Notification> findByIdAndIsDeletedFalse(UUID id);
}
