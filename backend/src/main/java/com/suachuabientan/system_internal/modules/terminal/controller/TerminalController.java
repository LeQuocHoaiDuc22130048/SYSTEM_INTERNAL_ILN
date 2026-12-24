package com.suachuabientan.system_internal.modules.terminal.controller;

import com.suachuabientan.system_internal.common.dto.ApiResponse;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.terminal.dto.SystemActivityDto;
import com.suachuabientan.system_internal.modules.terminal.dto.TerminalCommandRequest;
import com.suachuabientan.system_internal.modules.terminal.dto.TerminalCommandResponse;
import com.suachuabientan.system_internal.modules.terminal.service.SystemActivityBuffer;
import com.suachuabientan.system_internal.modules.terminal.service.TerminalCommandService;
import com.suachuabientan.system_internal.modules.terminal.service.TerminalStreamTicketService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.util.StringUtils;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.util.List;

@Tag(name = "Terminal & Activity Management", description = "Quản lý dòng lệnh và luồng hoạt động trực tiếp trên website")
@RestController
@RequestMapping("/api/v1/terminal")
@RequiredArgsConstructor
@PreAuthorize("hasAuthority('SYSTEM_TERMINAL') or hasRole('SUPER_ADMIN')")
public class TerminalController {

    private final TerminalCommandService commandService;
    private final SystemActivityBuffer activityBuffer;

    private TerminalStreamTicketService ticketService;
    private UserDetailsServiceImpl userDetailsService;

    @Autowired(required = false)
    public void setTicketService(TerminalStreamTicketService ticketService) {
        this.ticketService = ticketService;
    }

    @Autowired(required = false)
    public void setUserDetailsService(UserDetailsServiceImpl userDetailsService) {
        this.userDetailsService = userDetailsService;
    }

    @Operation(summary = "Thực thi câu lệnh quản trị terminal")
    @PostMapping("/exec")
    public ResponseEntity<ApiResponse<TerminalCommandResponse>> executeCommand(
            @Valid @RequestBody TerminalCommandRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String username = userDetails != null ? userDetails.getUsername() : "admin";
        TerminalCommandResponse response = commandService.execute(request.command(), username);
        return ResponseEntity.ok(ApiResponse.success(response, "Thực thi lệnh thành công"));
    }

    @Operation(summary = "Lấy danh sách các hoạt động gần đây")
    @GetMapping("/activities")
    public ResponseEntity<ApiResponse<List<SystemActivityDto>>> getRecentActivities(
            @RequestParam(defaultValue = "50") int limit,
            @RequestParam(required = false) String category) {
        List<SystemActivityDto> list = activityBuffer.getRecent(limit, category);
        return ResponseEntity.ok(ApiResponse.success(list, "Lấy danh sách hoạt động thành công"));
    }

    @Operation(summary = "Cấp ticket dùng 1 lần (30s) để mở kết nối SSE stream an toàn mà không đưa JWT lên URL")
    @PostMapping("/stream-ticket")
    public ResponseEntity<ApiResponse<TerminalStreamTicketService.IssuedTicket>> issueStreamTicket(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        if (userDetails == null || ticketService == null) {
            throw new BusinessException("Không thể cấp ticket kết nối stream", 401);
        }
        TerminalStreamTicketService.IssuedTicket issued = ticketService.issue(userDetails.getUsername());
        return ResponseEntity.ok(ApiResponse.success(issued, "Cấp ticket stream thành công"));
    }

    @Operation(summary = "Kết nối luồng nhật ký hoạt động thời gian thực (SSE Stream)")
    @PreAuthorize("permitAll()")
    @GetMapping(value = "/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter streamActivities(
            @RequestParam(required = false) String ticket,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        if (userDetails != null) {
            if (!userDetails.isAccountNonLocked() || !userDetails.hasPermission("SYSTEM_TERMINAL")) {
                throw new BusinessException("Không có quyền truy cập terminal stream", 403);
            }
            return activityBuffer.createEmitter(userDetails.getUsername());
        }

        if (!StringUtils.hasText(ticket) || ticketService == null || userDetailsService == null) {
            throw new BusinessException("Yêu cầu xác thực để kết nối terminal stream", 401);
        }

        String username = ticketService.consume(ticket);
        if (!StringUtils.hasText(username)) {
            throw new BusinessException("Ticket kết nối stream không hợp lệ hoặc đã hết hạn", 401);
        }

        try {
            CustomUserDetails resolved = (CustomUserDetails) userDetailsService.loadUserByUsername(username);
            if (!resolved.isAccountNonLocked() || !resolved.hasPermission("SYSTEM_TERMINAL")) {
                throw new BusinessException("Không có quyền truy cập terminal stream", 403);
            }
            return activityBuffer.createEmitter(resolved.getUsername());
        } catch (UsernameNotFoundException ex) {
            throw new BusinessException("Tài khoản không tồn tại", 401);
        }
    }
}
