package com.suachuabientan.system_internal.security.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.config.CacheConfig;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.cache.Cache;
import org.springframework.cache.CacheManager;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Cache-aside layer for {@link CustomUserDetails} backed by {@link CacheManager}
 * (Redis with graceful local TTL fallback). Supports immediate eviction on
 * permission, role, status, or password mutations.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AuthCacheService {

    private final CacheManager cacheManager;
    private final ObjectMapper objectMapper;

    @Nullable
    public CustomUserDetails getUserDetails(String username) {
        if (!StringUtils.hasText(username)) {
            return null;
        }
        Cache cache = cacheManager.getCache(CacheConfig.USER_DETAILS_CACHE);
        if (cache == null) {
            return null;
        }
        String raw = cache.get(username, String.class);
        if (!StringUtils.hasText(raw)) {
            return null;
        }
        try {
            CachedAuthUser cached = objectMapper.readValue(raw, CachedAuthUser.class);
            return new CustomUserDetails(
                    cached.userId(),
                    cached.username(),
                    cached.password(),
                    cached.role(),
                    cached.active(),
                    cached.roles() == null ? List.of() : cached.roles(),
                    cached.permissions() == null ? List.of() : cached.permissions()
            );
        } catch (Exception ex) {
            log.warn("Failed to deserialize cached auth user '{}', evicting entry: {}", username, ex.getMessage());
            cache.evict(username);
            return null;
        }
    }

    public void putUserDetails(CustomUserDetails details) {
        if (details == null || !StringUtils.hasText(details.getUsername())) {
            return;
        }
        Cache userCache = cacheManager.getCache(CacheConfig.USER_DETAILS_CACHE);
        if (userCache == null) {
            return;
        }
        try {
            CachedAuthUser payload = new CachedAuthUser(
                    details.getUserId(),
                    details.getUsername(),
                    details.getPassword(),
                    details.getRole(),
                    details.isActive(),
                    new ArrayList<>(details.getRoles()),
                    new ArrayList<>(details.getPermissions())
            );
            userCache.put(details.getUsername(), objectMapper.writeValueAsString(payload));

            if (details.getUserId() != null) {
                Cache indexCache = cacheManager.getCache(CacheConfig.USER_ID_INDEX_CACHE);
                if (indexCache != null) {
                    indexCache.put(details.getUserId().toString(), details.getUsername());
                }
            }
        } catch (Exception ex) {
            log.warn("Failed to serialize auth user '{}' into cache: {}", details.getUsername(), ex.getMessage());
        }
    }

    public void evictByUsername(@Nullable String username) {
        if (!StringUtils.hasText(username)) {
            return;
        }
        Cache userCache = cacheManager.getCache(CacheConfig.USER_DETAILS_CACHE);
        if (userCache != null) {
            userCache.evict(username);
        }
    }

    public void evictByUserId(@Nullable UUID userId) {
        if (userId == null) {
            return;
        }
        Cache indexCache = cacheManager.getCache(CacheConfig.USER_ID_INDEX_CACHE);
        String key = userId.toString();
        String username = indexCache != null ? indexCache.get(key, String.class) : null;
        if (StringUtils.hasText(username)) {
            evictByUsername(username);
            indexCache.evict(key);
        } else {
            // Index miss: conservatively clear userDetails cache so revoked rights never linger.
            evictAll();
        }
    }

    public void evictUser(@Nullable UUID userId, @Nullable String username) {
        if (StringUtils.hasText(username)) {
            evictByUsername(username);
            if (userId != null) {
                Cache indexCache = cacheManager.getCache(CacheConfig.USER_ID_INDEX_CACHE);
                if (indexCache != null) {
                    indexCache.evict(userId.toString());
                }
            }
        } else {
            evictByUserId(userId);
        }
    }

    public void evictAll() {
        Cache userCache = cacheManager.getCache(CacheConfig.USER_DETAILS_CACHE);
        if (userCache != null) {
            userCache.clear();
        }
        Cache indexCache = cacheManager.getCache(CacheConfig.USER_ID_INDEX_CACHE);
        if (indexCache != null) {
            indexCache.clear();
        }
    }

    public record CachedAuthUser(
            UUID userId,
            String username,
            String password,
            String role,
            boolean active,
            List<String> roles,
            List<String> permissions
    ) {}
}
