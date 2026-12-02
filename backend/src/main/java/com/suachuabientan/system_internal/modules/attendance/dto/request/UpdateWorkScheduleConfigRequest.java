package com.suachuabientan.system_internal.modules.attendance.dto.request;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

import java.time.LocalTime;

public record UpdateWorkScheduleConfigRequest(
        @NotNull LocalTime morningStart,
        @NotNull LocalTime morningEnd,
        @NotNull LocalTime afternoonStart,
        @NotNull LocalTime afternoonEnd,
        @NotNull @Min(0) @Max(180) Integer lateGraceMinutes,
        @NotNull LocalTime overtimeStart,
        @NotNull LocalTime overtimeMinCheckout,
        @NotNull @DecimalMin("0.0") @DecimalMax("5.0") Double overtimeWorkDayCredit,
        @NotNull @DecimalMin("0.0") @DecimalMax("5.0") Double sundayWorkDayCredit,
        @NotNull @DecimalMin("1.0") @DecimalMax("31.0") Double standardWorkDays
) {
}
