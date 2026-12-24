package com.suachuabientan.system_internal.modules.customer.dto;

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
public class UpdateAboutUsRequest {

    @Size(max = 150, message = "Tiêu đề mục không vượt quá 150 ký tự")
    private String aboutSectionTitle;

    @Size(max = 200, message = "Tên thương hiệu trên thẻ không vượt quá 200 ký tự")
    private String aboutCardTitle;

    @Size(max = 250, message = "Tiêu đề bảng giới thiệu không vượt quá 250 ký tự")
    private String aboutSheetTitle;

    private String aboutDescription;

    private List<String> aboutHighlights;

    @Size(max = 1000, message = "Đường dẫn ảnh không vượt quá 1000 ký tự")
    private String aboutImageUrl;

    private Boolean clearImage;

    @Size(max = 200, message = "Tên trung tâm kỹ thuật không vượt quá 200 ký tự")
    private String aboutWorkshopName;

    @Size(max = 500, message = "Website không vượt quá 500 ký tự")
    private String aboutWebsiteUrl;

    @Size(max = 200, message = "Email không vượt quá 200 ký tự")
    private String aboutEmail;

    private Boolean aboutVisible;

    @Size(max = 500, message = "Địa chỉ xưởng không vượt quá 500 ký tự")
    private String workshopAddress;

    @Size(max = 200, message = "Giờ làm việc không vượt quá 200 ký tự")
    private String workingHours;
}
