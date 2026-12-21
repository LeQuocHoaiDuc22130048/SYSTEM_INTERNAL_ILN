package com.suachuabientan.system_internal.common.util;

import org.springframework.stereotype.Component;

import java.util.UUID;

@Component
public class QrCodeGenerator {
    private static final String BOARD_PREFIX = "BOARD-";
    private static final String INVERTER_PREFIX = "INV-";

    public String generateQrCode() {
        String uuid = UUID.randomUUID().toString().replace("-", "");
        return BOARD_PREFIX + uuid.substring(0, 8).toUpperCase();
    }

    public String generateInverterQrCode() {
        String uuid = UUID.randomUUID().toString().replace("-", "");
        return INVERTER_PREFIX + uuid.substring(0, 8).toUpperCase();
    }

    public boolean isValidBoardQr(String qrCode) {
        return qrCode != null && qrCode.startsWith(BOARD_PREFIX) && qrCode.length() == 14;
    }

    public boolean isValidInverterQr(String qrCode) {
        return qrCode != null && qrCode.startsWith(INVERTER_PREFIX) && qrCode.length() == 12;
    }
}
