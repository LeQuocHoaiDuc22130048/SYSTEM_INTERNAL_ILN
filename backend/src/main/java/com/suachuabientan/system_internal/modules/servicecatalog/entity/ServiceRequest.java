package com.suachuabientan.system_internal.modules.servicecatalog.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "service_requests")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class ServiceRequest extends BaseEntity {

    @Column(name = "request_code", nullable = false, unique = true, length = 30)
    private String requestCode;

    @Column(name = "customer_id", nullable = false)
    private UUID customerId;

    @Column(name = "customer_user_id")
    private UUID customerUserId;

    @Column(name = "customer_name", nullable = false, length = 150)
    private String customerName;

    @Column(name = "customer_phone", length = 30)
    private String customerPhone;

    @Column(name = "service_catalog_id")
    private UUID serviceCatalogId;

    @Column(name = "service_code", length = 60)
    private String serviceCode;

    @Column(name = "service_title", nullable = false, length = 200)
    private String serviceTitle;

    @Column(name = "equipment_scope", length = 300)
    private String equipmentScope;

    @Column(name = "preferred_schedule", length = 120)
    private String preferredSchedule;

    @Column(name = "service_address", length = 500)
    private String serviceAddress;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String notes;

    @Column(nullable = false, length = 20)
    @Builder.Default
    private String priority = "NORMAL";

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    @Builder.Default
    private ServiceRequestStatus status = ServiceRequestStatus.PENDING;

    @Column(name = "assigned_to")
    private UUID assignedTo;

    @Column(name = "assigned_to_name", length = 150)
    private String assignedToName;

    @Column(name = "handled_by")
    private UUID handledBy;

    @Column(name = "handled_by_name", length = 150)
    private String handledByName;

    @Column(name = "handled_at")
    private Instant handledAt;

    @Column(name = "admin_note", columnDefinition = "TEXT")
    private String adminNote;

    @Column(name = "rejection_reason", columnDefinition = "TEXT")
    private String rejectionReason;
}
