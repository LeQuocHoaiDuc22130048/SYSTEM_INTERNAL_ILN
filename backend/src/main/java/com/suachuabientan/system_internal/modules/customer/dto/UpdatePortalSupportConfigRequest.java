package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UpdatePortalSupportConfigRequest {

    @NotBlank(message = "Số hotline không được để trống")
    private String hotlineNumber;

    private String hotlineLabel;

    @NotBlank(message = "Đường dẫn Zalo không được để trống")
    private String zaloUrl;

    private String zaloLabel;

    private String workingHours;

    private String workshopAddress;

    private String mapUrl;

    private Double latitude;

    private Double longitude;

    private String mapImageUrl;

    private String bankName;

    private String bankBin;

    private String bankAccountNumber;

    private String bankAccountHolder;

    private String warrantyPolicy;
}
