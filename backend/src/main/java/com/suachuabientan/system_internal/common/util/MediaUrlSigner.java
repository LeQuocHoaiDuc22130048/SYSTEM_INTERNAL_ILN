package com.suachuabientan.system_internal.common.util;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;

/**
 * Generates and verifies time-limited HMAC-SHA256 signatures for
 * {@code /api/v1/repair-media/{storedName}} URLs so browser {@code <img>}/{@code <video>}
 * tags and public tracking views work without exposing unauthenticated storage access.
 */
@Slf4j
@Component
public class MediaUrlSigner {

    public static final String REPAIR_MEDIA_PREFIX = "/api/v1/repair-media/";
    private static final String HMAC_ALGORITHM = "HmacSHA256";

    private final byte[] signingKey;
    private final long defaultTtlSeconds;

    public MediaUrlSigner(
            @Value("${app.media.signing-secret:${application.security.jwt.secret-key}}") String secret,
            @Value("${app.media.signed-url-ttl-seconds:3600}") long defaultTtlSeconds) {
        this.signingKey = deriveKey(secret);
        this.defaultTtlSeconds = Math.max(60L, defaultTtlSeconds);
    }

    public String signRepairMediaUrl(String rawUrl) {
        if (!StringUtils.hasText(rawUrl)) {
            return rawUrl;
        }
        String trimmed = rawUrl.trim();
        if (!trimmed.startsWith(REPAIR_MEDIA_PREFIX)) {
            return rawUrl;
        }

        String cleanUrl = stripSignatureParams(trimmed);
        String storedName = cleanUrl.substring(REPAIR_MEDIA_PREFIX.length());
        if (!StringUtils.hasText(storedName) || storedName.contains("/") || storedName.contains("..")) {
            return rawUrl;
        }

        long exp = Instant.now().getEpochSecond() + defaultTtlSeconds;
        String sig = computeSignature(storedName, exp);
        return cleanUrl + "?exp=" + exp + "&sig=" + sig;
    }

    public String stripSignatureParams(String url) {
        if (!StringUtils.hasText(url)) {
            return url;
        }
        String trimmed = url.trim();
        if (!trimmed.startsWith(REPAIR_MEDIA_PREFIX)) {
            return url;
        }
        int queryIdx = trimmed.indexOf('?');
        if (queryIdx < 0) {
            return trimmed;
        }
        String query = trimmed.substring(queryIdx + 1);
        if (query.contains("exp=") && query.contains("sig=")) {
            return trimmed.substring(0, queryIdx);
        }
        return trimmed;
    }

    public boolean verifyRepairMediaSignature(String storedName, Long exp, String sig) {
        if (!StringUtils.hasText(storedName) || exp == null || !StringUtils.hasText(sig)) {
            return false;
        }
        if (exp < Instant.now().getEpochSecond()) {
            return false;
        }
        String expected = computeSignature(storedName, exp);
        return MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8),
                sig.getBytes(StandardCharsets.UTF_8)
        );
    }

    public String computeSignature(String storedName, long expEpochSeconds) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(new SecretKeySpec(signingKey, HMAC_ALGORITHM));
            byte[] payload = (storedName + ":" + expEpochSeconds).getBytes(StandardCharsets.UTF_8);
            byte[] digest = mac.doFinal(payload);
            return Base64.getUrlEncoder().withoutPadding().encodeToString(digest);
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to sign repair media URL", ex);
        }
    }

    private static byte[] deriveKey(String secret) {
        try {
            MessageDigest sha256 = MessageDigest.getInstance("SHA-256");
            return sha256.digest(("repair-media-url-signing:" + secret).getBytes(StandardCharsets.UTF_8));
        } catch (Exception ex) {
            throw new IllegalStateException("SHA-256 unavailable", ex);
        }
    }
}
