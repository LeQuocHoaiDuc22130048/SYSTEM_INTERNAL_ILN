package com.suachuabientan.system_internal.modules.servicecatalog.entity;

import com.suachuabientan.system_internal.common.model.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import lombok.*;

@Entity
@Table(name = "service_catalog_items")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class ServiceCatalogItem extends BaseEntity {

    @Column(name = "code", length = 60, nullable = false, unique = true)
    private String code;

    @Column(name = "title", length = 200, nullable = false)
    private String title;

    @Column(name = "subtitle", length = 300)
    private String subtitle;

    @Column(name = "description", columnDefinition = "TEXT")
    private String description;

    @Column(name = "highlights_json", columnDefinition = "TEXT", nullable = false)
    @Builder.Default
    private String highlightsJson = "[]";

    @Column(name = "processing_time", length = 150, nullable = false)
    @Builder.Default
    private String processingTime = "Trong 24 - 48 giờ";

    @Column(name = "icon_key", length = 50, nullable = false)
    @Builder.Default
    private String iconKey = "wrench";

    @Column(name = "image_url", length = 500)
    private String imageUrl;

    @Column(name = "primary_cta_label", length = 80, nullable = false)
    @Builder.Default
    private String primaryCtaLabel = "Đặt lịch ngay";

    @Column(name = "secondary_cta_label", length = 80, nullable = false)
    @Builder.Default
    private String secondaryCtaLabel = "Liên hệ tư vấn";

    @Column(name = "display_order", nullable = false)
    @Builder.Default
    private Integer displayOrder = 0;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private Boolean isActive = true;
}
