package com.suachuabientan.system_internal.modules.warehouse.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;
import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "inverter_items")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class InverterItem extends BaseEntity {

    @Column(name = "qr_code", nullable = false, unique = true, length = 100)
    private String qrCode;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String name;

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
    private InverterCondition conditionStatus = InverterCondition.LIKENEW;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    @Builder.Default
    private InverterStatus status = InverterStatus.AVAILABLE;

    @Column(length = 255)
    private String location;

    @Column(name = "current_location_id")
    private UUID currentLocationId;

    @Column(name = "source_repair_order_id")
    private UUID sourceRepairOrderId;

    @Column(name = "source_order_code", length = 50)
    private String sourceOrderCode;

    @Column(name = "customer_id")
    private UUID customerId;

    @Column(name = "customer_name", length = 200)
    private String customerName;

    @Column(name = "customer_phone", length = 50)
    private String customerPhone;

    @Column(name = "received_date")
    private LocalDate receivedDate;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(columnDefinition = "TEXT")
    private String note;

    public boolean isAvailable() {
        return InverterStatus.AVAILABLE.equals(this.status) && !Boolean.TRUE.equals(this.getIsDeleted());
    }

    public boolean isCheckedOut() {
        return InverterStatus.CHECKED_OUT.equals(this.status);
    }
}
