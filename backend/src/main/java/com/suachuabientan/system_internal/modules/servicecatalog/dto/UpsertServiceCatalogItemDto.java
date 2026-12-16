package com.suachuabientan.system_internal.modules.servicecatalog.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UpsertServiceCatalogItemDto {

    @Size(max = 60, message = "Mã dịch vụ tối đa 60 ký tự")
    private String code;

    @NotBlank(message = "Tên dịch vụ không được để trống")
    @Size(max = 200, message = "Tên dịch vụ tối đa 200 ký tự")
    private String title;

    @Size(max = 300, message = "Mô tả ngắn tối đa 300 ký tự")
    private String subtitle;

    private String description;

    private List<String> highlights;

    private String highlightsJson;

    @Size(max = 150, message = "Thời gian xử lý tối đa 150 ký tự")
    private String processingTime;

    @Size(max = 50)
    private String iconKey;

    @Size(max = 500)
    private String imageUrl;

    @Size(max = 80)
    private String primaryCtaLabel;

    @Size(max = 80)
    private String secondaryCtaLabel;

    private Integer displayOrder;

    private Boolean isActive;
}
