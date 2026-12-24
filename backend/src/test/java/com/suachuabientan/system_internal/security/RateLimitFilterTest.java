package com.suachuabientan.system_internal.security;

import com.suachuabientan.system_internal.security.filter.RateLimitFilter;
import com.suachuabientan.system_internal.security.filter.RateLimiterService;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class RateLimitFilterTest {

    @SuppressWarnings("unchecked")
    @Test
    void blocksRequestsAfterThresholdWithHttp429AndRetryAfter() throws Exception {
        ObjectProvider<StringRedisTemplate> emptyRedis = mock(ObjectProvider.class);
        RateLimiterService limiterService = new RateLimiterService(emptyRedis, false);

        ObjectProvider<RateLimiterService> limiterProvider = mock(ObjectProvider.class);
        when(limiterProvider.getIfAvailable()).thenReturn(limiterService);

        RateLimitFilter filter = new RateLimitFilter(
                limiterProvider,
                true,
                2, 60,   // login max 2/min
                5, 60,
                5, 300,
                60, 60
        );

        FilterChain chain = mock(FilterChain.class);

        for (int i = 0; i < 2; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/api/v1/auth/login");
            req.setRemoteAddr("10.0.0.5");
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, chain);
            assertEquals(200, res.getStatus());
        }
        verify(chain, times(2)).doFilter(any(), any());

        // 3rd request from same IP should be blocked with 429
        MockHttpServletRequest blockedReq = new MockHttpServletRequest("POST", "/api/v1/auth/login");
        blockedReq.setRemoteAddr("10.0.0.5");
        MockHttpServletResponse blockedRes = new MockHttpServletResponse();
        filter.doFilter(blockedReq, blockedRes, chain);

        assertEquals(429, blockedRes.getStatus());
        assertNotNull(blockedRes.getHeader("Retry-After"));
        assertTrue(blockedRes.getContentAsString().contains("\"status\":429"));
        verify(chain, times(2)).doFilter(any(), any());

        // Different IP is still allowed
        MockHttpServletRequest otherIpReq = new MockHttpServletRequest("POST", "/api/v1/auth/login");
        otherIpReq.setRemoteAddr("10.0.0.6");
        MockHttpServletResponse otherIpRes = new MockHttpServletResponse();
        filter.doFilter(otherIpReq, otherIpRes, chain);
        assertEquals(200, otherIpRes.getStatus());
        verify(chain, times(3)).doFilter(any(), any());
    }
}
