package com.suachuabientan.system_internal.modules.repair.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;
import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "repair_workflow_steps")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RepairWorkflowStep extends BaseEntity {

    @Column(name = "step_key", nullable = false, length = 60)
    private String stepKey;

    @Column(nullable = false, length = 120)
    private String name;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Enumerated(EnumType.STRING)
    @Column(name = "step_type", nullable = false, length = 20)
    @Builder.Default
    private RepairWorkflowStepType stepType = RepairWorkflowStepType.MAIN;

    @Enumerated(EnumType.STRING)
    @Column(name = "mapped_status", nullable = false, length = 20)
    private RepairStatus mappedStatus;

    @Column(name = "display_order", nullable = false)
    @Builder.Default
    private Integer displayOrder = 1;

    @Column(nullable = false, length = 20)
    @Builder.Default
    private String color = "#3B82F6";

    @Column(nullable = false, length = 40)
    @Builder.Default
    private String icon = "wrench";

    @Column(nullable = false)
    @Builder.Default
    private Boolean active = true;

    @Column(name = "is_system", nullable = false)
    @Builder.Default
    private Boolean isSystem = false;
}
