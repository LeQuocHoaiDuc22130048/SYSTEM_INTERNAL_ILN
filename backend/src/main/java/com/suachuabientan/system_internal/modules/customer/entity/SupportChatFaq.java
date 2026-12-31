package com.suachuabientan.system_internal.modules.customer.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

@Entity
@Table(name = "support_chat_faqs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SupportChatFaq extends BaseEntity {

    @Column(name = "question", length = 300, nullable = false)
    private String question;

    @Column(name = "short_label", length = 120)
    private String shortLabel;

    @Column(name = "answer", columnDefinition = "TEXT", nullable = false)
    private String answer;

    @Column(name = "category", length = 60, nullable = false)
    @Builder.Default
    private String category = "GENERAL";

    @Column(name = "display_order", nullable = false)
    @Builder.Default
    private Integer displayOrder = 0;

    @Column(name = "show_as_quick_chip", nullable = false)
    @Builder.Default
    private Boolean showAsQuickChip = false;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private Boolean isActive = true;
}
