package com.suachuabientan.system_internal.modules.customer.dto;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PortalSupportConfigResponse {
    private String hotlineNumber;
    private String hotlineLabel;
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
    private String aboutSectionTitle;
    private String aboutCardTitle;
    private String aboutSheetTitle;
    private String aboutDescription;
    private List<String> aboutHighlights;
    private String aboutImageUrl;
    private String aboutWorkshopName;
    private String aboutWebsiteUrl;
    private String aboutEmail;
    private Boolean aboutVisible;
    private LocalDateTime updatedAt;
}
