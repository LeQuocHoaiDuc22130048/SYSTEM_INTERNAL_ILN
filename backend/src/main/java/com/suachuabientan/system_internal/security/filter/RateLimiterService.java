package com.suachuabientan.system_internal.security.filter;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Fixed-window rate limiter backed by Redis (atomic INCR + EXPIRE Lua script)
 * with graceful automatic fallback to a bounded in-memory store when Redis is
 * unavailable or disabled.
 */
@Slf4j
@Service
public class RateLimiterService {

    private static final long REDIS_BACKOFF_MILLIS = 30_000L;
    private static final int MAX_LOCAL_KEYS = 10_000;

    private static final DefaultRedisScript<List> RATE_LIMIT_SCRIPT;

    static {
        RATE_LIMIT_SCRIPT = new DefaultRedisScript<>();
        RATE_LIMIT_SCRIPT.setScriptText("""
                local current = redis.call('INCR', KEYS[1])
                if current == 1 then
                    redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1]))
                end
                local ttl = redis.call('TTL', KEYS[1])
                if ttl < 0 then
                    redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1]))
                    ttl = tonumber(ARGV[1])
                end
                return {current, ttl}
                """);
        RATE_LIMIT_SCRIPT.setResultType(List.class);
    }

    private final ObjectProvider<StringRedisTemplate> redisTemplateProvider;
    private final boolean redisEnabled;
    private final AtomicLong redisRetryAfterMillis = new AtomicLong(0L);
    private final ConcurrentHashMap<String, WindowState> localCounters = new ConcurrentHashMap<>();

    public RateLimiterService(
            ObjectProvider<StringRedisTemplate> redisTemplateProvider,
            @Value("${app.rate-limit.redis.enabled:${app.cache.redis.enabled:true}}") boolean redisEnabled) {
        this.redisTemplateProvider = redisTemplateProvider;
        this.redisEnabled = redisEnabled;
    }

    public RateLimitDecision check(String bucketKey, int maxRequests, long windowSeconds) {
        if (maxRequests <= 0 || windowSeconds <= 0) {
            return new RateLimitDecision(true, 0, 0);
        }

        if (redisEnabled && System.currentTimeMillis() >= redisRetryAfterMillis.get()) {
            StringRedisTemplate redis = redisTemplateProvider.getIfAvailable();
            if (redis != null) {
                try {
                    String redisKey = "rl:" + bucketKey;
                    @SuppressWarnings("unchecked")
                    List<Object> result = redis.execute(
                            RATE_LIMIT_SCRIPT,
                            List.of(redisKey),
                            Long.toString(windowSeconds)
                    );
                    if (result != null && result.size() >= 2) {
                        long count = ((Number) result.get(0)).longValue();
                        long ttl = Math.max(1L, ((Number) result.get(1)).longValue());
                        boolean allowed = count <= maxRequests;
                        long remaining = Math.max(0L, maxRequests - count);
                        return new RateLimitDecision(allowed, remaining, allowed ? 0L : ttl);
                    }
                } catch (RuntimeException ex) {
                    redisRetryAfterMillis.set(System.currentTimeMillis() + REDIS_BACKOFF_MILLIS);
                    log.warn("Redis rate limiter unavailable, falling back to in-memory limiter for 30s: {}",
                            ex.getMessage());
                }
            }
        }

        return checkLocal(bucketKey, maxRequests, windowSeconds);
    }

    private RateLimitDecision checkLocal(String bucketKey, int maxRequests, long windowSeconds) {
        long now = System.currentTimeMillis();
        long windowMillis = windowSeconds * 1000L;

        if (localCounters.size() >= MAX_LOCAL_KEYS) {
            localCounters.entrySet().removeIf(entry -> now >= entry.getValue().expiresAtMillis);
            if (localCounters.size() >= MAX_LOCAL_KEYS) {
                localCounters.clear();
            }
        }

        WindowState state = localCounters.compute(bucketKey, (key, existing) -> {
            if (existing == null || now >= existing.expiresAtMillis) {
                return new WindowState(1, now + windowMillis);
            }
            existing.count++;
            return existing;
        });

        boolean allowed = state.count <= maxRequests;
        long remaining = Math.max(0L, maxRequests - state.count);
        long retryAfter = allowed ? 0L : Math.max(1L, (state.expiresAtMillis - now + 999L) / 1000L);
        return new RateLimitDecision(allowed, remaining, retryAfter);
    }

    public void resetLocal() {
        localCounters.clear();
    }

    private static final class WindowState {
        int count;
        final long expiresAtMillis;

        WindowState(int count, long expiresAtMillis) {
            this.count = count;
            this.expiresAtMillis = expiresAtMillis;
        }
    }

    public record RateLimitDecision(boolean allowed, long remaining, long retryAfterSeconds) {}
}
