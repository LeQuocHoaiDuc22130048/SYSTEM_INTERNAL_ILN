package com.suachuabientan.system_internal.modules.attendance.dto.response;

import java.time.LocalDate;
import java.util.UUID;

public record WorkHolidayResponse(
        UUID id,
        LocalDate holidayDate,
        String name,
        Double workDayCredit,
        Double workedWorkDayCredit,
        String note
) {
}
