package com.suachuabientan.system_internal.modules.warehouse.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterTransferStatus;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "inverter_transfer_requests")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class InverterTransferRequest extends BaseEntity {

    @Column(name = "repair_order_id", nullable = false)
    private UUID repairOrderId;

    @Column(name = "order_code", nullable = false, length = 50)
    private String orderCode;

    @Column(name = "customer_id")
    private UUID customerId;

    @Column(name = "customer_name", length = 200)
    private String customerName;

    @Column(name = "customer_phone", length = 50)
    private String customerPhone;

    @Column(name = "received_date")
    private LocalDate receivedDate;

    @Column(name = "inverter_name", nullable = false, columnDefinition = "TEXT")
    private String inverterName;

    @Column(length = 100)
    private String brand;

    @Column(length = 120)
    private String model;

    @Column(name = "power_rating", length = 80)
    private String powerRating;

    @Column(name = "voltage_spec", length = 80)
    private String voltageSpec;

    @Column(name = "serial_number", length = 100)
    private String serialNumber;

    @Enumerated(EnumType.STRING)
    @Column(name = "condition_status", nullable = false, length = 30)
    @Builder.Default
    private InverterCondition conditionStatus = InverterCondition.REPAIRED;

    @Column(name = "target_location", length = 255)
    private String targetLocation;

    @Column(name = "target_location_id")
    private UUID targetLocationId;

    @Column(columnDefinition = "TEXT")
    private String reason;

    @Column(columnDefinition = "TEXT")
    private String note;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    @Builder.Default
    private InverterTransferStatus status = InverterTransferStatus.PENDING;

    @Column(name = "requested_by", nullable = false)
    private UUID requestedBy;

    @Column(name = "requested_at", nullable = false)
    @Builder.Default
    private Instant requestedAt = Instant.now();

    @Column(name = "reviewed_by")
    private UUID reviewedBy;

    @Column(name = "reviewed_at")
    private Instant reviewedAt;

    @Column(name = "review_note", columnDefinition = "TEXT")
    private String reviewNote;

    @Column(name = "created_inverter_id")
    private UUID createdInverterId;
}
