package com.suachuabientan.system_internal.modules.attendance.dto.response;

import java.time.Instant;

public record WorkScheduleConfigResponse(
        String morningStart,
        String morningEnd,
        String afternoonStart,
        String afternoonEnd,
        Integer lateGraceMinutes,
        String overtimeStart,
        String overtimeMinCheckout,
        Double overtimeWorkDayCredit,
        Double sundayWorkDayCredit,
        Double standardWorkDays,
        String shiftSummary,
        Instant updatedAt
) {
}
