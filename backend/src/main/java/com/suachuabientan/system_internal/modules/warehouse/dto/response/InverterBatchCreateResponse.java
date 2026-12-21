package com.suachuabientan.system_internal.modules.warehouse.dto.response;

import java.util.List;

public record InverterBatchCreateResponse(
        int count,
        List<InverterItemResponse> items
) {}
