package com.suachuabientan.system_internal.modules.terminal.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.security.SecureRandom;
import java.time.Duration;
import java.util.Base64;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Issues single-use, short-lived (default 30s) opaque tickets for browser SSE
 * connections ({@code /api/v1/terminal/stream?ticket=...}) so bearer JWTs are
 * never placed in URL query strings or proxy access logs.
 */
@Slf4j
@Service
public class TerminalStreamTicketService {

    private static final SecureRandom RANDOM = new SecureRandom();
    private static final long REDIS_BACKOFF_MILLIS = 30_000L;
    private static final int MAX_LOCAL_TICKETS = 1_000;

    private final ObjectProvider<StringRedisTemplate> redisTemplateProvider;
    private final boolean redisEnabled;
    private final long ttlSeconds;
    private final AtomicLong redisRetryAfterMillis = new AtomicLong(0L);
    private final ConcurrentHashMap<String, TicketEntry> localTickets = new ConcurrentHashMap<>();

    public TerminalStreamTicketService(
            ObjectProvider<StringRedisTemplate> redisTemplateProvider,
            @Value("${app.cache.redis.enabled:true}") boolean redisEnabled,
            @Value("${app.terminal.stream-ticket-ttl-seconds:30}") long ttlSeconds) {
        this.redisTemplateProvider = redisTemplateProvider;
        this.redisEnabled = redisEnabled;
        this.ttlSeconds = Math.max(5L, ttlSeconds);
    }

    public IssuedTicket issue(String username) {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        String ticket = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);

        if (isRedisReady()) {
            StringRedisTemplate redis = redisTemplateProvider.getIfAvailable();
            if (redis != null) {
                try {
                    redis.opsForValue().set(redisKey(ticket), username, Duration.ofSeconds(ttlSeconds));
                    return new IssuedTicket(ticket, ttlSeconds);
                } catch (RuntimeException ex) {
                    tripRedisBreaker(ex);
                }
            }
        }

        long now = System.currentTimeMillis();
        if (localTickets.size() >= MAX_LOCAL_TICKETS) {
            localTickets.entrySet().removeIf(e -> now > e.getValue().expiresAtMillis());
        }
        localTickets.put(ticket, new TicketEntry(username, now + ttlSeconds * 1000L));
        return new IssuedTicket(ticket, ttlSeconds);
    }

    @Nullable
    public String consume(String ticket) {
        if (!StringUtils.hasText(ticket)) {
            return null;
        }
        String trimmed = ticket.trim();

        if (isRedisReady()) {
            StringRedisTemplate redis = redisTemplateProvider.getIfAvailable();
            if (redis != null) {
                try {
                    String username = redis.opsForValue().getAndDelete(redisKey(trimmed));
                    if (StringUtils.hasText(username)) {
                        return username;
                    }
                } catch (RuntimeException ex) {
                    tripRedisBreaker(ex);
                }
            }
        }

        TicketEntry entry = localTickets.remove(trimmed);
        if (entry == null || System.currentTimeMillis() > entry.expiresAtMillis()) {
            return null;
        }
        return entry.username();
    }

    private boolean isRedisReady() {
        return redisEnabled && System.currentTimeMillis() >= redisRetryAfterMillis.get();
    }

    private void tripRedisBreaker(RuntimeException ex) {
        redisRetryAfterMillis.set(System.currentTimeMillis() + REDIS_BACKOFF_MILLIS);
        log.warn("Redis unavailable for SSE tickets, falling back to local memory for 30s: {}", ex.getMessage());
    }

    private static String redisKey(String ticket) {
        return "sse_ticket:" + ticket;
    }

    private record TicketEntry(String username, long expiresAtMillis) {}

    public record IssuedTicket(String ticket, long expiresInSeconds) {}
}
