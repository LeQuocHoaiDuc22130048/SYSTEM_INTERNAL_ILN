package com.suachuabientan.system_internal.modules.attendance.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.attendance.dto.request.BatchScheduleRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.CreateScheduleRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateWorkScheduleConfigRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpsertHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkHolidayResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleConfigResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleResponse;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkHoliday;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkSchedule;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkScheduleConfig;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkHolidayRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleConfigRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleRepository;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class WorkScheduleService {
    private static final ZoneId BUSINESS_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");
    private static final int MAX_HOLIDAY_RANGE_DAYS = 31;
    private static final int MAX_SCHEDULE_RANGE_DAYS = 62;

    private final WorkScheduleConfigRepository configRepository;
    private final WorkHolidayRepository holidayRepository;
    private final WorkScheduleRepository workScheduleRepository;
    private final UserRepository userRepository;

    @Transactional(readOnly = true)
    public WorkScheduleConfig getActiveConfigEntity() {
        return configRepository.findById(WorkScheduleConfig.SINGLETON_ID)
                .orElseGet(WorkScheduleConfig::defaults);
    }

    @Transactional(readOnly = true)
    public WorkScheduleConfigResponse getConfig() {
        return toConfigResponse(getActiveConfigEntity());
    }

    @Transactional
    public WorkScheduleConfigResponse updateConfig(UpdateWorkScheduleConfigRequest request, UUID updatedBy) {
        validateConfig(request);
        WorkScheduleConfig config = configRepository.findById(WorkScheduleConfig.SINGLETON_ID)
                .orElseGet(WorkScheduleConfig::defaults);

        config.setId(WorkScheduleConfig.SINGLETON_ID);
        config.setMorningStart(request.morningStart());
        config.setMorningEnd(request.morningEnd());
        config.setAfternoonStart(request.afternoonStart());
        config.setAfternoonEnd(request.afternoonEnd());
        config.setLateGraceMinutes(request.lateGraceMinutes());
        config.setOvertimeStart(request.overtimeStart());
        config.setOvertimeMinCheckout(request.overtimeMinCheckout());
        config.setOvertimeWorkDayCredit(roundOneDecimal(request.overtimeWorkDayCredit()));
        config.setSundayWorkDayCredit(roundOneDecimal(request.sundayWorkDayCredit()));
        config.setStandardWorkDays(roundOneDecimal(request.standardWorkDays()));
        config.setUpdatedAt(Instant.now());
        config.setUpdatedBy(updatedBy);

        WorkScheduleConfig saved = configRepository.save(config);
        log.info("Updated work schedule config by {}: morning={}-{}, afternoon={}-{}, otStart={}, otMin={}",
                updatedBy, saved.getMorningStart(), saved.getMorningEnd(),
                saved.getAfternoonStart(), saved.getAfternoonEnd(),
                saved.getOvertimeStart(), saved.getOvertimeMinCheckout());
        return toConfigResponse(saved);
    }

    @Transactional(readOnly = true)
    public List<WorkHolidayResponse> getHolidays(Integer year, LocalDate from, LocalDate to) {
        List<WorkHoliday> holidays;
        if (from != null && to != null) {
            if (to.isBefore(from)) {
                throw new BusinessException("Ngày kết thúc phải sau hoặc bằng ngày bắt đầu");
            }
            holidays = holidayRepository.findByHolidayDateBetweenAndIsDeletedFalseOrderByHolidayDateAsc(from, to);
        } else if (year != null) {
            LocalDate start = LocalDate.of(year, 1, 1);
            LocalDate end = LocalDate.of(year, 12, 31);
            holidays = holidayRepository.findByHolidayDateBetweenAndIsDeletedFalseOrderByHolidayDateAsc(start, end);
        } else {
            holidays = holidayRepository.findByIsDeletedFalseOrderByHolidayDateAsc();
        }
        return holidays.stream().map(WorkScheduleService::toHolidayResponse).toList();
    }

    @Transactional
    public List<WorkHolidayResponse> createOrUpdateHolidays(UpsertHolidayRequest request, UUID actorId) {
        LocalDate fromDate = request.fromDate();
        LocalDate toDate = request.toDate() != null ? request.toDate() : fromDate;
        if (toDate.isBefore(fromDate)) {
            throw new BusinessException("Ngày kết thúc nghỉ lễ phải sau hoặc bằng ngày bắt đầu");
        }
        long days = ChronoUnit.DAYS.between(fromDate, toDate) + 1;
        if (days > MAX_HOLIDAY_RANGE_DAYS) {
            throw new BusinessException("Khoảng ngày nghỉ lễ tối đa " + MAX_HOLIDAY_RANGE_DAYS + " ngày mỗi lần tạo");
        }

        double credit = roundTwoDecimals(request.workDayCredit());
        double workedCredit = roundTwoDecimals(
                request.workedWorkDayCredit() != null ? request.workedWorkDayCredit() : Math.max(credit, 2.0));
        String cleanName = request.name().trim();
        String cleanNote = request.note() != null && !request.note().isBlank() ? request.note().trim() : null;

        List<WorkHolidayResponse> savedList = new ArrayList<>();
        for (LocalDate d = fromDate; !d.isAfter(toDate); d = d.plusDays(1)) {
            WorkHoliday holiday = holidayRepository.findByHolidayDateAndIsDeletedFalse(d)
                    .orElseGet(WorkHoliday::new);
            holiday.setHolidayDate(d);
            holiday.setName(cleanName);
            holiday.setWorkDayCredit(credit);
            holiday.setWorkedWorkDayCredit(workedCredit);
            holiday.setNote(cleanNote);
            holiday.setIsDeleted(false);
            holiday.setDeletedAt(null);
            holiday.setUpdatedBy(actorId);
            if (holiday.getId() == null) {
                holiday.setCreatedBy(actorId);
            }
            savedList.add(toHolidayResponse(holidayRepository.save(holiday)));
        }

        log.info("Upserted {} holiday date(s) ({}..{}) '{}' with workDayCredit={} by {}",
                savedList.size(), fromDate, toDate, cleanName, credit, actorId);
        return savedList;
    }

    @Transactional
    public WorkHolidayResponse updateHoliday(UUID id, UpdateHolidayRequest request, UUID actorId) {
        WorkHoliday holiday = holidayRepository.findById(id)
                .filter(h -> !Boolean.TRUE.equals(h.getIsDeleted()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy ngày lễ"));

        holidayRepository.findByHolidayDateAndIsDeletedFalse(request.holidayDate())
                .filter(existing -> !existing.getId().equals(id))
                .ifPresent(existing -> {
                    throw new BusinessException("Ngày " + request.holidayDate() + " đã được thiết lập là ngày lễ (" + existing.getName() + ")");
                });

        holiday.setHolidayDate(request.holidayDate());
        holiday.setName(request.name().trim());
        holiday.setWorkDayCredit(roundTwoDecimals(request.workDayCredit()));
        holiday.setWorkedWorkDayCredit(roundTwoDecimals(request.workedWorkDayCredit()));
        holiday.setNote(request.note() != null && !request.note().isBlank() ? request.note().trim() : null);
        holiday.setUpdatedBy(actorId);

        WorkHoliday saved = holidayRepository.save(holiday);
        log.info("Updated holiday id={} date={} name='{}' workDayCredit={} workedCredit={} by {}",
                id, saved.getHolidayDate(), saved.getName(), saved.getWorkDayCredit(), saved.getWorkedWorkDayCredit(), actorId);
        return toHolidayResponse(saved);
    }

    @Transactional
    public void deleteHoliday(UUID id, UUID actorId) {
        WorkHoliday holiday = holidayRepository.findById(id)
                .filter(h -> !Boolean.TRUE.equals(h.getIsDeleted()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy ngày lễ"));
        holiday.softDelete(actorId);
        holidayRepository.save(holiday);
        log.info("Deleted holiday id={} date={} by {}", id, holiday.getHolidayDate(), actorId);
    }

    @Transactional(readOnly = true)
    public List<WorkScheduleResponse> getSchedulesInRange(LocalDate from, LocalDate to, UUID employeeId) {
        LocalDate start = from != null ? from : LocalDate.now(BUSINESS_ZONE).withDayOfMonth(1);
        LocalDate end = to != null ? to : start.plusMonths(1).minusDays(1);
        if (end.isBefore(start)) {
            throw new BusinessException("Ngày kết thúc phải sau hoặc bằng ngày bắt đầu");
        }

        List<WorkSchedule> schedules = employeeId != null
                ? workScheduleRepository.findByEmployeeAndDateRange(employeeId, start, end)
                : workScheduleRepository.findByWorkDateBetween(start, end);

        Map<UUID, UserEntity> usersById = new HashMap<>();
        if (!schedules.isEmpty()) {
            userRepository.findAllById(schedules.stream().map(WorkSchedule::getEmployeeId).distinct().toList())
                    .forEach(u -> usersById.put(u.getId(), u));
        }

        return schedules.stream()
                .sorted(Comparator.comparing(WorkSchedule::getWorkDate)
                        .thenComparing(s -> {
                            UserEntity u = usersById.get(s.getEmployeeId());
                            return u != null && u.getFullName() != null ? u.getFullName() : "";
                        }))
                .map(s -> toScheduleResponse(s, usersById.get(s.getEmployeeId())))
                .toList();
    }

    @Transactional
    public WorkScheduleResponse createOrUpdateSchedule(CreateScheduleRequest request, UUID actorId) {
        UserEntity employee = userRepository.findByIdAndIsDeletedFalse(request.employeeId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy nhân viên: " + request.employeeId()));
        validateShiftTimes(
                request.shiftStart(),
                request.shiftEnd(),
                request.morningEnd(),
                request.afternoonStart(),
                request.overtimeStart(),
                request.overtimeMinCheckout());

        WorkSchedule schedule = upsertScheduleRow(
                request.employeeId(),
                request.workDate(),
                request.shiftStart(),
                request.shiftEnd(),
                request.morningEnd(),
                request.afternoonStart(),
                request.overtimeStart(),
                request.overtimeMinCheckout(),
                request.note(),
                actorId);
        return toScheduleResponse(schedule, employee);
    }

    @Transactional
    public List<WorkScheduleResponse> batchUpsertSchedules(BatchScheduleRequest request, UUID actorId) {
        LocalDate fromDate = request.fromDate();
        LocalDate toDate = request.toDate() != null ? request.toDate() : fromDate;
        if (toDate.isBefore(fromDate)) {
            throw new BusinessException("Ngày kết thúc phải sau hoặc bằng ngày bắt đầu");
        }
        long days = ChronoUnit.DAYS.between(fromDate, toDate) + 1;
        if (days > MAX_SCHEDULE_RANGE_DAYS) {
            throw new BusinessException("Khoảng thời gian áp dụng lịch làm việc tối đa " + MAX_SCHEDULE_RANGE_DAYS + " ngày");
        }
        validateShiftTimes(
                request.shiftStart(),
                request.shiftEnd(),
                request.morningEnd(),
                request.afternoonStart(),
                request.overtimeStart(),
                request.overtimeMinCheckout());

        boolean skipSundays = request.skipSundays() == null || Boolean.TRUE.equals(request.skipSundays());
        List<UUID> distinctEmployeeIds = request.employeeIds().stream().distinct().toList();
        Map<UUID, UserEntity> employees = new HashMap<>();
        for (UUID empId : distinctEmployeeIds) {
            UserEntity employee = userRepository.findByIdAndIsDeletedFalse(empId)
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy nhân viên: " + empId));
            employees.put(empId, employee);
        }

        List<WorkScheduleResponse> results = new ArrayList<>();
        for (UUID empId : distinctEmployeeIds) {
            UserEntity employee = employees.get(empId);
            for (LocalDate d = fromDate; !d.isAfter(toDate); d = d.plusDays(1)) {
                if (skipSundays && d.getDayOfWeek() == DayOfWeek.SUNDAY) {
                    continue;
                }
                WorkSchedule saved = upsertScheduleRow(
                        empId,
                        d,
                        request.shiftStart(),
                        request.shiftEnd(),
                        request.morningEnd(),
                        request.afternoonStart(),
                        request.overtimeStart(),
                        request.overtimeMinCheckout(),
                        request.note(),
                        actorId);
                results.add(toScheduleResponse(saved, employee));
            }
        }

        if (results.isEmpty()) {
            throw new BusinessException("Không có ngày làm việc nào được áp dụng trong khoảng đã chọn");
        }
        log.info("Batch upserted {} work schedule entries for {} employee(s) ({}..{}) by {}",
                results.size(), distinctEmployeeIds.size(), fromDate, toDate, actorId);
        return results;
    }

    @Transactional
    public void deleteSchedule(UUID id, UUID actorId) {
        WorkSchedule schedule = workScheduleRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy lịch làm việc"));
        schedule.softDelete(actorId);
        workScheduleRepository.save(schedule);
        log.info("Deleted custom work schedule id={} employeeId={} date={} by {}",
                id, schedule.getEmployeeId(), schedule.getWorkDate(), actorId);
    }

    private WorkSchedule upsertScheduleRow(
            UUID employeeId,
            LocalDate workDate,
            LocalTime shiftStart,
            LocalTime shiftEnd,
            LocalTime morningEnd,
            LocalTime afternoonStart,
            LocalTime overtimeStart,
            LocalTime overtimeMinCheckout,
            String note,
            UUID actorId) {
        WorkSchedule schedule = workScheduleRepository.findByEmployeeIdAndWorkDate(employeeId, workDate)
                .orElseGet(WorkSchedule::new);
        schedule.setEmployeeId(employeeId);
        schedule.setWorkDate(workDate);
        schedule.setShiftStart(shiftStart);
        schedule.setShiftEnd(shiftEnd);
        schedule.setMorningEnd(morningEnd);
        schedule.setAfternoonStart(afternoonStart);
        schedule.setOvertimeStart(overtimeStart);
        schedule.setOvertimeMinCheckout(overtimeMinCheckout);
        schedule.setNote(note != null && !note.isBlank() ? note.trim() : null);
        schedule.setIsDeleted(false);
        schedule.setDeletedAt(null);
        schedule.setUpdatedBy(actorId);
        if (schedule.getId() == null) {
            schedule.setCreatedBy(actorId);
        }
        return workScheduleRepository.save(schedule);
    }

    private void validateConfig(UpdateWorkScheduleConfigRequest req) {
        if (!req.morningEnd().isAfter(req.morningStart())) {
            throw new BusinessException("Giờ kết thúc ca sáng phải sau giờ bắt đầu ca sáng");
        }
        if (req.afternoonStart().isBefore(req.morningEnd())) {
            throw new BusinessException("Giờ bắt đầu ca chiều phải sau hoặc bằng giờ kết thúc ca sáng");
        }
        if (!req.afternoonEnd().isAfter(req.afternoonStart())) {
            throw new BusinessException("Giờ kết thúc ca chiều phải sau giờ bắt đầu ca chiều");
        }
        if (req.overtimeStart().isBefore(req.afternoonStart())) {
            throw new BusinessException("Giờ bắt đầu tính OT không được sớm hơn giờ bắt đầu ca chiều");
        }
        if (req.overtimeMinCheckout().isBefore(req.overtimeStart())) {
            throw new BusinessException("Mốc giờ ra tối thiểu tính OT phải sau hoặc bằng giờ bắt đầu tính OT");
        }
    }

    private void validateShiftTimes(
            LocalTime shiftStart,
            LocalTime shiftEnd,
            LocalTime morningEnd,
            LocalTime afternoonStart,
            LocalTime overtimeStart,
            LocalTime overtimeMinCheckout) {
        if (!shiftEnd.isAfter(shiftStart)) {
            throw new BusinessException("Giờ kết thúc ca phải sau giờ bắt đầu ca");
        }
        if (morningEnd != null && (!morningEnd.isAfter(shiftStart) || !morningEnd.isBefore(shiftEnd))) {
            throw new BusinessException("Giờ kết thúc ca sáng phải nằm trong khung giờ làm việc");
        }
        if (afternoonStart != null && (!afternoonStart.isAfter(shiftStart) || !afternoonStart.isBefore(shiftEnd))) {
            throw new BusinessException("Giờ bắt đầu ca chiều phải nằm trong khung giờ làm việc");
        }
        if (morningEnd != null && afternoonStart != null && afternoonStart.isBefore(morningEnd)) {
            throw new BusinessException("Giờ bắt đầu ca chiều phải sau hoặc bằng giờ kết thúc ca sáng");
        }
        if (overtimeStart != null && overtimeMinCheckout != null && overtimeMinCheckout.isBefore(overtimeStart)) {
            throw new BusinessException("Mốc giờ ra tối thiểu tính OT phải sau hoặc bằng giờ bắt đầu tính OT");
        }
    }

    public static WorkScheduleConfigResponse toConfigResponse(WorkScheduleConfig config) {
        WorkScheduleConfig c = config != null ? config : WorkScheduleConfig.defaults();
        String summary = String.format("Ca hành chính (Sáng: %s - %s, Chiều: %s - %s)",
                HH_MM.format(c.getMorningStart()),
                HH_MM.format(c.getMorningEnd()),
                HH_MM.format(c.getAfternoonStart()),
                HH_MM.format(c.getAfternoonEnd()));
        return new WorkScheduleConfigResponse(
                HH_MM.format(c.getMorningStart()),
                HH_MM.format(c.getMorningEnd()),
                HH_MM.format(c.getAfternoonStart()),
                HH_MM.format(c.getAfternoonEnd()),
                c.getLateGraceMinutes(),
                HH_MM.format(c.getOvertimeStart()),
                HH_MM.format(c.getOvertimeMinCheckout()),
                c.getOvertimeWorkDayCredit(),
                c.getSundayWorkDayCredit(),
                c.getStandardWorkDays(),
                summary,
                c.getUpdatedAt()
        );
    }

    public static WorkHolidayResponse toHolidayResponse(WorkHoliday holiday) {
        return new WorkHolidayResponse(
                holiday.getId(),
                holiday.getHolidayDate(),
                holiday.getName(),
                holiday.getWorkDayCredit(),
                holiday.getWorkedWorkDayCredit(),
                holiday.getNote()
        );
    }

    public static WorkScheduleResponse toScheduleResponse(WorkSchedule schedule, UserEntity employee) {
        return new WorkScheduleResponse(
                schedule.getId(),
                schedule.getEmployeeId(),
                employee != null ? employee.getFullName() : "Không xác định",
                employee != null ? employee.getEmployeeCode() : null,
                schedule.getWorkDate(),
                schedule.getShiftStart(),
                schedule.getShiftEnd(),
                schedule.getMorningEnd(),
                schedule.getAfternoonStart(),
                schedule.getOvertimeStart(),
                schedule.getOvertimeMinCheckout(),
                schedule.getNote()
        );
    }

    public static EffectiveDaySchedule resolveEffectiveSchedule(WorkScheduleConfig rawConfig, WorkSchedule customSchedule) {
        WorkScheduleConfig config = rawConfig != null ? rawConfig : WorkScheduleConfig.defaults();
        LocalTime shiftStart = customSchedule != null && customSchedule.getShiftStart() != null
                ? customSchedule.getShiftStart() : config.getMorningStart();
        LocalTime shiftEnd = customSchedule != null && customSchedule.getShiftEnd() != null
                ? customSchedule.getShiftEnd() : config.getAfternoonEnd();

        LocalTime morningEnd;
        if (customSchedule != null && customSchedule.getMorningEnd() != null) {
            morningEnd = customSchedule.getMorningEnd();
        } else if (config.getMorningEnd().isAfter(shiftStart) && config.getMorningEnd().isBefore(shiftEnd)) {
            morningEnd = config.getMorningEnd();
        } else {
            morningEnd = shiftStart.plusMinutes(Duration.between(shiftStart, shiftEnd).toMinutes() / 2);
        }

        LocalTime afternoonStart;
        if (customSchedule != null && customSchedule.getAfternoonStart() != null) {
            afternoonStart = customSchedule.getAfternoonStart();
        } else if (!config.getAfternoonStart().isBefore(morningEnd) && config.getAfternoonStart().isBefore(shiftEnd)) {
            afternoonStart = config.getAfternoonStart();
        } else {
            afternoonStart = morningEnd;
        }

        LocalTime overtimeStart;
        if (customSchedule != null && customSchedule.getOvertimeStart() != null) {
            overtimeStart = customSchedule.getOvertimeStart();
        } else if (customSchedule != null && !shiftEnd.equals(config.getAfternoonEnd())) {
            overtimeStart = shiftEnd;
        } else {
            overtimeStart = config.getOvertimeStart();
        }

        LocalTime overtimeMinCheckout = customSchedule != null && customSchedule.getOvertimeMinCheckout() != null
                ? customSchedule.getOvertimeMinCheckout() : config.getOvertimeMinCheckout();

        long lunchMinutes = Math.max(0L, Duration.between(morningEnd, afternoonStart).toMinutes());
        LocalTime afternoonCheckInCutoff;
        LocalTime morningCheckOutCutoff;
        if (lunchMinutes >= 60) {
            afternoonCheckInCutoff = morningEnd.plusMinutes(30);
            morningCheckOutCutoff = afternoonStart.minusMinutes(30);
        } else {
            LocalTime mid = morningEnd.plusMinutes(lunchMinutes / 2);
            afternoonCheckInCutoff = mid;
            morningCheckOutCutoff = mid;
        }

        return new EffectiveDaySchedule(
                shiftStart,
                morningEnd,
                afternoonStart,
                shiftEnd,
                overtimeStart,
                overtimeMinCheckout,
                config.getLateGraceMinutes(),
                lunchMinutes,
                afternoonCheckInCutoff,
                morningCheckOutCutoff,
                config.getOvertimeWorkDayCredit(),
                config.getSundayWorkDayCredit()
        );
    }

    public record EffectiveDaySchedule(
            LocalTime shiftStart,
            LocalTime morningEnd,
            LocalTime afternoonStart,
            LocalTime shiftEnd,
            LocalTime overtimeStart,
            LocalTime overtimeMinCheckout,
            int lateGraceMinutes,
            long lunchMinutes,
            LocalTime afternoonCheckInCutoff,
            LocalTime morningCheckOutCutoff,
            double overtimeWorkDayCredit,
            double sundayWorkDayCredit
    ) {
    }

    private static double roundOneDecimal(double val) {
        return Math.round(val * 10.0) / 10.0;
    }

    private static double roundTwoDecimals(double val) {
        return Math.round(val * 100.0) / 100.0;
    }
}
