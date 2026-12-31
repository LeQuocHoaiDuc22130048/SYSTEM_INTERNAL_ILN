package com.suachuabientan.system_internal.security.filter;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.MediaType;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * Rate-limiting servlet filter protecting sensitive public/auth endpoints
 * against brute-force and abuse. Uses {@link ObjectProvider} so WebMvcTest slices
 * that do not load {@link RateLimiterService} remain unaffected.
 */
@Slf4j
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class RateLimitFilter extends OncePerRequestFilter {

    private final ObjectProvider<RateLimiterService> rateLimiterProvider;
    private final boolean enabled;
    private final int loginMaxRequests;
    private final long loginWindowSeconds;
    private final int registerMaxRequests;
    private final long registerWindowSeconds;
    private final int otpMaxRequests;
    private final long otpWindowSeconds;
    private final int portalMaxRequests;
    private final long portalWindowSeconds;

    public RateLimitFilter(
            ObjectProvider<RateLimiterService> rateLimiterProvider,
            @Value("${app.rate-limit.enabled:true}") boolean enabled,
            @Value("${app.rate-limit.login.max-requests:15}") int loginMaxRequests,
            @Value("${app.rate-limit.login.window-seconds:60}") long loginWindowSeconds,
            @Value("${app.rate-limit.register.max-requests:5}") int registerMaxRequests,
            @Value("${app.rate-limit.register.window-seconds:60}") long registerWindowSeconds,
            @Value("${app.rate-limit.otp.max-requests:5}") int otpMaxRequests,
            @Value("${app.rate-limit.otp.window-seconds:300}") long otpWindowSeconds,
            @Value("${app.rate-limit.portal.max-requests:60}") int portalMaxRequests,
            @Value("${app.rate-limit.portal.window-seconds:60}") long portalWindowSeconds) {
        this.rateLimiterProvider = rateLimiterProvider;
        this.enabled = enabled;
        this.loginMaxRequests = loginMaxRequests;
        this.loginWindowSeconds = loginWindowSeconds;
        this.registerMaxRequests = registerMaxRequests;
        this.registerWindowSeconds = registerWindowSeconds;
        this.otpMaxRequests = otpMaxRequests;
        this.otpWindowSeconds = otpWindowSeconds;
        this.portalMaxRequests = portalMaxRequests;
        this.portalWindowSeconds = portalWindowSeconds;
    }

    @Override
    protected void doFilterInternal(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull FilterChain filterChain) throws ServletException, IOException {

        if (!enabled) {
            filterChain.doFilter(request, response);
            return;
        }

        RateLimiterService limiter = rateLimiterProvider.getIfAvailable();
        if (limiter == null) {
            filterChain.doFilter(request, response);
            return;
        }

        Rule rule = resolveRule(request.getMethod(), request.getRequestURI());
        if (rule == null) {
            filterChain.doFilter(request, response);
            return;
        }

        String clientIp = extractClientIp(request);
        String bucketKey = rule.bucketPrefix() + ":" + clientIp;
        RateLimiterService.RateLimitDecision decision =
                limiter.check(bucketKey, rule.maxRequests(), rule.windowSeconds());

        response.setHeader("X-RateLimit-Limit", Integer.toString(rule.maxRequests()));
        response.setHeader("X-RateLimit-Remaining", Long.toString(decision.remaining()));

        if (!decision.allowed()) {
            log.warn("Rate limit exceeded: rule={}, ip={}, uri={}",
                    rule.bucketPrefix(), clientIp, request.getRequestURI());
            response.setStatus(429);
            response.setHeader("Retry-After", Long.toString(decision.retryAfterSeconds()));
            response.setCharacterEncoding(StandardCharsets.UTF_8.name());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            response.getWriter().write(
                    "{\"status\":429,\"message\":\"Quá nhiều yêu cầu. Vui lòng thử lại sau.\",\"retryAfterSeconds\":"
                            + decision.retryAfterSeconds() + "}"
            );
            return;
        }

        filterChain.doFilter(request, response);
    }

    private Rule resolveRule(String method, String uri) {
        if (uri == null || "OPTIONS".equalsIgnoreCase(method)) {
            return null;
        }
        if ("POST".equalsIgnoreCase(method)) {
            if ("/api/v1/auth/login".equals(uri) || "/api/v1/auth/google".equals(uri) || "/api/v1/auth/refresh".equals(uri)) {
                return new Rule("auth_login", loginMaxRequests, loginWindowSeconds);
            }
            if ("/api/v1/auth/register".equals(uri)) {
                return new Rule("auth_register", registerMaxRequests, registerWindowSeconds);
            }
            if ("/api/v1/auth/forgot-password".equals(uri) || "/api/v1/auth/forgot-password/otp".equals(uri)) {
                return new Rule("auth_otp", otpMaxRequests, otpWindowSeconds);
            }
        }
        if (uri.startsWith("/api/v1/portal/")) {
            return new Rule("public_portal", portalMaxRequests, portalWindowSeconds);
        }
        return null;
    }

    private String extractClientIp(HttpServletRequest request) {
        String forwarded = request.getHeader("X-Forwarded-For");
        if (StringUtils.hasText(forwarded)) {
            int comma = forwarded.indexOf(',');
            String first = comma > 0 ? forwarded.substring(0, comma) : forwarded;
            if (StringUtils.hasText(first)) {
                return first.trim();
            }
        }
        String realIp = request.getHeader("X-Real-IP");
        if (StringUtils.hasText(realIp)) {
            return realIp.trim();
        }
        String remote = request.getRemoteAddr();
        return StringUtils.hasText(remote) ? remote : "unknown";
    }

    private record Rule(String bucketPrefix, int maxRequests, long windowSeconds) {}
}
