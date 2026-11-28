package com.suachuabientan.system_internal.modules.customer.entity;

import jakarta.persistence.*;
import lombok.*;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "portal_support_configs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PortalSupportConfig {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "hotline_number", nullable = false, length = 50)
    private String hotlineNumber;

    @Column(name = "hotline_label", nullable = false, length = 100)
    private String hotlineLabel;

    @Column(name = "zalo_url", nullable = false, length = 255)
    private String zaloUrl;

    @Column(name = "zalo_label", nullable = false, length = 100)
    private String zaloLabel;

    @Column(name = "working_hours", nullable = false, length = 200)
    private String workingHours;

    @Column(name = "workshop_address", nullable = false, length = 500)
    private String workshopAddress;

    @Column(name = "map_url", length = 1000)
    private String mapUrl;

    @Column(name = "latitude")
    private Double latitude;

    @Column(name = "longitude")
    private Double longitude;

    @Column(name = "map_image_url", length = 1000)
    private String mapImageUrl;

    @Column(name = "bank_name", length = 150)
    private String bankName;

    @Column(name = "bank_bin", length = 20)
    private String bankBin;

    @Column(name = "bank_account_number", length = 50)
    private String bankAccountNumber;

    @Column(name = "bank_account_holder", length = 200)
    private String bankAccountHolder;

    @Column(name = "warranty_policy", columnDefinition = "TEXT")
    private String warrantyPolicy;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    @Column(name = "updated_by")
    private UUID updatedBy;
}
