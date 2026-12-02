package com.suachuabientan.system_internal.modules.attendance.repository;

import com.suachuabientan.system_internal.modules.attendance.entity.WorkHoliday;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface WorkHolidayRepository extends JpaRepository<WorkHoliday, UUID> {
    Optional<WorkHoliday> findByHolidayDateAndIsDeletedFalse(LocalDate holidayDate);

    List<WorkHoliday> findByHolidayDateBetweenAndIsDeletedFalseOrderByHolidayDateAsc(
            LocalDate from, LocalDate to);

    List<WorkHoliday> findByIsDeletedFalseOrderByHolidayDateAsc();
}
