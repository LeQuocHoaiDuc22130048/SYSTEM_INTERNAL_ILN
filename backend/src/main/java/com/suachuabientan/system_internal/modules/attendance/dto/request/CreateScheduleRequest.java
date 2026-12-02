package com.suachuabientan.system_internal.modules.attendance.dto.request;

import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

public record CreateScheduleRequest(
        @NotNull UUID employeeId,
        @NotNull LocalDate workDate,
        @NotNull LocalTime shiftStart,
        @NotNull LocalTime shiftEnd,
        LocalTime morningEnd,
        LocalTime afternoonStart,
        LocalTime overtimeStart,
        LocalTime overtimeMinCheckout,
        String note
) {
    public CreateScheduleRequest(
            UUID employeeId,
            LocalDate workDate,
            LocalTime shiftStart,
            LocalTime shiftEnd,
            String note) {
        this(employeeId, workDate, shiftStart, shiftEnd, null, null, null, null, note);
    }
}
