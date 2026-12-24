package com.suachuabientan.system_internal.modules.auth.dto.request;

import jakarta.validation.constraints.NotBlank;

public record LinkGoogleAccountRequest(
        @NotBlank(message = "Google ID token không được để trống")
        String idToken
) {
}
