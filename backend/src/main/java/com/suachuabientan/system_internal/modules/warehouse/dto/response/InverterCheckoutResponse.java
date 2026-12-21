package com.suachuabientan.system_internal.modules.warehouse.dto.response;

import java.time.Instant;
import java.util.UUID;

public record InverterCheckoutResponse(
        UUID id,
        UUID inverterId,
        String inverterName,
        String qrCode,
        UUID takenBy,
        String takenByName,
        String takenByEmployeeCode,
        Instant takenAt,
        Instant returnedAt,
        UUID repairOrderId,
        String purpose,
        String customerOrProject,
        String notes,
        String checkoutStatus
) {}
