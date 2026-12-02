package com.suachuabientan.system_internal.modules.attendance.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;

import java.time.Instant;
import java.time.LocalTime;
import java.util.UUID;

@Entity
@Table(name = "work_schedule_configs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WorkScheduleConfig {
    public static final int SINGLETON_ID = 1;

    @Id
    @Column(name = "id", nullable = false)
    @Builder.Default
    private Integer id = SINGLETON_ID;

    @Column(name = "morning_start", nullable = false)
    @Builder.Default
    private LocalTime morningStart = LocalTime.of(8, 30);

    @Column(name = "morning_end", nullable = false)
    @Builder.Default
    private LocalTime morningEnd = LocalTime.of(12, 0);

    @Column(name = "afternoon_start", nullable = false)
    @Builder.Default
    private LocalTime afternoonStart = LocalTime.of(13, 30);

    @Column(name = "afternoon_end", nullable = false)
    @Builder.Default
    private LocalTime afternoonEnd = LocalTime.of(17, 30);

    @Column(name = "late_grace_minutes", nullable = false)
    @Builder.Default
    private Integer lateGraceMinutes = 15;

    @Column(name = "overtime_start", nullable = false)
    @Builder.Default
    private LocalTime overtimeStart = LocalTime.of(17, 30);

    @Column(name = "overtime_min_checkout", nullable = false)
    @Builder.Default
    private LocalTime overtimeMinCheckout = LocalTime.of(21, 0);

    @Column(name = "overtime_work_day_credit", nullable = false)
    @Builder.Default
    private Double overtimeWorkDayCredit = 1.5;

    @Column(name = "sunday_work_day_credit", nullable = false)
    @Builder.Default
    private Double sundayWorkDayCredit = 1.5;

    @Column(name = "standard_work_days", nullable = false)
    @Builder.Default
    private Double standardWorkDays = 26.0;

    @Column(name = "updated_at", nullable = false)
    @Builder.Default
    private Instant updatedAt = Instant.now();

    @Column(name = "updated_by")
    private UUID updatedBy;

    public static WorkScheduleConfig defaults() {
        return WorkScheduleConfig.builder()
                .id(SINGLETON_ID)
                .morningStart(LocalTime.of(8, 30))
                .morningEnd(LocalTime.of(12, 0))
                .afternoonStart(LocalTime.of(13, 30))
                .afternoonEnd(LocalTime.of(17, 30))
                .lateGraceMinutes(15)
                .overtimeStart(LocalTime.of(17, 30))
                .overtimeMinCheckout(LocalTime.of(21, 0))
                .overtimeWorkDayCredit(1.5)
                .sundayWorkDayCredit(1.5)
                .standardWorkDays(26.0)
                .updatedAt(Instant.now())
                .build();
    }
}
