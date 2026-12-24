package com.suachuabientan.system_internal.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.config.CacheConfig;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.auth.service.RbacService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import com.suachuabientan.system_internal.security.service.AuthCacheService;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.cache.CacheManager;
import org.springframework.data.redis.connection.RedisConnectionFactory;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class AuthCacheServiceTest {

    @SuppressWarnings("unchecked")
    private CacheManager createLocalCacheManager() {
        CacheConfig config = new CacheConfig();
        ObjectProvider<RedisConnectionFactory> emptyProvider = mock(ObjectProvider.class);
        when(emptyProvider.getIfAvailable()).thenReturn(null);
        return config.cacheManager(emptyProvider);
    }

    @Test
    void userDetailsServiceCachesAndEvictsByUserIdImmediately() {
        CacheManager cacheManager = createLocalCacheManager();
        AuthCacheService cacheService = new AuthCacheService(cacheManager, new ObjectMapper());

        UserRepository userRepo = mock(UserRepository.class);
        RbacService rbacService = mock(RbacService.class);
        UserDetailsServiceImpl service = new UserDetailsServiceImpl(userRepo, rbacService);
        service.setAuthCacheService(cacheService);

        UUID userId = UUID.randomUUID();
        UserEntity user = new UserEntity();
        user.setId(userId);
        user.setUsername("tech01");
        user.setPasswordHash("bcrypt-hash");
        user.setRole(UserRole.TECHNICIAN);
        user.setStatus(UserStatus.ACTIVE);

        when(userRepo.findByUsernameAndIsDeletedFalse("tech01")).thenReturn(Optional.of(user));
        when(rbacService.getRoleCodes(userId)).thenReturn(List.of("TECHNICIAN"));
        when(rbacService.getPermissionCodes(userId))
                .thenReturn(List.of("REPAIR_VIEW", "MESSAGING_USE"))
                .thenReturn(List.of("REPAIR_VIEW"));

        // 1st call hits DB
        CustomUserDetails first = (CustomUserDetails) service.loadUserByUsername("tech01");
        assertTrue(first.hasPermission("MESSAGING_USE"));

        // 2nd call hits cache (no extra DB/RBAC calls)
        CustomUserDetails second = (CustomUserDetails) service.loadUserByUsername("tech01");
        assertTrue(second.hasPermission("MESSAGING_USE"));
        verify(userRepo, times(1)).findByUsernameAndIsDeletedFalse("tech01");
        verify(rbacService, times(1)).getPermissionCodes(userId);

        // Evict by userId -> next call reloads fresh permissions from DB
        cacheService.evictByUserId(userId);
        CustomUserDetails third = (CustomUserDetails) service.loadUserByUsername("tech01");
        assertFalse(third.hasPermission("MESSAGING_USE"));
        assertTrue(third.hasPermission("REPAIR_VIEW"));
        verify(userRepo, times(2)).findByUsernameAndIsDeletedFalse("tech01");
        verify(rbacService, times(2)).getPermissionCodes(userId);
    }
}
