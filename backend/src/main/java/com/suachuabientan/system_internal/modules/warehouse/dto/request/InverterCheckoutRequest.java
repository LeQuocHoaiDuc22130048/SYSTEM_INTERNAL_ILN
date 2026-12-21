package com.suachuabientan.system_internal.modules.warehouse.dto.request;

import java.util.UUID;

public record InverterCheckoutRequest(
        UUID repairOrderId,
        String purpose,
        String customerOrProject,
        String note
) {}
