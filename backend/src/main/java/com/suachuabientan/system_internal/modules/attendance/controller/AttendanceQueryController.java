package com.suachuabientan.system_internal.modules.attendance.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkHolidayResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleConfigResponse;
import com.suachuabientan.system_internal.modules.attendance.entity.AttendanceRecord;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkHoliday;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkSchedule;
import com.suachuabientan.system_internal.modules.attendance.entity.WorkScheduleConfig;
import com.suachuabientan.system_internal.modules.attendance.entity.FieldWorkDay;
import com.suachuabientan.system_internal.modules.attendance.repository.FieldWorkDayRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkHolidayRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleConfigRepository;
import com.suachuabientan.system_internal.modules.attendance.service.FieldWorkService;
import com.suachuabientan.system_internal.modules.attendance.service.WorkScheduleService;
import com.suachuabientan.system_internal.modules.attendance.enums.AttendanceType;
import com.suachuabientan.system_internal.modules.attendance.repository.AttendanceRecordRepository;
import com.suachuabientan.system_internal.modules.attendance.repository.WorkScheduleRepository;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;

import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.stream.Collectors;

@Slf4j
@RestController
@RequestMapping("/api/attendance")
@RequiredArgsConstructor
@CrossOrigin(origins = "*", allowedHeaders = "*")
public class AttendanceQueryController {

    private final UserRepository userRepository;
    private final AttendanceRecordRepository attendanceRecordRepository;
    private final WorkScheduleRepository workScheduleRepository;
    private final FieldWorkDayRepository fieldWorkDayRepository;
    private final WorkScheduleConfigRepository workScheduleConfigRepository;
    private final WorkHolidayRepository workHolidayRepository;

    private static final ZoneId ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");

    private WorkScheduleConfig loadActiveConfig() {
        if (workScheduleConfigRepository == null) {
            return WorkScheduleConfig.defaults();
        }
        return workScheduleConfigRepository.findById(WorkScheduleConfig.SINGLETON_ID)
                .orElseGet(WorkScheduleConfig::defaults);
    }

    private Map<LocalDate, WorkHoliday> loadHolidays(LocalDate from, LocalDate to) {
        if (workHolidayRepository == null) {
            return Collections.emptyMap();
        }
        List<WorkHoliday> list = workHolidayRepository.findByHolidayDateBetweenAndIsDeletedFalseOrderByHolidayDateAsc(from, to);
        if (list == null || list.isEmpty()) {
            return Collections.emptyMap();
        }
        return list.stream().collect(Collectors.toMap(
                WorkHoliday::getHolidayDate, h -> h, (h1, h2) -> h1));
    }

    @GetMapping("/monthly")
    @PreAuthorize("hasAuthority('ATTENDANCE_REPORT_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<MonthlyAttendanceResponse>> getMonthly(
            @RequestParam(defaultValue = "2025") int year,
            @RequestParam(defaultValue = "6") int month) {

        List<UserEntity> employees = checkAndSeedUsers().stream()
                .filter(u -> u.getRole() != UserRole.ADMIN && u.getRole() != UserRole.SUPER_ADMIN)
                .filter(u -> u.getRole() != UserRole.TECHNICIAN && u.getRole() != UserRole.WAREHOUSE && u.getRole() != UserRole.ATTENDANCE && u.getRole() != UserRole.CUSTOMER)
                .filter(u -> !"attendance".equals(u.getUsername()))
                .toList();

        LocalDate startLocalDate = LocalDate.of(year, month, 1);
        LocalDate endLocalDate = startLocalDate.plusMonths(1).minusDays(1);
        Instant monthStart = startLocalDate.atStartOfDay(ZONE).toInstant();
        Instant monthEnd = endLocalDate.plusDays(1).atStartOfDay(ZONE).toInstant();

        List<AttendanceRecord> monthRecords = attendanceRecordRepository.findByCheckTimeBetween(monthStart, monthEnd);
        List<WorkSchedule> monthSchedules = workScheduleRepository.findByWorkDateBetween(startLocalDate, endLocalDate);
        WorkScheduleConfig activeConfig = loadActiveConfig();
        Map<LocalDate, WorkHoliday> holidaysByDate = loadHolidays(startLocalDate, endLocalDate);
        Map<Integer, WorkHolidayResponse> monthHolidaysMap = new LinkedHashMap<>();
        holidaysByDate.values().stream()
                .sorted(Comparator.comparing(WorkHoliday::getHolidayDate))
                .forEach(h -> monthHolidaysMap.put(h.getHolidayDate().getDayOfMonth(), WorkScheduleService.toHolidayResponse(h)));
        Map<UUID, Map<LocalDate, FieldWorkDay>> fieldDaysByEmployee = fieldWorkDayRepository
                .findByWorkDateBetweenAndIsDeletedFalse(startLocalDate, endLocalDate).stream()
                .collect(Collectors.groupingBy(FieldWorkDay::getEmployeeId,
                        Collectors.toMap(FieldWorkDay::getWorkDate, day -> day, (d1, d2) -> d1)));

        Map<UUID, List<AttendanceRecord>> recordsByEmployee = monthRecords.stream()
                .collect(Collectors.groupingBy(AttendanceRecord::getEmployeeId));

        Map<UUID, Map<LocalDate, WorkSchedule>> schedulesByEmployeeAndDate = monthSchedules.stream()
                .collect(Collectors.groupingBy(
                        WorkSchedule::getEmployeeId,
                        Collectors.toMap(WorkSchedule::getWorkDate, ws -> ws, (ws1, ws2) -> ws1)
                ));

        List<EmployeeMonthlyStats> employeeStatsList = new ArrayList<>();
        int totalDaysInMonth = startLocalDate.lengthOfMonth();
        LocalDate today = LocalDate.now(ZONE);

        for (UserEntity employee : employees) {
            UUID empId = employee.getId();
            List<AttendanceRecord> empRecords = recordsByEmployee.getOrDefault(empId, Collections.emptyList());
            Map<LocalDate, WorkSchedule> empSchedules = schedulesByEmployeeAndDate.getOrDefault(empId, Collections.emptyMap());

            Map<LocalDate, List<AttendanceRecord>> recordsByDate = empRecords.stream()
                    .collect(Collectors.groupingBy(r -> r.getCheckTime().atZone(ZONE).toLocalDate()));

            double workDays = 0.0;
            int lateCount = 0;
            int absentDays = 0;
            int leaveDays = 0;
            double totalHours = 0.0;
            double overtimeHours = 0.0;
            StringBuilder patternBuilder = new StringBuilder();

            DateTimeFormatter timeFormatter = DateTimeFormatter.ofPattern("HH:mm").withZone(ZONE);
            Map<Integer, String> empUpdateNotes = new LinkedHashMap<>();
            Map<Integer, Double> dailyWorkDays = new LinkedHashMap<>();
            Map<Integer, String> dailyTimes = new LinkedHashMap<>();
            List<String> formattedNoteList = new ArrayList<>();

            for (int d = 1; d <= totalDaysInMonth; d++) {
                LocalDate date = LocalDate.of(year, month, d);
                DayOfWeek dow = date.getDayOfWeek();
                boolean isWeekend = dow == DayOfWeek.SUNDAY;

                List<AttendanceRecord> dayRecords = recordsByDate.getOrDefault(date, Collections.emptyList());
                WorkSchedule schedule = empSchedules.get(date);
                WorkHoliday holiday = holidaysByDate.get(date);
                boolean isHoliday = holiday != null;
                FieldWorkDay fieldDay = fieldDaysByEmployee.getOrDefault(empId, Collections.emptyMap()).get(date);
                WorkScheduleService.EffectiveDaySchedule eff = WorkScheduleService.resolveEffectiveSchedule(activeConfig, schedule);

                // Thu thập lý do cập nhật/ghi chú và giờ vào/ra trong ngày d
                Set<String> dayReasons = new LinkedHashSet<>();
                if (isHoliday) {
                    dayReasons.add((dayRecords.isEmpty() ? "Nghỉ lễ: " : "Đi làm ngày lễ: ") + holiday.getName());
                }
                boolean isApprovedFieldWork = fieldDay != null
                        && "APPROVED".equalsIgnoreCase(fieldDay.getStatus())
                        && !Boolean.TRUE.equals(fieldDay.getIsDeleted());
                boolean isPendingFieldWork = fieldDay != null
                        && "PENDING".equalsIgnoreCase(fieldDay.getStatus())
                        && !Boolean.TRUE.equals(fieldDay.getIsDeleted());

                if (isApprovedFieldWork) {
                    dayReasons.add(FieldWorkService.displayNote(fieldDay));
                } else if (isPendingFieldWork) {
                    dayReasons.add("Chờ duyệt: " + FieldWorkService.displayNote(fieldDay));
                }
                for (AttendanceRecord rec : dayRecords) {
                    if (rec.getNote() != null && !rec.getNote().isBlank()) {
                        String n = rec.getNote().trim();
                        if (!n.equalsIgnoreCase("Chấm công bằng nhận diện khuôn mặt từ tablet") &&
                            !n.equalsIgnoreCase("Chấm công bằng khuôn mặt từ ứng dụng")) {
                            if (n.equalsIgnoreCase("update")) {
                                dayReasons.add("Cập nhật lại giờ");
                            } else {
                                dayReasons.add(n);
                            }
                        }
                    } else if (rec.getUpdatedBy() != null || "MANUAL".equalsIgnoreCase(rec.getDeviceId())) {
                        dayReasons.add("Cập nhật giờ thủ công");
                    }
                }
                if (schedule != null && schedule.getNote() != null && !schedule.getNote().isBlank()) {
                    dayReasons.add(schedule.getNote().trim());
                }

                Instant checkIn = null;
                Instant checkOut = null;

                if (!dayRecords.isEmpty()) {
                    checkIn = dayRecords.stream()
                            .filter(r -> r.getType() == AttendanceType.IN)
                            .map(AttendanceRecord::getCheckTime)
                            .min(Instant::compareTo)
                            .orElse(null);

                    checkOut = dayRecords.stream()
                            .filter(r -> r.getType() == AttendanceType.OUT)
                            .map(AttendanceRecord::getCheckTime)
                            .max(Instant::compareTo)
                            .orElse(null);
                }

                if (checkIn != null || checkOut != null) {
                    String inStr = checkIn != null ? timeFormatter.format(checkIn) : null;
                    String outStr = checkOut != null ? timeFormatter.format(checkOut) : null;
                    String timeDisplay = "";
                    if (inStr != null && outStr != null) {
                        timeDisplay = String.format("Vào: %s | Ra: %s", inStr, outStr);
                    } else if (inStr != null) {
                        timeDisplay = String.format("Vào: %s", inStr);
                    } else {
                        timeDisplay = String.format("Ra: %s", outStr);
                    }
                    dailyTimes.put(d, timeDisplay);
                }

                if (!dayReasons.isEmpty()) {
                    String timeRangeStr = "";
                    if (checkIn != null && checkOut != null) {
                        timeRangeStr = timeFormatter.format(checkIn) + " - " + timeFormatter.format(checkOut);
                    } else if (checkIn != null) {
                        timeRangeStr = "Vào " + timeFormatter.format(checkIn);
                    } else if (checkOut != null) {
                        timeRangeStr = "Ra " + timeFormatter.format(checkOut);
                    }

                    String reasonStr = String.join(", ", dayReasons);
                    String fullEntry = !timeRangeStr.isEmpty() ? String.format("[%s] %s", timeRangeStr, reasonStr) : reasonStr;
                    empUpdateNotes.put(d, fullEntry);
                    formattedNoteList.add(String.format("Ngày %02d: %s", d, fullEntry));
                }

                if (date.isAfter(today)) {
                    patternBuilder.append("f");
                } else if (isApprovedFieldWork) {
                    patternBuilder.append("p");
                    dailyWorkDays.put(d, 1.0);
                    workDays += 1.0;
                    totalHours += fieldWorkRecordedHours(date, checkIn, checkOut, eff.morningEnd(), eff.afternoonStart());
                } else if (isPendingFieldWork) {
                    patternBuilder.append("w");
                    dailyWorkDays.put(d, 1.0);
                    workDays += 1.0;
                    totalHours += fieldWorkRecordedHours(date, checkIn, checkOut, eff.morningEnd(), eff.afternoonStart());
                } else if ((isHoliday || isWeekend) && dayRecords.isEmpty()) {
                    patternBuilder.append("h");
                    if (isHoliday) {
                        double holidayCredit = holiday.getWorkDayCredit() != null ? holiday.getWorkDayCredit() : 1.0;
                        dailyWorkDays.put(d, holidayCredit);
                        workDays += holidayCredit;
                    }
                } else {
                    if (dayRecords.isEmpty()) {
                        patternBuilder.append("a");
                        absentDays++;
                    } else {
                        LocalTime inTime = checkIn != null ? checkIn.atZone(ZONE).toLocalTime() : null;
                        LocalTime outTime = checkOut != null ? checkOut.atZone(ZONE).toLocalTime() : null;

                        // Xác định ca làm việc theo cấu hình lịch làm việc hiệu lực (hành chính / ca riêng)
                        boolean isHalfDayMorning = outTime != null && !outTime.isAfter(eff.morningCheckOutCutoff())
                                && (inTime == null || inTime.isBefore(eff.afternoonCheckInCutoff()));
                        boolean isHalfDayAfternoon = inTime != null && !inTime.isBefore(eff.afternoonCheckInCutoff())
                                && !isHalfDayMorning;
                        boolean isFullDayAfternoon = isHalfDayAfternoon
                                && checkIn != null
                                && checkOut != null
                                && outTime != null
                                && !outTime.isBefore(eff.overtimeMinCheckout());

                        boolean isLate = false;
                        if (isHalfDayAfternoon) {
                            if (inTime != null && inTime.isAfter(eff.afternoonStart().plusMinutes(eff.lateGraceMinutes()))) {
                                isLate = true;
                            }
                        } else {
                            if (inTime != null && inTime.isAfter(eff.shiftStart().plusMinutes(eff.lateGraceMinutes()))) {
                                isLate = true;
                            }
                        }

                        // Tăng ca khi làm đủ sáng, chiều và ra từ mốc tối thiểu OT trở đi
                        boolean isOvertime = inTime != null && inTime.isBefore(eff.afternoonCheckInCutoff())
                                && outTime != null && !outTime.isBefore(eff.overtimeMinCheckout());

                        // Tính số giờ thực làm và số giờ tăng ca
                        if (checkIn != null && checkOut != null) {
                            double rawMinutes = Duration.between(checkIn, checkOut).toMinutes();
                            double actualMinutes;
                            if (isHalfDayMorning || isHalfDayAfternoon) {
                                actualMinutes = rawMinutes;
                            } else {
                                actualMinutes = Math.max(0.0, rawMinutes - eff.lunchMinutes());
                            }
                            totalHours += Math.max(0.0, actualMinutes / 60.0);

                            if (isOvertime) {
                                Instant otStartInstant = date.atTime(eff.overtimeStart()).atZone(ZONE).toInstant();
                                if (checkOut.isAfter(otStartInstant)) {
                                    double otMinutes = Duration.between(otStartInstant, checkOut).toMinutes();
                                    overtimeHours += Math.max(0.0, otMinutes / 60.0);
                                }
                            }
                        }

                        if (isOvertime) {
                            patternBuilder.append("o");
                        } else if (isLate) {
                            patternBuilder.append("l");
                        } else if (isHalfDayMorning) {
                            patternBuilder.append("m");
                        } else if (isHalfDayAfternoon && !isFullDayAfternoon) {
                            patternBuilder.append("c");
                        } else {
                            patternBuilder.append("p");
                        }

                        if (isLate) {
                            lateCount++;
                        }

                        double dayWorkDays;
                        if (isHoliday) {
                            dayWorkDays = holiday.getWorkedWorkDayCredit() != null
                                    ? holiday.getWorkedWorkDayCredit()
                                    : Math.max(holiday.getWorkDayCredit() != null ? holiday.getWorkDayCredit() : 1.0, 2.0);
                        } else if (isWeekend) {
                            dayWorkDays = eff.sundayWorkDayCredit();
                        } else if (isOvertime) {
                            dayWorkDays = eff.overtimeWorkDayCredit();
                        } else if (isHalfDayMorning || (isHalfDayAfternoon && !isFullDayAfternoon)) {
                            dayWorkDays = 0.5;
                        } else {
                            dayWorkDays = 1.0;
                        }
                        dailyWorkDays.put(d, dayWorkDays);
                        workDays += dayWorkDays;
                    }
                }
            }

            workDays = Math.round(workDays * 100.0) / 100.0;

            if ("Nguyễn Kim Thy".equalsIgnoreCase(employee.getFullName())) {
                formattedNoteList.add(0, "Làm việc Online");
            }
            String consolidatedNotes = String.join("; ", formattedNoteList);

            employeeStatsList.add(new EmployeeMonthlyStats(
                    empId,
                    employee.getFullName(),
                    employee.getEmployeeCode() != null ? employee.getEmployeeCode() : "N/A",
                    employee.getDepartment() != null ? employee.getDepartment() : "General",
                    workDays,
                    lateCount,
                    absentDays,
                    Math.round(totalHours * 10.0) / 10.0,
                    Math.round(overtimeHours * 10.0) / 10.0,
                    leaveDays,
                    patternBuilder.toString(),
                    dailyWorkDays,
                    empUpdateNotes,
                    consolidatedNotes,
                    dailyTimes
            ));
        }

        return ResponseEntity.ok(ApiResponse.success(new MonthlyAttendanceResponse(
                employeeStatsList,
                WorkScheduleService.toConfigResponse(activeConfig),
                monthHolidaysMap
        )));
    }

    @GetMapping("/me/logs")
    @PreAuthorize("hasAuthority('ATTENDANCE_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<EmployeeHistoryResponse>> getMyLogs(
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) Integer month,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        int targetYear = year != null ? year : LocalDate.now(ZONE).getYear();
        int targetMonth = month != null ? month : LocalDate.now(ZONE).getMonthValue();
        return getEmployeeLogs(userDetails.getUserId(), targetYear, targetMonth);
    }

    @GetMapping("/{employeeId}/logs")
    @PreAuthorize("hasRole('SUPER_ADMIN') or hasAuthority('ATTENDANCE_REPORT_VIEW') or (hasAuthority('ATTENDANCE_VIEW') and #employeeId == principal.userId)")
    public ResponseEntity<ApiResponse<EmployeeHistoryResponse>> getEmployeeLogs(
            @PathVariable UUID employeeId,
            @RequestParam(defaultValue = "2025") int year,
            @RequestParam(defaultValue = "6") int month) {

        UserEntity employee = userRepository.findByIdAndIsDeletedFalse(employeeId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy nhân viên"));

        if (employee.getRole() == UserRole.ATTENDANCE) {
            throw new IllegalArgumentException("Không tìm thấy nhân viên");
        }

        LocalDate startLocalDate = LocalDate.of(year, month, 1);
        LocalDate endLocalDate = startLocalDate.plusMonths(1).minusDays(1);
        Instant monthStart = startLocalDate.atStartOfDay(ZONE).toInstant();
        Instant monthEnd = endLocalDate.plusDays(1).atStartOfDay(ZONE).toInstant();

        List<AttendanceRecord> monthRecords = attendanceRecordRepository.findByEmployeeIdAndCheckTimeBetween(employeeId, monthStart, monthEnd);
        List<WorkSchedule> monthSchedules = workScheduleRepository.findByEmployeeAndDateRange(employeeId, startLocalDate, endLocalDate);
        WorkScheduleConfig activeConfig = loadActiveConfig();
        WorkScheduleConfigResponse configResponse = WorkScheduleService.toConfigResponse(activeConfig);
        Map<LocalDate, WorkHoliday> holidaysByDate = loadHolidays(startLocalDate, endLocalDate);
        Map<LocalDate, FieldWorkDay> fieldDays = fieldWorkDayRepository
                .findByEmployeeIdAndWorkDateBetweenAndIsDeletedFalseOrderByWorkDateAsc(employeeId, startLocalDate, endLocalDate)
                .stream().collect(Collectors.toMap(FieldWorkDay::getWorkDate, day -> day, (d1, d2) -> d1));

        Map<LocalDate, WorkSchedule> schedulesByDate = monthSchedules.stream()
                .collect(Collectors.toMap(WorkSchedule::getWorkDate, ws -> ws, (ws1, ws2) -> ws1));

        Map<LocalDate, List<AttendanceRecord>> recordsByDate = monthRecords.stream()
                .collect(Collectors.groupingBy(r -> r.getCheckTime().atZone(ZONE).toLocalDate()));

        List<DailyHistoryLog> daysList = new ArrayList<>();
        int totalDaysInMonth = startLocalDate.lengthOfMonth();
        DateTimeFormatter timeFormatter = DateTimeFormatter.ofPattern("HH:mm").withZone(ZONE);
        LocalDate today = LocalDate.now(ZONE);

        double workDays = 0.0;
        int lateCount = 0;
        int absentDays = 0;
        double totalHours = 0.0;
        double overtimeHours = 0.0;

        for (int d = 1; d <= totalDaysInMonth; d++) {
            LocalDate date = LocalDate.of(year, month, d);
            DayOfWeek dow = date.getDayOfWeek();
            boolean isWeekend = dow == DayOfWeek.SUNDAY;

            // DayOfWeek Vietnamese format
            String dowStr = getVietnameseDayOfWeek(dow);

            List<AttendanceRecord> dayRecords = recordsByDate.getOrDefault(date, Collections.emptyList());
            WorkSchedule schedule = schedulesByDate.get(date);
            WorkHoliday holiday = holidaysByDate.get(date);
            boolean isHoliday = holiday != null;
            FieldWorkDay fieldDay = fieldDays.get(date);
            WorkScheduleService.EffectiveDaySchedule eff = WorkScheduleService.resolveEffectiveSchedule(activeConfig, schedule);

            String status = "PRESENT";
            List<HistoryEvent> events = new ArrayList<>();
            Instant checkIn = dayRecords.stream().filter(r -> r.getType() == AttendanceType.IN)
                    .map(AttendanceRecord::getCheckTime).min(Instant::compareTo).orElse(null);
            Instant checkOut = dayRecords.stream().filter(r -> r.getType() == AttendanceType.OUT)
                    .map(AttendanceRecord::getCheckTime).max(Instant::compareTo).orElse(null);
            double dayActualHours = 0.0;
            double dayOtHours = 0.0;
            double dayWorkDays = 0.0;

            boolean isApprovedFieldWork = fieldDay != null
                    && "APPROVED".equalsIgnoreCase(fieldDay.getStatus())
                    && !Boolean.TRUE.equals(fieldDay.getIsDeleted());
            boolean isPendingFieldWork = fieldDay != null
                    && "PENDING".equalsIgnoreCase(fieldDay.getStatus())
                    && !Boolean.TRUE.equals(fieldDay.getIsDeleted());

            if (date.isAfter(today)) {
                status = "FUTURE";
            } else if (isApprovedFieldWork || isPendingFieldWork) {
                status = "FIELD_WORK";
                dayWorkDays = 1.0;
                workDays += dayWorkDays;
                dayActualHours = fieldWorkRecordedHours(date, checkIn, checkOut, eff.morningEnd(), eff.afternoonStart());
                totalHours += dayActualHours;
            } else if ((isHoliday || isWeekend) && dayRecords.isEmpty()) {
                status = "HOLIDAY";
                if (isHoliday) {
                    dayWorkDays = holiday.getWorkDayCredit() != null ? holiday.getWorkDayCredit() : 1.0;
                    workDays += dayWorkDays;
                }
            } else {
                if (dayRecords.isEmpty()) {
                    status = "ABSENT";
                    absentDays++;
                } else {
                    checkIn = dayRecords.stream()
                            .filter(r -> r.getType() == AttendanceType.IN)
                            .map(AttendanceRecord::getCheckTime)
                            .min(Instant::compareTo)
                            .orElse(null);

                    checkOut = dayRecords.stream()
                            .filter(r -> r.getType() == AttendanceType.OUT)
                            .map(AttendanceRecord::getCheckTime)
                            .max(Instant::compareTo)
                            .orElse(null);

                    LocalTime inTime = checkIn != null ? checkIn.atZone(ZONE).toLocalTime() : null;
                    LocalTime outTime = checkOut != null ? checkOut.atZone(ZONE).toLocalTime() : null;

                    boolean isHalfDayMorning = outTime != null && !outTime.isAfter(eff.morningCheckOutCutoff())
                            && (inTime == null || inTime.isBefore(eff.afternoonCheckInCutoff()));
                    boolean isHalfDayAfternoon = inTime != null && !inTime.isBefore(eff.afternoonCheckInCutoff())
                            && !isHalfDayMorning;
                    boolean isFullDayAfternoon = isHalfDayAfternoon
                            && checkIn != null
                            && checkOut != null
                            && outTime != null
                            && !outTime.isBefore(eff.overtimeMinCheckout());

                    boolean isLate = false;
                    if (isHalfDayAfternoon) {
                        if (inTime != null && inTime.isAfter(eff.afternoonStart().plusMinutes(eff.lateGraceMinutes()))) {
                            isLate = true;
                        }
                    } else {
                        if (inTime != null && inTime.isAfter(eff.shiftStart().plusMinutes(eff.lateGraceMinutes()))) {
                            isLate = true;
                        }
                    }

                    boolean isOvertime = inTime != null && inTime.isBefore(eff.afternoonCheckInCutoff())
                            && outTime != null && !outTime.isBefore(eff.overtimeMinCheckout());

                    if (checkIn != null && checkOut != null) {
                        double rawMinutes = Duration.between(checkIn, checkOut).toMinutes();
                        double actualMinutes;
                        if (isHalfDayMorning || isHalfDayAfternoon) {
                            actualMinutes = rawMinutes;
                        } else {
                            actualMinutes = Math.max(0.0, rawMinutes - eff.lunchMinutes());
                        }
                        dayActualHours = Math.max(0.0, actualMinutes / 60.0);
                        totalHours += dayActualHours;

                        if (isOvertime) {
                            Instant otStartInstant = date.atTime(eff.overtimeStart()).atZone(ZONE).toInstant();
                            if (checkOut.isAfter(otStartInstant)) {
                                double otMinutes = Duration.between(otStartInstant, checkOut).toMinutes();
                                dayOtHours = Math.max(0.0, otMinutes / 60.0);
                                overtimeHours += dayOtHours;
                            }
                        }
                    }

                    if (isOvertime) {
                        status = "OVERTIME";
                    } else if (isLate) {
                        status = "LATE";
                    } else if (isHalfDayMorning) {
                        status = "HALF_DAY_MORNING";
                    } else if (isHalfDayAfternoon && !isFullDayAfternoon) {
                        status = "HALF_DAY_AFTERNOON";
                    } else {
                        status = "PRESENT";
                    }

                    if (isLate) {
                        lateCount++;
                    }

                    if (isHoliday) {
                        dayWorkDays = holiday.getWorkedWorkDayCredit() != null
                                ? holiday.getWorkedWorkDayCredit()
                                : Math.max(holiday.getWorkDayCredit() != null ? holiday.getWorkDayCredit() : 1.0, 2.0);
                    } else if (isWeekend) {
                        dayWorkDays = eff.sundayWorkDayCredit();
                    } else if (isOvertime) {
                        dayWorkDays = eff.overtimeWorkDayCredit();
                    } else if (isHalfDayMorning || (isHalfDayAfternoon && !isFullDayAfternoon)) {
                        dayWorkDays = 0.5;
                    } else {
                        dayWorkDays = 1.0;
                    }
                    workDays += dayWorkDays;
                }
            }

            for (AttendanceRecord rec : dayRecords) {
                events.add(new HistoryEvent(
                        rec.getId(),
                        timeFormatter.format(rec.getCheckTime()),
                        rec.getType().name(),
                        "MANUAL".equals(rec.getDeviceId()) ? "MANUAL" : "FACE",
                        rec.getConfidenceScore() != null ? rec.getConfidenceScore() : 1.0,
                        rec.getNote() != null ? rec.getNote() : ""
                ));
            }

            // sort events chronologically
            events.sort(Comparator.comparing(HistoryEvent::logTime));

            String checkInStr = checkIn != null ? timeFormatter.format(checkIn) : null;
            String checkOutStr = checkOut != null ? timeFormatter.format(checkOut) : null;
            String dayNote = schedule != null && schedule.getNote() != null ? schedule.getNote() : "";
            if (isHoliday) {
                String holidayNote = (dayRecords.isEmpty() ? "Nghỉ lễ: " : "Đi làm ngày lễ: ") + holiday.getName();
                dayNote = holidayNote + (dayNote.isBlank() ? "" : "; " + dayNote);
            }
            if (isApprovedFieldWork) {
                dayNote = FieldWorkService.displayNote(fieldDay) + (dayNote.isBlank() ? "" : "; " + dayNote);
            } else if (isPendingFieldWork) {
                dayNote = "Chờ duyệt: " + FieldWorkService.displayNote(fieldDay) + (dayNote.isBlank() ? "" : "; " + dayNote);
            }

            daysList.add(new DailyHistoryLog(
                    d,
                    date.toString(),
                    dowStr,
                    status,
                    checkInStr,
                    checkOutStr,
                    Math.round(dayActualHours * 10.0) / 10.0,
                    Math.round(dayOtHours * 10.0) / 10.0,
                    dayNote,
                    events,
                    Math.round(dayWorkDays * 100.0) / 100.0,
                    isHoliday ? holiday.getName() : null,
                    HH_MM.format(eff.shiftStart()),
                    HH_MM.format(eff.shiftEnd())
            ));
        }

        workDays = Math.round(workDays * 100.0) / 100.0;

        EmployeeInfo empInfo = new EmployeeInfo(
                employee.getId(),
                employee.getFullName(),
                employee.getDepartment() != null ? employee.getDepartment() : "General",
                configResponse.shiftSummary(),
                configResponse.morningStart(),
                configResponse.afternoonEnd()
        );

        HistorySummary summary = new HistorySummary(
                workDays,
                Math.round(totalHours * 10.0) / 10.0,
                lateCount,
                absentDays,
                Math.round(overtimeHours * 10.0) / 10.0
        );

        return ResponseEntity.ok(ApiResponse.success(new EmployeeHistoryResponse(empInfo, summary, daysList, configResponse)));
    }

    private String getVietnameseDayOfWeek(DayOfWeek dow) {
        return switch (dow) {
            case MONDAY -> "T2";
            case TUESDAY -> "T3";
            case WEDNESDAY -> "T4";
            case THURSDAY -> "T5";
            case FRIDAY -> "T6";
            case SATURDAY -> "T7";
            case SUNDAY -> "CN";
        };
    }

    private List<UserEntity> checkAndSeedUsers() {
        List<UserEntity> users = userRepository.findAll().stream()
                .filter(u -> !Boolean.TRUE.equals(u.getIsDeleted()))
                .toList();

        if (users.isEmpty()) {
            log.info("Database contains no users. Seeding 5 test users for monthly attendance view...");
            UserEntity u1 = UserEntity.builder()
                    .username("nguyenvantest")
                    .passwordHash("$2a$10$7zBv4RUpS/k3Xv2XF1/W5O2H52Z/gQx7tT9HwB9JNzY0wY0k.5222") // dummy
                    .fullName("Nguyen Van Test")
                    .employeeCode("IT-2025-001")
                    .department("IT")
                    .status(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE)
                    .faceEnrolled(true)
                    .build();
            u1.setIsDeleted(false);
            u1 = userRepository.save(u1);

            UserEntity u2 = UserEntity.builder()
                    .username("tranthihr")
                    .passwordHash("dummy")
                    .fullName("Tran Thi HR")
                    .employeeCode("HR-2025-002")
                    .department("HR")
                    .status(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE)
                    .faceEnrolled(true)
                    .build();
            u2.setIsDeleted(false);
            u2 = userRepository.save(u2);

            UserEntity u3 = UserEntity.builder()
                    .username("levandev")
                    .passwordHash("dummy")
                    .fullName("Le Van Dev")
                    .employeeCode("IT-2025-003")
                    .department("IT")
                    .status(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE)
                    .faceEnrolled(true)
                    .build();
            u3.setIsDeleted(false);
            u3 = userRepository.save(u3);

            UserEntity u4 = UserEntity.builder()
                    .username("phanminhadmin")
                    .passwordHash("dummy")
                    .fullName("Phan Minh Admin")
                    .employeeCode("ADM-2025-004")
                    .department("Administration")
                    .status(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE)
                    .role(UserRole.ADMIN)
                    .faceEnrolled(true)
                    .build();
            u4.setIsDeleted(false);
            u4 = userRepository.save(u4);

            UserEntity u5 = UserEntity.builder()
                    .username("vuthisale")
                    .passwordHash("dummy")
                    .fullName("Vu Thi Sale")
                    .employeeCode("SAL-2025-005")
                    .department("Sales")
                    .status(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE)
                    .faceEnrolled(true)
                    .build();
            u5.setIsDeleted(false);
            u5 = userRepository.save(u5);

            List<UserEntity> seeded = List.of(u1, u2, u3, u4, u5);
            seedAttendanceForJune2025(seeded);
            return seeded;
        }

        return users;
    }

    private void seedAttendanceForJune2025(List<UserEntity> users) {
        log.info("Seeding attendance records for June 2025...");
        LocalDate start = LocalDate.of(2025, 6, 1);
        LocalDate end = LocalDate.of(2025, 6, 30);

        for (LocalDate date = start; !date.isAfter(end); date = date.plusDays(1)) {
            DayOfWeek dow = date.getDayOfWeek();
            boolean isWeekend = dow == DayOfWeek.SUNDAY;
            if (isWeekend) continue;

            for (UserEntity user : users) {
                int hash = Math.abs((user.getFullName().hashCode() ^ date.getDayOfMonth()));
                int mod = hash % 20;

                if (mod < 2) {
                    // Absent
                } else if (mod < 4) {
                    // Leave (no records)
                } else if (mod < 7) {
                    // Late
                    LocalTime checkInTime = LocalTime.of(8, 50 + (hash % 15));
                    LocalTime checkOutTime = LocalTime.of(17, 30 + (hash % 20));
                    insertRecord(user.getId(), date.atTime(checkInTime).atZone(ZONE).toInstant(), AttendanceType.IN);
                    insertRecord(user.getId(), date.atTime(checkOutTime).atZone(ZONE).toInstant(), AttendanceType.OUT);
                } else {
                    // Present
                    LocalTime checkInTime = LocalTime.of(8, 15 + (hash % 14));
                    LocalTime checkOutTime;
                    if (hash % 5 == 0) {
                        checkOutTime = LocalTime.of(21, 5 + (hash % 30)); // Overtime (at or after 21:00)
                    } else if (hash % 7 == 0) {
                        checkOutTime = LocalTime.of(12, 0); // Checkout 12h -> 0.5 cong ca sang
                    } else {
                        checkOutTime = LocalTime.of(17, 30 + (hash % 30));
                    }
                    insertRecord(user.getId(), date.atTime(checkInTime).atZone(ZONE).toInstant(), AttendanceType.IN);
                    insertRecord(user.getId(), date.atTime(checkOutTime).atZone(ZONE).toInstant(), AttendanceType.OUT);
                }
            }
        }
    }

    private void insertRecord(UUID employeeId, Instant time, AttendanceType type) {
        AttendanceRecord rec = AttendanceRecord.builder()
                .employeeId(employeeId)
                .type(type)
                .checkTime(time)
                .confidenceScore(0.98)
                .deviceId("FACE_READER_1")
                .isValid(true)
                .build();
        rec.setIsDeleted(false);
        attendanceRecordRepository.save(rec);
    }

    // DTO records
    public record MonthlyAttendanceResponse(
            List<EmployeeMonthlyStats> employees,
            WorkScheduleConfigResponse scheduleConfig,
            Map<Integer, WorkHolidayResponse> holidays
    ) {}

    public record EmployeeMonthlyStats(
            UUID id,
            String name,
            String employeeCode,
            String dept,
            double workDays,
            int lateCount,
            int absentDays,
            double totalHours,
            double overtimeHours,
            int leavedays,
            String dailyPattern,
            Map<Integer, Double> dailyWorkDays,
            Map<Integer, String> updateNotes,
            String notes,
            Map<Integer, String> dailyTimes
    ) {}

    public record EmployeeHistoryResponse(
            EmployeeInfo employee,
            HistorySummary summary,
            List<DailyHistoryLog> days,
            WorkScheduleConfigResponse scheduleConfig
    ) {}

    public record EmployeeInfo(
            UUID id,
            String name,
            String dept,
            String shiftName,
            String shiftStart,
            String shiftEnd
    ) {}

    public record HistorySummary(
            double workDays,
            double totalHours,
            int lateCount,
            int absentDays,
            double overtimeHours
    ) {}

    private static double fieldWorkRecordedHours(LocalDate date, Instant checkIn, Instant checkOut, LocalTime morningEnd, LocalTime afternoonStart) {
        if (checkIn == null || checkOut == null || checkOut.isBefore(checkIn)) return 0.0;
        Instant lunchStart = date.atTime(morningEnd).atZone(ZONE).toInstant();
        Instant lunchEnd = date.atTime(afternoonStart).atZone(ZONE).toInstant();
        Instant overlapStart = checkIn.isAfter(lunchStart) ? checkIn : lunchStart;
        Instant overlapEnd = checkOut.isBefore(lunchEnd) ? checkOut : lunchEnd;
        long lunchMinutes = Math.max(0, Duration.between(overlapStart, overlapEnd).toMinutes());
        return Math.max(0, Duration.between(checkIn, checkOut).toMinutes() - lunchMinutes) / 60.0;
    }

    public record DailyHistoryLog(
            int day,
            String date,
            String dayOfWeek,
            String status,
            String checkIn,
            String checkOut,
            double totalHours,
            double overtimeHours,
            String note,
            List<HistoryEvent> events,
            double workDays,
            String holidayName,
            String shiftStart,
            String shiftEnd
    ) {}

    public record HistoryEvent(
            UUID id,
            String logTime,
            String type,
            String source,
            Double confidence,
            String note
    ) {}
}
