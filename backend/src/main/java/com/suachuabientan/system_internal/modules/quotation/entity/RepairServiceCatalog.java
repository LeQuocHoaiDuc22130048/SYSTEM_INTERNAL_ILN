package com.suachuabientan.system_internal.modules.quotation.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

import java.math.BigDecimal;

@Entity
@Table(name = "repair_service_catalog")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class RepairServiceCatalog extends BaseEntity {

    @Column(name = "code", nullable = false, unique = true, length = 50)
    private String code;

    @Column(name = "name", nullable = false, length = 250)
    private String name;

    @Column(name = "category", nullable = false, length = 40)
    @Builder.Default
    private String category = "TECHNICAL_FAULT";

    @Column(name = "power_tier", nullable = false, length = 50)
    @Builder.Default
    private String powerTier = "ALL";

    @Column(name = "severity", nullable = false, length = 20)
    @Builder.Default
    private String severity = "MEDIUM";

    @Column(name = "default_price", nullable = false, precision = 15, scale = 2)
    @Builder.Default
    private BigDecimal defaultPrice = BigDecimal.ZERO;

    @Column(name = "unit", nullable = false, length = 40)
    @Builder.Default
    private String unit = "Mạch";

    @Column(name = "keywords", length = 500)
    private String keywords;

    @Column(name = "excluded_keywords", length = 500)
    private String excludedKeywords;

    @Column(name = "description", columnDefinition = "TEXT")
    private String description;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private Boolean isActive = true;

    @Column(name = "sort_order", nullable = false)
    @Builder.Default
    private Integer sortOrder = 0;
}
