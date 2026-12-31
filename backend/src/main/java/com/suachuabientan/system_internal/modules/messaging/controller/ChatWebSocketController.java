package com.suachuabientan.system_internal.modules.messaging.controller;

import com.suachuabientan.system_internal.modules.messaging.dto.request.SendMessageWSRequest;
import com.suachuabientan.system_internal.modules.messaging.dto.response.MessageResponse;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.simp.annotation.SendToUser;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Controller;

import java.security.Principal;

@Controller
@RequiredArgsConstructor
public class ChatWebSocketController {
    private final MessagingService messagingService;

    @MessageMapping("/messages.send")
    @SendToUser("/queue/messages")
    @PreAuthorize("hasAuthority('MESSAGE_SEND') or hasRole('SUPER_ADMIN')")
    public MessageResponse send(
            @Valid SendMessageWSRequest request,
            Principal principal) {
        if (!(principal instanceof Authentication authentication)
                || !(authentication.getPrincipal() instanceof CustomUserDetails userDetails)) {
            throw new AccessDeniedException("WebSocket authentication required");
        }
        return messagingService.sendMessage(request, userDetails.getUserId());
    }
}
