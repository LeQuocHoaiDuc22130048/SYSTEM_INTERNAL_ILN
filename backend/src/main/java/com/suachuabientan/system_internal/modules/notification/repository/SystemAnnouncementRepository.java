package com.suachuabientan.system_internal.modules.notification.repository;

import com.suachuabientan.system_internal.modules.notification.entity.SystemAnnouncement;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SystemAnnouncementRepository extends JpaRepository<SystemAnnouncement, UUID> {
    List<SystemAnnouncement> findByIsDeletedFalseOrderByCreatedAtDesc();

    Optional<SystemAnnouncement> findByIdAndIsDeletedFalse(UUID id);
}
