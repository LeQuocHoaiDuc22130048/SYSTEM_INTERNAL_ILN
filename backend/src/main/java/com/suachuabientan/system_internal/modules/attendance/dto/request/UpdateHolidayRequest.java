package com.suachuabientan.system_internal.modules.attendance.dto.request;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public record UpdateHolidayRequest(
        @NotNull LocalDate holidayDate,
        @NotBlank @Size(max = 200) String name,
        @NotNull @DecimalMin("0.0") @DecimalMax("5.0") Double workDayCredit,
        @NotNull @DecimalMin("0.0") @DecimalMax("5.0") Double workedWorkDayCredit,
        String note
) {
}
