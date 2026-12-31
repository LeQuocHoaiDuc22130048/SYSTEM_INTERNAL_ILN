package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class AskSupportFaqRequest {

    @Size(max = 80, message = "Mã đơn hàng tối đa 80 ký tự")
    private String orderCode;
}
