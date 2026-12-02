package com.suachuabientan.system_internal.modules.notification.repository;

import com.suachuabientan.system_internal.modules.notification.entity.NotificationTemplate;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface NotificationTemplateRepository extends JpaRepository<NotificationTemplate, UUID> {
    List<NotificationTemplate> findByIsDeletedFalseOrderByCategoryAscDisplayNameAsc();

    Optional<NotificationTemplate> findByTypeAndIsDeletedFalse(NotificationType type);
}
