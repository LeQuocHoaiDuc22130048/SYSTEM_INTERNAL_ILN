package com.suachuabientan.system_internal.modules.attendance.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

import java.time.LocalDate;

@Entity
@Table(name = "work_holidays")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WorkHoliday extends BaseEntity {
    @Column(name = "holiday_date", nullable = false)
    private LocalDate holidayDate;

    @Column(name = "name", nullable = false, length = 200)
    private String name;

    @Column(name = "work_day_credit", nullable = false)
    @Builder.Default
    private Double workDayCredit = 1.0;

    @Column(name = "worked_work_day_credit", nullable = false)
    @Builder.Default
    private Double workedWorkDayCredit = 2.0;

    @Column(name = "note", columnDefinition = "TEXT")
    private String note;
}
