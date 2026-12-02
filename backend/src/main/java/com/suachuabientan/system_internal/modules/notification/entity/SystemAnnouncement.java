package com.suachuabientan.system_internal.modules.notification.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.notification.enums.SystemAnnouncementAudience;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;

@Entity
@Table(name = "system_announcements")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SystemAnnouncement extends BaseEntity {

    @Column(nullable = false, length = 200)
    private String title;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String body;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    @Builder.Default
    private SystemAnnouncementAudience audience = SystemAnnouncementAudience.ALL;

    @Column(name = "target_roles", length = 255)
    private String targetRoles;

    @Column(name = "push_enabled", nullable = false)
    @Builder.Default
    private Boolean pushEnabled = true;

    @Column(nullable = false, length = 30)
    @Builder.Default
    private String status = "SENT";

    @Column(name = "sent_count", nullable = false)
    @Builder.Default
    private Integer sentCount = 0;

    @Column(name = "sent_at")
    private Instant sentAt;

    @Column(name = "created_by_name", length = 150)
    private String createdByName;

    @Column(name = "updated_by_name", length = 150)
    private String updatedByName;
}
