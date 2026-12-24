package com.suachuabientan.system_internal.security;

import com.suachuabientan.system_internal.common.util.JwtUtil;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

class JwtUtilTest {

    @Test
    void extractAccessTokenUsernameValidatesAccessAndRejectsRefreshTokens() {
        JwtUtil jwtUtil = new JwtUtil(
                "test-secret-key-must-be-at-least-32-bytes-long-for-hs256",
                86_400_000L,
                2_592_000_000L
        );

        UUID userId = UUID.randomUUID();
        String access = jwtUtil.generateAccessToken(userId, "alice", "ADMIN", List.of("REPAIR_VIEW"));
        String refresh = jwtUtil.generateRefreshToken(userId);

        assertEquals("alice", jwtUtil.extractAccessTokenUsername(access));
        assertNull(jwtUtil.extractAccessTokenUsername(refresh));
        assertNull(jwtUtil.extractAccessTokenUsername("not-a-jwt"));
        assertEquals(86_400L, jwtUtil.getAccessTokenExpirationSeconds());
    }
}
