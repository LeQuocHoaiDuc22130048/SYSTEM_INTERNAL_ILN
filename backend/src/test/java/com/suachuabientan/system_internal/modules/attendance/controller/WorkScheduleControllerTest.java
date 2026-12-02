package com.suachuabientan.system_internal.modules.attendance.controller;

import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.config.SecurityConfig;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkHolidayResponse;
import com.suachuabientan.system_internal.modules.attendance.dto.response.WorkScheduleConfigResponse;
import com.suachuabientan.system_internal.modules.attendance.service.WorkScheduleService;
import com.suachuabientan.system_internal.security.filter.JwtAuthFilter;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(WorkScheduleController.class)
@Import(SecurityConfig.class)
class WorkScheduleControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private WorkScheduleService workScheduleService;

    @MockBean
    private JwtAuthFilter jwtAuthFilter;

    @MockBean
    private UserDetailsServiceImpl userDetailsService;

    @MockBean
    private JwtUtil jwtUtil;

    @BeforeEach
    void setUp() throws Exception {
        Mockito.doAnswer(invocation -> {
            ((FilterChain) invocation.getArgument(2)).doFilter(invocation.getArgument(0), invocation.getArgument(1));
            return null;
        }).when(jwtAuthFilter).doFilter(any(), any(), any());
    }

    @Test
    @WithMockUser(authorities = {"SCHEDULE_VIEW"})
    void viewerCanReadConfigAndHolidaysButCannotUpdate() throws Exception {
        when(workScheduleService.getConfig()).thenReturn(new WorkScheduleConfigResponse(
                "08:00", "11:30", "13:00", "17:00", 15,
                "17:30", "20:00", 1.5, 1.5, 26.0,
                "Ca hành chính (Sáng: 08:00 - 11:30, Chiều: 13:00 - 17:00)",
                Instant.now()
        ));
        when(workScheduleService.getHolidays(2026, null, null)).thenReturn(List.of(
                new WorkHolidayResponse(UUID.randomUUID(), LocalDate.of(2026, 9, 2), "Quốc khánh 2/9", 1.0, 2.0, null)
        ));

        mockMvc.perform(get("/api/v1/attendance/schedule-config"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.morningStart").value("08:00"))
                .andExpect(jsonPath("$.data.overtimeMinCheckout").value("20:00"));

        mockMvc.perform(get("/api/v1/attendance/holidays").param("year", "2026"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].workDayCredit").value(1.0));

        mockMvc.perform(put("/api/v1/attendance/schedule-config")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "morningStart": "08:00",
                                  "morningEnd": "11:30",
                                  "afternoonStart": "13:00",
                                  "afternoonEnd": "17:00",
                                  "lateGraceMinutes": 15,
                                  "overtimeStart": "17:30",
                                  "overtimeMinCheckout": "20:00",
                                  "overtimeWorkDayCredit": 1.5,
                                  "sundayWorkDayCredit": 1.5,
                                  "standardWorkDays": 26.0
                                }
                                """))
                .andExpect(status().isForbidden());
    }

    @Test
    @WithMockUser(authorities = {"SCHEDULE_UPDATE"})
    void updaterCanModifyConfigAndHolidayCredits() throws Exception {
        when(workScheduleService.updateConfig(any(), any())).thenReturn(new WorkScheduleConfigResponse(
                "08:00", "12:00", "13:30", "17:30", 10,
                "18:00", "20:30", 2.0, 2.0, 26.0,
                "Ca hành chính (Sáng: 08:00 - 12:00, Chiều: 13:30 - 17:30)",
                Instant.now()
        ));
        UUID holidayId = UUID.randomUUID();
        when(workScheduleService.updateHoliday(any(), any(), any())).thenReturn(
                new WorkHolidayResponse(holidayId, LocalDate.of(2026, 9, 2), "Quốc khánh 2/9", 1.5, 3.0, "Sửa công lễ")
        );

        mockMvc.perform(put("/api/v1/attendance/schedule-config")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "morningStart": "08:00",
                                  "morningEnd": "12:00",
                                  "afternoonStart": "13:30",
                                  "afternoonEnd": "17:30",
                                  "lateGraceMinutes": 10,
                                  "overtimeStart": "18:00",
                                  "overtimeMinCheckout": "20:30",
                                  "overtimeWorkDayCredit": 2.0,
                                  "sundayWorkDayCredit": 2.0,
                                  "standardWorkDays": 26.0
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.overtimeStart").value("18:00"))
                .andExpect(jsonPath("$.data.overtimeWorkDayCredit").value(2.0));

        mockMvc.perform(put("/api/v1/attendance/holidays/" + holidayId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "holidayDate": "2026-09-02",
                                  "name": "Quốc khánh 2/9",
                                  "workDayCredit": 1.5,
                                  "workedWorkDayCredit": 3.0,
                                  "note": "Sửa công lễ"
                                }
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.workDayCredit").value(1.5))
                .andExpect(jsonPath("$.data.workedWorkDayCredit").value(3.0));
    }
}
