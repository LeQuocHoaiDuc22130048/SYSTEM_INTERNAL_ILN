package com.suachuabientan.system_internal.security;

import com.suachuabientan.system_internal.modules.terminal.service.TerminalStreamTicketService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TerminalStreamTicketServiceTest {

    @SuppressWarnings("unchecked")
    @Test
    void ticketIsSingleUseAndRejectsReplay() {
        ObjectProvider<StringRedisTemplate> emptyRedis = mock(ObjectProvider.class);
        TerminalStreamTicketService service = new TerminalStreamTicketService(emptyRedis, false, 30);

        TerminalStreamTicketService.IssuedTicket issued = service.issue("superadmin");
        assertNotNull(issued.ticket());
        assertFalse(issued.ticket().isBlank());
        assertEquals(30L, issued.expiresInSeconds());

        // First consume succeeds
        assertEquals("superadmin", service.consume(issued.ticket()));
        // Replay fails
        assertNull(service.consume(issued.ticket()));
        // Invalid ticket fails
        assertNull(service.consume("invalid-ticket"));
    }
}
