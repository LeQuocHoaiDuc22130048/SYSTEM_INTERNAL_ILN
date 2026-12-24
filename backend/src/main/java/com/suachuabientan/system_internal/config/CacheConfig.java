package com.suachuabientan.system_internal.config;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cache.Cache;
import org.springframework.cache.CacheManager;
import org.springframework.cache.annotation.CachingConfigurer;
import org.springframework.cache.annotation.EnableCaching;
import org.springframework.cache.interceptor.CacheErrorHandler;
import org.springframework.cache.support.SimpleValueWrapper;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.redis.cache.RedisCacheConfiguration;
import org.springframework.data.redis.cache.RedisCacheManager;
import org.springframework.data.redis.connection.RedisConnectionFactory;
import org.springframework.data.redis.serializer.RedisSerializationContext;
import org.springframework.data.redis.serializer.StringRedisSerializer;
import org.springframework.lang.NonNull;
import org.springframework.lang.Nullable;

import java.time.Duration;
import java.util.Collection;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.Callable;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

@Slf4j
@Configuration
@EnableCaching
public class CacheConfig implements CachingConfigurer {

    public static final String USER_DETAILS_CACHE = "userDetails";
    public static final String USER_ID_INDEX_CACHE = "userIdIndex";
    public static final String DASHBOARD_SUMMARY_CACHE = "dashboardSummary";

    private static final Set<String> CACHE_NAMES = Set.of(
            USER_DETAILS_CACHE,
            USER_ID_INDEX_CACHE,
            DASHBOARD_SUMMARY_CACHE
    );

    @Value("${app.cache.redis.enabled:true}")
    private boolean redisCacheEnabled;

    @Value("${app.cache.auth-ttl-seconds:300}")
    private long authTtlSeconds;

    @Value("${app.cache.dashboard-ttl-seconds:30}")
    private long dashboardTtlSeconds;

    @Bean
    public CacheManager cacheManager(ObjectProvider<RedisConnectionFactory> redisConnectionFactoryProvider) {
        Map<String, Duration> ttls = Map.of(
                USER_DETAILS_CACHE, Duration.ofSeconds(Math.max(5, authTtlSeconds)),
                USER_ID_INDEX_CACHE, Duration.ofSeconds(Math.max(5, authTtlSeconds)),
                DASHBOARD_SUMMARY_CACHE, Duration.ofSeconds(Math.max(5, dashboardTtlSeconds))
        );

        RedisCacheManager redisDelegate = null;
        RedisConnectionFactory connectionFactory = redisCacheEnabled
                ? redisConnectionFactoryProvider.getIfAvailable()
                : null;

        if (connectionFactory != null) {
            RedisCacheConfiguration baseConfig = RedisCacheConfiguration.defaultCacheConfig()
                    .entryTtl(Duration.ofSeconds(Math.max(5, authTtlSeconds)))
                    .disableCachingNullValues()
                    .serializeKeysWith(RedisSerializationContext.SerializationPair.fromSerializer(new StringRedisSerializer()))
                    .serializeValuesWith(RedisSerializationContext.SerializationPair.fromSerializer(new StringRedisSerializer()));

            Map<String, RedisCacheConfiguration> perCache = new ConcurrentHashMap<>();
            ttls.forEach((name, ttl) -> perCache.put(name, baseConfig.entryTtl(ttl)));

            redisDelegate = RedisCacheManager.builder(connectionFactory)
                    .cacheDefaults(baseConfig)
                    .withInitialCacheConfigurations(perCache)
                    .build();
            log.info("CacheManager initialized with Redis primary + in-memory TTL graceful fallback");
        } else {
            log.info("CacheManager initialized with local in-memory TTL cache (Redis disabled or unavailable)");
        }

        return new ResilientCacheManager(redisDelegate, ttls);
    }

    @Override
    public CacheErrorHandler errorHandler() {
        return new CacheErrorHandler() {
            @Override
            public void handleCacheGetError(RuntimeException exception, Cache cache, Object key) {
                log.warn("Cache GET error on {}: {}", cache.getName(), exception.getMessage());
            }

            @Override
            public void handleCachePutError(RuntimeException exception, Cache cache, Object key, Object value) {
                log.warn("Cache PUT error on {}: {}", cache.getName(), exception.getMessage());
            }

            @Override
            public void handleCacheEvictError(RuntimeException exception, Cache cache, Object key) {
                log.warn("Cache EVICT error on {}: {}", cache.getName(), exception.getMessage());
            }

            @Override
            public void handleCacheClearError(RuntimeException exception, Cache cache) {
                log.warn("Cache CLEAR error on {}: {}", cache.getName(), exception.getMessage());
            }
        };
    }

    /**
     * CacheManager that tries Redis first (with a 30s circuit-breaker backoff on connectivity errors)
     * and gracefully falls back to a bounded in-memory TTL cache.
     */
    static final class ResilientCacheManager implements CacheManager {
        private static final long REDIS_BACKOFF_MILLIS = 30_000L;
        private final RedisCacheManager redisDelegate;
        private final Map<String, ResilientCache> caches = new ConcurrentHashMap<>();
        private final AtomicLong redisRetryAfterMillis = new AtomicLong(0L);

        ResilientCacheManager(@Nullable RedisCacheManager redisDelegate, Map<String, Duration> ttls) {
            this.redisDelegate = redisDelegate;
            for (String name : CACHE_NAMES) {
                Duration ttl = ttls.getOrDefault(name, Duration.ofMinutes(5));
                caches.put(name, new ResilientCache(name, ttl, redisDelegate, redisRetryAfterMillis));
            }
        }

        @Override
        public Cache getCache(@NonNull String name) {
            return caches.computeIfAbsent(
                    name,
                    n -> new ResilientCache(n, Duration.ofMinutes(5), redisDelegate, redisRetryAfterMillis)
            );
        }

        @Override
        @NonNull
        public Collection<String> getCacheNames() {
            return caches.keySet();
        }
    }

    static final class ResilientCache implements Cache {
        private static final int MAX_LOCAL_ENTRIES = 2_000;

        private final String name;
        private final long ttlMillis;
        private final RedisCacheManager redisDelegate;
        private final AtomicLong redisRetryAfterMillis;
        private final ConcurrentHashMap<Object, LocalEntry> localStore = new ConcurrentHashMap<>();

        ResilientCache(
                String name,
                Duration ttl,
                @Nullable RedisCacheManager redisDelegate,
                AtomicLong redisRetryAfterMillis) {
            this.name = name;
            this.ttlMillis = ttl.toMillis();
            this.redisDelegate = redisDelegate;
            this.redisRetryAfterMillis = redisRetryAfterMillis;
        }

        @Override
        @NonNull
        public String getName() {
            return name;
        }

        @Override
        @NonNull
        public Object getNativeCache() {
            return localStore;
        }

        @Override
        @Nullable
        public ValueWrapper get(@NonNull Object key) {
            if (isRedisAvailable()) {
                try {
                    Cache redisCache = redisDelegate.getCache(name);
                    if (redisCache != null) {
                        return redisCache.get(key);
                    }
                } catch (RuntimeException ex) {
                    tripRedisBreaker("GET", ex);
                }
            }
            return getLocal(key);
        }

        @Override
        @SuppressWarnings("unchecked")
        @Nullable
        public <T> T get(@NonNull Object key, @Nullable Class<T> type) {
            ValueWrapper wrapper = get(key);
            if (wrapper == null) {
                return null;
            }
            Object value = wrapper.get();
            if (value == null) {
                return null;
            }
            if (type != null && !type.isInstance(value)) {
                return null;
            }
            return (T) value;
        }

        @Override
        @SuppressWarnings("unchecked")
        @Nullable
        public <T> T get(@NonNull Object key, @NonNull Callable<T> valueLoader) {
            ValueWrapper existing = get(key);
            if (existing != null) {
                return (T) existing.get();
            }
            try {
                T computed = valueLoader.call();
                if (computed != null) {
                    put(key, computed);
                }
                return computed;
            } catch (Exception ex) {
                throw new ValueRetrievalException(key, valueLoader, ex);
            }
        }

        @Override
        public void put(@NonNull Object key, @Nullable Object value) {
            if (value == null) {
                evict(key);
                return;
            }
            if (isRedisAvailable()) {
                try {
                    Cache redisCache = redisDelegate.getCache(name);
                    if (redisCache != null) {
                        redisCache.put(key, value);
                        return;
                    }
                } catch (RuntimeException ex) {
                    tripRedisBreaker("PUT", ex);
                }
            }
            putLocal(key, value);
        }

        @Override
        public void evict(@NonNull Object key) {
            localStore.remove(key);
            if (isRedisAvailable()) {
                try {
                    Cache redisCache = redisDelegate.getCache(name);
                    if (redisCache != null) {
                        redisCache.evict(key);
                    }
                } catch (RuntimeException ex) {
                    tripRedisBreaker("EVICT", ex);
                }
            }
        }

        @Override
        public void clear() {
            localStore.clear();
            if (isRedisAvailable()) {
                try {
                    Cache redisCache = redisDelegate.getCache(name);
                    if (redisCache != null) {
                        redisCache.clear();
                    }
                } catch (RuntimeException ex) {
                    tripRedisBreaker("CLEAR", ex);
                }
            }
        }

        private boolean isRedisAvailable() {
            return redisDelegate != null && System.currentTimeMillis() >= redisRetryAfterMillis.get();
        }

        private void tripRedisBreaker(String op, RuntimeException ex) {
            long until = System.currentTimeMillis() + ResilientCacheManager.REDIS_BACKOFF_MILLIS;
            redisRetryAfterMillis.set(until);
            log.warn("Redis cache {} failed on '{}', falling back to local memory for 30s: {}",
                    op, name, ex.getMessage());
        }

        @Nullable
        private ValueWrapper getLocal(Object key) {
            LocalEntry entry = localStore.get(key);
            if (entry == null) {
                return null;
            }
            if (System.currentTimeMillis() > entry.expiresAtMillis()) {
                localStore.remove(key, entry);
                return null;
            }
            return new SimpleValueWrapper(entry.value());
        }

        private void putLocal(Object key, Object value) {
            if (localStore.size() >= MAX_LOCAL_ENTRIES) {
                long now = System.currentTimeMillis();
                localStore.entrySet().removeIf(e -> now > e.getValue().expiresAtMillis());
                if (localStore.size() >= MAX_LOCAL_ENTRIES) {
                    localStore.clear();
                }
            }
            localStore.put(key, new LocalEntry(value, System.currentTimeMillis() + ttlMillis));
        }

        private record LocalEntry(Object value, long expiresAtMillis) {}
    }
}
