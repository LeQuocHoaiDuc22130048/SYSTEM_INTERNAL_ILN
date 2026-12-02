package com.suachuabientan.system_internal.modules.attendance.dto.request;

import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public record BatchScheduleRequest(
        @NotEmpty List<UUID> employeeIds,
        @NotNull LocalDate fromDate,
        LocalDate toDate,
        Boolean skipSundays,
        @NotNull LocalTime shiftStart,
        @NotNull LocalTime shiftEnd,
        LocalTime morningEnd,
        LocalTime afternoonStart,
        LocalTime overtimeStart,
        LocalTime overtimeMinCheckout,
        String note
) {
}
