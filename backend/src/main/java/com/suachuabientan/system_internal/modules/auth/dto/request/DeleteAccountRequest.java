package com.suachuabientan.system_internal.modules.auth.dto.request;

public record DeleteAccountRequest(
        String password,

        String googleIdToken,

        String reason
) {
    public DeleteAccountRequest(String password, String reason) {
        this(password, null, reason);
    }
}
