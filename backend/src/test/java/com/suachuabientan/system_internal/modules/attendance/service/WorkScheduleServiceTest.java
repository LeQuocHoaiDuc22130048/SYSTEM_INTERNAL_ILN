package com.suachuabientan.system_internal.modules.attendance.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.attendance.dto.request.BatchScheduleRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateWorkScheduleConfigRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpsertHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkHoliday;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkSchedule;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkScheduleConfig;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkHolidayRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleConfigRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleRepository;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class WorkScheduleServiceTest {

    @Mock
    private WorkScheduleConfigRepository configRepository;
    @Mock
    private WorkHolidayRepository holidayRepository;
    @Mock
    private WorkScheduleRepository workScheduleRepository;
    @Mock
    private UserRepository userRepository;

    private WorkScheduleService service;

    @BeforeEach
    void setUp() {
        service = new WorkScheduleService(configRepository, holidayRepository, workScheduleRepository, userRepository);
    }

    @Test
    void updateConfigSavesCustomAdministrativeAndOvertimeHours() {
        when(configRepository.findById(WorkScheduleConfig.SINGLETON_ID)).thenReturn(Optional.empty());
        when(configRepository.save(any(WorkScheduleConfig.class))).thenAnswer(inv -> inv.getArgument(0));

        UUID adminId = UUID.randomUUID();
        var req = new UpdateWorkScheduleConfigRequest(
                LocalTime.of(8, 0),
                LocalTime.of(11, 30),
                LocalTime.of(13, 0),
                LocalTime.of(17, 0),
                10,
                LocalTime.of(17, 30),
                LocalTime.of(20, 0),
                2.0,
                2.0,
                25.0
        );

        var res = service.updateConfig(req, adminId);

        assertEquals("08:00", res.morningStart());
        assertEquals("11:30", res.morningEnd());
        assertEquals("13:00", res.afternoonStart());
        assertEquals("17:00", res.afternoonEnd());
        assertEquals(10, res.lateGraceMinutes());
        assertEquals("17:30", res.overtimeStart());
        assertEquals("20:00", res.overtimeMinCheckout());
        assertEquals(2.0, res.overtimeWorkDayCredit());
        assertEquals(2.0, res.sundayWorkDayCredit());
        assertEquals(25.0, res.standardWorkDays());
        assertTrue(res.shiftSummary().contains("08:00 - 11:30"));
        verify(configRepository).save(any(WorkScheduleConfig.class));
    }

    @Test
    void updateConfigRejectsInvalidTimeOrdering() {
        var invalidLunch = new UpdateWorkScheduleConfigRequest(
                LocalTime.of(8, 30),
                LocalTime.of(12, 30),
                LocalTime.of(12, 0), // before morningEnd
                LocalTime.of(17, 30),
                15,
                LocalTime.of(17, 30),
                LocalTime.of(21, 0),
                1.5,
                1.5,
                26.0
        );
        assertThrows(BusinessException.class, () -> service.updateConfig(invalidLunch, UUID.randomUUID()));

        var invalidOt = new UpdateWorkScheduleConfigRequest(
                LocalTime.of(8, 30),
                LocalTime.of(12, 0),
                LocalTime.of(13, 30),
                LocalTime.of(17, 30),
                15,
                LocalTime.of(21, 0),
                LocalTime.of(20, 0), // min checkout before otStart
                1.5,
                1.5,
                26.0
        );
        assertThrows(BusinessException.class, () -> service.updateConfig(invalidOt, UUID.randomUUID()));
    }

    @Test
    void createAndUpdateHolidayAllowsCustomWorkDayCredit() {
        when(holidayRepository.findByHolidayDateAndIsDeletedFalse(any())).thenReturn(Optional.empty());
        when(holidayRepository.save(any(WorkHoliday.class))).thenAnswer(inv -> {
            WorkHoliday h = inv.getArgument(0);
            if (h.getId() == null) h.setId(UUID.randomUUID());
            return h;
        });

        UUID actorId = UUID.randomUUID();
        var created = service.createOrUpdateHolidays(
                new UpsertHolidayRequest(
                        LocalDate.of(2026, 4, 30),
                        LocalDate.of(2026, 5, 1),
                        "Lễ 30/4 - 1/5",
                        1.0,
                        2.5,
                        "Nghỉ lễ nguyên lương"
                ),
                actorId
        );

        assertEquals(2, created.size());
        assertEquals(LocalDate.of(2026, 4, 30), created.get(0).holidayDate());
        assertEquals(1.0, created.get(0).workDayCredit());
        assertEquals(2.5, created.get(0).workedWorkDayCredit());

        // Edit holiday work-day credit to 1.5
        WorkHoliday existing = WorkHoliday.builder()
                .holidayDate(LocalDate.of(2026, 4, 30))
                .name("Lễ 30/4 - 1/5")
                .workDayCredit(1.0)
                .workedWorkDayCredit(2.5)
                .build();
        UUID holidayId = UUID.randomUUID();
        existing.setId(holidayId);
        existing.setIsDeleted(false);

        when(holidayRepository.findById(holidayId)).thenReturn(Optional.of(existing));
        when(holidayRepository.findByHolidayDateAndIsDeletedFalse(LocalDate.of(2026, 4, 30)))
                .thenReturn(Optional.of(existing));

        var updated = service.updateHoliday(
                holidayId,
                new UpdateHolidayRequest(LocalDate.of(2026, 4, 30), "Giải phóng miền Nam", 1.5, 3.0, "Tăng hệ số"),
                actorId
        );

        assertEquals(1.5, updated.workDayCredit());
        assertEquals(3.0, updated.workedWorkDayCredit());
        assertEquals("Giải phóng miền Nam", updated.name());
    }

    @Test
    void batchUpsertSchedulesSkipsSundaysAndAppliesCustomShiftStartAndOt() {
        UUID empId = UUID.randomUUID();
        UserEntity emp = new UserEntity();
        emp.setId(empId);
        emp.setFullName("Nguyễn Văn A");
        emp.setEmployeeCode("NV-001");

        when(userRepository.findByIdAndIsDeletedFalse(empId)).thenReturn(Optional.of(emp));
        when(workScheduleRepository.findByEmployeeIdAndWorkDate(eq(empId), any())).thenReturn(Optional.empty());
        when(workScheduleRepository.save(any(WorkSchedule.class))).thenAnswer(inv -> {
            WorkSchedule ws = inv.getArgument(0);
            if (ws.getId() == null) ws.setId(UUID.randomUUID());
            return ws;
        });

        // 2026-06-06 (Sat), 2026-06-07 (Sun - skipped), 2026-06-08 (Mon)
        var req = new BatchScheduleRequest(
                List.of(empId),
                LocalDate.of(2026, 6, 6),
                LocalDate.of(2026, 6, 8),
                true,
                LocalTime.of(7, 30),
                LocalTime.of(16, 30),
                LocalTime.of(11, 30),
                LocalTime.of(13, 0),
                LocalTime.of(17, 0),
                LocalTime.of(19, 30),
                "Ca sớm dự án"
        );

        var saved = service.batchUpsertSchedules(req, UUID.randomUUID());
        assertEquals(2, saved.size());
        assertEquals(LocalDate.of(2026, 6, 6), saved.get(0).workDate());
        assertEquals(LocalDate.of(2026, 6, 8), saved.get(1).workDate());
        assertEquals(LocalTime.of(7, 30), saved.get(0).shiftStart());
        assertEquals(LocalTime.of(19, 30), saved.get(0).overtimeMinCheckout());
    }

    @Test
    void resolveEffectiveScheduleCombinesGlobalConfigAndPerEmployeeOverride() {
        WorkScheduleConfig cfg = WorkScheduleConfig.builder()
                .morningStart(LocalTime.of(8, 0))
                .morningEnd(LocalTime.of(11, 30))
                .afternoonStart(LocalTime.of(13, 0))
                .afternoonEnd(LocalTime.of(17, 0))
                .lateGraceMinutes(10)
                .overtimeStart(LocalTime.of(17, 30))
                .overtimeMinCheckout(LocalTime.of(20, 0))
                .overtimeWorkDayCredit(1.5)
                .sundayWorkDayCredit(2.0)
                .build();

        WorkSchedule custom = WorkSchedule.builder()
                .shiftStart(LocalTime.of(9, 0))
                .shiftEnd(LocalTime.of(18, 0))
                .overtimeMinCheckout(LocalTime.of(20, 30))
                .build();

        var eff = WorkScheduleService.resolveEffectiveSchedule(cfg, custom);
        assertEquals(LocalTime.of(9, 0), eff.shiftStart());
        assertEquals(LocalTime.of(18, 0), eff.shiftEnd());
        assertEquals(LocalTime.of(11, 30), eff.morningEnd());
        assertEquals(LocalTime.of(13, 0), eff.afternoonStart());
        assertEquals(90L, eff.lunchMinutes());
        assertEquals(LocalTime.of(18, 0), eff.overtimeStart());
        assertEquals(LocalTime.of(20, 30), eff.overtimeMinCheckout());
        assertEquals(10, eff.lateGraceMinutes());
    }
}
