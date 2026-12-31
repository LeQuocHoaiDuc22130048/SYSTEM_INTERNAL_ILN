package com.suachuabientan.system_internal.modules.customer.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class UpsertSupportChatFaqRequest {

    @NotBlank(message = "Câu hỏi không được để trống")
    @Size(max = 300, message = "Câu hỏi tối đa 300 ký tự")
    private String question;

    @Size(max = 120, message = "Nhãn ngắn tối đa 120 ký tự")
    private String shortLabel;

    @NotBlank(message = "Câu trả lời có sẵn không được để trống")
    @Size(max = 4000, message = "Câu trả lời tối đa 4000 ký tự")
    private String answer;

    @Size(max = 60, message = "Danh mục tối đa 60 ký tự")
    private String category;

    private Integer displayOrder;

    private Boolean showAsQuickChip;

    private Boolean isActive;
}
