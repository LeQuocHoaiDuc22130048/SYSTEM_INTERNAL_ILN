package com.suachuabientan.system_internal.modules.auth.service;

import com.google.api.client.googleapis.auth.oauth2.GoogleIdToken;
import com.google.api.client.googleapis.auth.oauth2.GoogleIdTokenVerifier;
import com.google.api.client.http.javanet.NetHttpTransport;
import com.google.api.client.json.gson.GsonFactory;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.util.Arrays;
import java.util.List;
import java.util.Locale;

@Slf4j
@Service
public class GoogleIdTokenVerifierService {

    private final List<String> allowedClientIds;
    private final GoogleIdTokenVerifier verifier;

    public GoogleIdTokenVerifierService(
            @Value("${app.auth.google.client-ids:}") String clientIdsRaw) {
        this.allowedClientIds = Arrays.stream(clientIdsRaw == null ? new String[0] : clientIdsRaw.split(","))
                .map(String::trim)
                .filter(StringUtils::hasText)
                .distinct()
                .toList();

        if (this.allowedClientIds.isEmpty()) {
            this.verifier = null;
            log.warn("Google OAuth client IDs chưa được cấu hình (app.auth.google.client-ids)");
        } else {
            this.verifier = new GoogleIdTokenVerifier.Builder(new NetHttpTransport(), GsonFactory.getDefaultInstance())
                    .setAudience(this.allowedClientIds)
                    .build();
            log.info("GoogleIdTokenVerifierService đã khởi tạo với {} client ID(s)", this.allowedClientIds.size());
        }
    }

    public boolean isConfigured() {
        return verifier != null && !allowedClientIds.isEmpty();
    }

    public GoogleUserClaims verify(String rawIdToken) {
        if (!isConfigured()) {
            throw new BusinessException("Tính năng đăng nhập bằng Google chưa được cấu hình trên máy chủ", 503);
        }
        if (!StringUtils.hasText(rawIdToken)) {
            throw new BusinessException("Google ID token không được để trống", 400);
        }

        GoogleIdToken idToken;
        try {
            idToken = verifier.verify(rawIdToken.trim());
        } catch (Exception ex) {
            log.warn("Lỗi xác thực Google ID token: {}", ex.getMessage());
            throw new BusinessException("Không thể xác thực tài khoản Google. Vui lòng thử lại.", 401);
        }

        if (idToken == null) {
            throw new BusinessException("Phiên đăng nhập Google không hợp lệ hoặc đã hết hạn", 401);
        }

        GoogleIdToken.Payload payload = idToken.getPayload();
        String sub = payload.getSubject();
        String email = payload.getEmail();
        boolean emailVerified = Boolean.TRUE.equals(payload.getEmailVerified());
        String fullName = payload.get("name") instanceof String s ? s.trim() : null;
        String avatarUrl = payload.get("picture") instanceof String s ? s.trim() : null;

        if (!StringUtils.hasText(sub) || !StringUtils.hasText(email)) {
            throw new BusinessException("Tài khoản Google không cung cấp đủ thông tin định danh (sub/email)", 400);
        }
        if (!emailVerified) {
            throw new BusinessException("Email tài khoản Google chưa được xác minh", 403);
        }

        String normalizedEmail = email.trim().toLowerCase(Locale.ROOT);
        String resolvedName = StringUtils.hasText(fullName)
                ? fullName
                : normalizedEmail.substring(0, normalizedEmail.indexOf('@'));

        return new GoogleUserClaims(
                sub.trim(),
                normalizedEmail,
                true,
                resolvedName,
                StringUtils.hasText(avatarUrl) ? avatarUrl : null
        );
    }

    public record GoogleUserClaims(
            String sub,
            String email,
            boolean emailVerified,
            String fullName,
            String avatarUrl
    ) {}
}
