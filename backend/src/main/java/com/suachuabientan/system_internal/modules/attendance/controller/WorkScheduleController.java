package com.suachuabientan.system_internal.modules.attendance.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.request.BatchScheduleRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpdateWorkScheduleConfigRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.request.UpsertHolidayRequest;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkHolidayResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleConfigResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleResponse;
import com.suachuabientan.system_internal.modules.attendance.service.WorkScheduleService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Tag(name = "Work Schedules & Holidays", description = "Cấu hình lịch làm việc, giờ hành chính, OT và ngày lễ")
@RestController
@RequestMapping("/api/v1/attendance")
@RequiredArgsConstructor
public class WorkScheduleController {

    private final WorkScheduleService workScheduleService;

    @Operation(summary = "Lấy cấu hình lịch làm việc chung (giờ hành chính, ca làm việc, OT)")
    @GetMapping("/schedule-config")
    @PreAuthorize("hasAuthority('SCHEDULE_VIEW') or hasAuthority('SCHEDULE_UPDATE') or hasAuthority('ATTENDANCE_REPORT_VIEW') or hasAuthority('ATTENDANCE_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<WorkScheduleConfigResponse>> getScheduleConfig() {
        return ResponseEntity.ok(ApiResponse.success(workScheduleService.getConfig()));
    }

    @Operation(summary = "Cập nhật cấu hình lịch làm việc chung (giờ hành chính, ca làm việc, OT)")
    @PutMapping("/schedule-config")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<WorkScheduleConfigResponse>> updateScheduleConfig(
            @Valid @RequestBody UpdateWorkScheduleConfigRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                workScheduleService.updateConfig(request, actorId),
                "Cập nhật cấu hình lịch làm việc thành công"));
    }

    @Operation(summary = "Danh sách ngày lễ / nghỉ lễ")
    @GetMapping("/holidays")
    @PreAuthorize("hasAuthority('SCHEDULE_VIEW') or hasAuthority('SCHEDULE_UPDATE') or hasAuthority('ATTENDANCE_REPORT_VIEW') or hasAuthority('ATTENDANCE_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<WorkHolidayResponse>>> getHolidays(
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return ResponseEntity.ok(ApiResponse.success(workScheduleService.getHolidays(year, from, to)));
    }

    @Operation(summary = "Tạo hoặc cập nhật ngày lễ / khoảng ngày nghỉ lễ kèm ngày công")
    @PostMapping("/holidays")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<WorkHolidayResponse>>> createOrUpdateHolidays(
            @Valid @RequestBody UpsertHolidayRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.status(201).body(ApiResponse.created(
                workScheduleService.createOrUpdateHolidays(request, actorId)));
    }

    @Operation(summary = "Chỉnh sửa thông tin và ngày công của một ngày lễ")
    @PutMapping("/holidays/{id}")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<WorkHolidayResponse>> updateHoliday(
            @PathVariable UUID id,
            @Valid @RequestBody UpdateHolidayRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.ok(ApiResponse.success(
                workScheduleService.updateHoliday(id, request, actorId),
                "Cập nhật ngày lễ thành công"));
    }

    @Operation(summary = "Xóa ngày lễ")
    @DeleteMapping("/holidays/{id}")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteHoliday(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        workScheduleService.deleteHoliday(id, actorId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa ngày lễ"));
    }

    @Operation(summary = "Danh sách lịch ca làm việc riêng của nhân viên trong khoảng ngày")
    @GetMapping("/schedules")
    @PreAuthorize("hasAuthority('SCHEDULE_VIEW') or hasAuthority('SCHEDULE_UPDATE') or hasAuthority('ATTENDANCE_REPORT_VIEW') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<WorkScheduleResponse>>> getSchedulesInRange(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) UUID employeeId) {
        return ResponseEntity.ok(ApiResponse.success(
                workScheduleService.getSchedulesInRange(from, to, employeeId)));
    }

    @Operation(summary = "Thiết lập lịch ca làm việc riêng hàng loạt cho nhân viên")
    @PostMapping("/schedules/batch")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<WorkScheduleResponse>>> batchUpsertSchedules(
            @Valid @RequestBody BatchScheduleRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        return ResponseEntity.status(201).body(ApiResponse.created(
                workScheduleService.batchUpsertSchedules(request, actorId)));
    }

    @Operation(summary = "Xóa lịch ca làm việc riêng (khôi phục về cấu hình chung)")
    @DeleteMapping("/schedules/{id}")
    @PreAuthorize("hasAuthority('SCHEDULE_UPDATE') or hasRole('SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<Void>> deleteSchedule(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID actorId = userDetails != null ? userDetails.getUserId() : null;
        workScheduleService.deleteSchedule(id, actorId);
        return ResponseEntity.ok(ApiResponse.success(null, "Đã xóa lịch ca làm việc riêng"));
    }
}
