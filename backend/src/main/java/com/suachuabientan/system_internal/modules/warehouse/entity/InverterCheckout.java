package com.suachuabientan.system_internal.modules.warehouse.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.warehouse.enums.CheckoutStatus;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "inverter_checkouts")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class InverterCheckout extends BaseEntity {

    @Column(name = "inverter_item_id", nullable = false)
    private UUID inverterItemId;

    @Column(name = "taken_by", nullable = false)
    private UUID takenBy;

    @Column(name = "repair_order_id")
    private UUID repairOrderId;

    @Column(name = "taken_at", nullable = false)
    private Instant takenAt;

    @Column(name = "returned_at")
    private Instant returnedAt;

    @Column(length = 255)
    private String purpose;

    @Column(name = "customer_or_project", length = 255)
    private String customerOrProject;

    @Column(columnDefinition = "TEXT")
    private String notes;

    @Enumerated(EnumType.STRING)
    @Column(name = "checkout_status", nullable = false, length = 20)
    @Builder.Default
    private CheckoutStatus checkoutStatus = CheckoutStatus.OPEN;

    public boolean isActive() {
        return CheckoutStatus.OPEN.equals(this.checkoutStatus)
                && this.returnedAt == null
                && !Boolean.TRUE.equals(this.getIsDeleted());
    }
}
