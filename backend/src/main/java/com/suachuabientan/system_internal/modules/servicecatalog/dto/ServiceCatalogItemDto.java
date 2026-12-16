package com.suachuabientan.system_internal.modules.servicecatalog.dto;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceCatalogItem;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.Instant;
import java.util.Collections;
import java.util.List;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ServiceCatalogItemDto {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private UUID id;
    private String code;
    private String title;
    private String subtitle;
    private String description;
    private List<String> highlights;
    private String processingTime;
    private String iconKey;
    private String imageUrl;
    private String primaryCtaLabel;
    private String secondaryCtaLabel;
    private Integer displayOrder;
    private Boolean isActive;
    private Instant createdAt;
    private Instant updatedAt;

    public static ServiceCatalogItemDto fromEntity(ServiceCatalogItem entity) {
        List<String> parsedHighlights = Collections.emptyList();
        if (entity.getHighlightsJson() != null && !entity.getHighlightsJson().isBlank()) {
            try {
                parsedHighlights = MAPPER.readValue(
                        entity.getHighlightsJson(),
                        new TypeReference<List<String>>() {}
                );
            } catch (Exception ignored) {
                parsedHighlights = Collections.emptyList();
            }
        }

        return ServiceCatalogItemDto.builder()
                .id(entity.getId())
                .code(entity.getCode())
                .title(entity.getTitle())
                .subtitle(entity.getSubtitle())
                .description(entity.getDescription())
                .highlights(parsedHighlights)
                .processingTime(entity.getProcessingTime())
                .iconKey(entity.getIconKey())
                .imageUrl(entity.getImageUrl())
                .primaryCtaLabel(entity.getPrimaryCtaLabel())
                .secondaryCtaLabel(entity.getSecondaryCtaLabel())
                .displayOrder(entity.getDisplayOrder())
                .isActive(entity.getIsActive())
                .createdAt(entity.getCreatedAt())
                .updatedAt(entity.getUpdatedAt())
                .build();
    }
}
