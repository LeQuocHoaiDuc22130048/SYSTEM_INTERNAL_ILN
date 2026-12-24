package com.suachuabientan.system_internal.security;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.util.MediaUrlSigner;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.repair.controller.RepairMediaController;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class MediaUrlSignerTest {

    @Test
    void signsVerifiesAndStripsRepairMediaUrls() {
        MediaUrlSigner signer = new MediaUrlSigner("test-signing-secret-at-least-32-bytes-long", 3600);

        String raw = "/api/v1/repair-media/sample-proof.jpg";
        String signed = signer.signRepairMediaUrl(raw);
        assertTrue(signed.startsWith(raw + "?exp="));
        assertTrue(signed.contains("&sig="));

        // Extract exp and sig
        String query = signed.substring(signed.indexOf('?') + 1);
        String[] parts = query.split("&");
        long exp = Long.parseLong(parts[0].substring("exp=".length()));
        String sig = parts[1].substring("sig=".length());

        assertTrue(signer.verifyRepairMediaSignature("sample-proof.jpg", exp, sig));
        assertFalse(signer.verifyRepairMediaSignature("other-file.jpg", exp, sig));
        assertFalse(signer.verifyRepairMediaSignature("sample-proof.jpg", Instant.now().getEpochSecond() - 10, sig));
        assertEquals(raw, signer.stripSignatureParams(signed));

        // Non-repair URLs untouched
        assertEquals("https://example.com/a.png", signer.signRepairMediaUrl("https://example.com/a.png"));
    }

    @Test
    void repairMediaControllerRejectsUnsignedUnauthenticatedAccessAndAllowsSignedOrAuthenticated() {
        RepairMediaStorageService storage = mock(RepairMediaStorageService.class);
        MediaUrlSigner signer = new MediaUrlSigner("test-signing-secret-at-least-32-bytes-long", 3600);

        RepairMediaController controller = new RepairMediaController(storage);
        controller.setMediaUrlSigner(signer);

        // Unauthenticated & unsigned -> 401
        BusinessException ex = assertThrows(BusinessException.class,
                () -> controller.getMedia("secret-proof.jpg", null, null, null));
        assertEquals(401, ex.getStatusCode());
        verifyNoInteractions(storage);

        // Authenticated user (mobile/admin with Bearer JWT) -> allowed
        UserEntity user = new UserEntity();
        user.setId(UUID.randomUUID());
        user.setUsername("staff");
        user.setRole(UserRole.TECHNICIAN);
        user.setStatus(UserStatus.ACTIVE);
        CustomUserDetails details = new CustomUserDetails(user);
        when(storage.load("secret-proof.jpg")).thenReturn(
                new RepairMediaStorageService.DownloadedMedia(
                        mock(io.minio.GetObjectResponse.class), "image/jpeg", 0));

        assertEquals(200, controller.getMedia("secret-proof.jpg", null, null, details).getStatusCode().value());

        // Valid signed URL without JWT -> allowed
        long exp = Instant.now().getEpochSecond() + 300;
        String sig = signer.computeSignature("secret-proof.jpg", exp);
        assertEquals(200, controller.getMedia("secret-proof.jpg", exp, sig, null).getStatusCode().value());
    }
}
