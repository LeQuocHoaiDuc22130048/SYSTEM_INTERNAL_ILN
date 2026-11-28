package com.suachuabientan.system_internal.modules.quotation.service;

import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.quotation.dto.*;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairServiceCatalog;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairWarrantyPackage;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairServiceCatalogRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairWarrantyPackageRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class RepairPricingCatalogService {

    private final RepairServiceCatalogRepository catalogRepository;
    private final RepairWarrantyPackageRepository warrantyPackageRepository;

    @Transactional(readOnly = true)
    public List<RepairServiceCatalogResponse> listCatalog(boolean includeInactive) {
        List<RepairServiceCatalog> entities = includeInactive
                ? catalogRepository.findByIsDeletedFalseOrderBySortOrderAscNameAsc()
                : catalogRepository.findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscNameAsc();
        return entities.stream().map(this::toCatalogResponse).toList();
    }

    @Transactional
    public RepairServiceCatalogResponse createCatalogItem(RepairServiceCatalogRequest request, UUID actorId) {
        String resolvedCode = normalizeOrGenerateCode(request.code(), "SRV");
        RepairServiceCatalog entity = catalogRepository.findByCodeIgnoreCase(resolvedCode).orElse(null);
        if (entity != null && Boolean.TRUE.equals(entity.getIsDeleted())) {
            entity.setIsDeleted(false);
            entity.setDeletedAt(null);
        } else if (entity != null) {
            resolvedCode = resolvedCode + "-" + UUID.randomUUID().toString().substring(0, 4).toUpperCase(Locale.ROOT);
            entity = null;
        }
        if (entity == null) {
            entity = new RepairServiceCatalog();
            entity.setCode(resolvedCode);
            entity.setCreatedBy(actorId);
        }
        applyCatalogFields(entity, request, actorId);
        return toCatalogResponse(catalogRepository.save(entity));
    }

    @Transactional
    public RepairServiceCatalogResponse updateCatalogItem(UUID id, RepairServiceCatalogRequest request, UUID actorId) {
        RepairServiceCatalog entity = catalogRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hạng mục giá sửa chữa: " + id));
        if (request.code() != null && !request.code().isBlank()) {
            entity.setCode(request.code().trim().toUpperCase(Locale.ROOT));
        }
        applyCatalogFields(entity, request, actorId);
        return toCatalogResponse(catalogRepository.save(entity));
    }

    @Transactional
    public void deleteCatalogItem(UUID id, UUID actorId) {
        RepairServiceCatalog entity = catalogRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hạng mục giá sửa chữa: " + id));
        entity.setIsDeleted(true);
        entity.setDeletedAt(Instant.now());
        entity.setUpdatedBy(actorId);
        catalogRepository.save(entity);
    }

    @Transactional(readOnly = true)
    public List<RepairWarrantyPackageResponse> listWarrantyPackages(boolean includeInactive) {
        List<RepairWarrantyPackage> list = includeInactive
                ? warrantyPackageRepository.findByIsDeletedFalseOrderBySortOrderAscMonthsAsc()
                : warrantyPackageRepository.findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscMonthsAsc();
        return list.stream().map(this::toWarrantyResponse).toList();
    }

    @Transactional(readOnly = true)
    public List<WarrantyOptionDto> getActiveWarrantyOptionsOrDefault() {
        List<RepairWarrantyPackage> active = warrantyPackageRepository.findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscMonthsAsc();
        if (active.isEmpty()) {
            return List.of(
                    new WarrantyOptionDto("STANDARD_6M", "Bảo hành 6 tháng", "Gói tiêu chuẩn", 6, BigDecimal.ZERO),
                    new WarrantyOptionDto("EXTENDED_12M", "Bảo hành 1 năm", "Bảo vệ toàn diện linh kiện", 12, new BigDecimal("500000"))
            );
        }
        return active.stream()
                .map(pkg -> new WarrantyOptionDto(
                        pkg.getCode(),
                        pkg.getLabel(),
                        pkg.getDescription(),
                        pkg.getMonths() != null ? pkg.getMonths() : 6,
                        pkg.getDefaultFee() != null ? pkg.getDefaultFee() : BigDecimal.ZERO,
                        pkg.getPolicyContent()
                ))
                .toList();
    }

    @Transactional
    public RepairWarrantyPackageResponse createWarrantyPackage(RepairWarrantyPackageRequest request) {
        String code = normalizeOrGenerateCode(request.code(), "WARRANTY_" + request.months() + "M");
        RepairWarrantyPackage entity = warrantyPackageRepository.findByCodeIgnoreCase(code).orElse(null);
        if (entity != null && Boolean.TRUE.equals(entity.getIsDeleted())) {
            entity.setIsDeleted(false);
            entity.setDeletedAt(null);
        } else if (entity != null) {
            code = code + "_" + UUID.randomUUID().toString().substring(0, 4).toUpperCase(Locale.ROOT);
            entity = null;
        }
        if (entity == null) {
            entity = new RepairWarrantyPackage();
            entity.setCode(code);
            entity.setCreatedAt(Instant.now());
        }
        applyWarrantyFields(entity, request);
        return toWarrantyResponse(warrantyPackageRepository.save(entity));
    }

    @Transactional
    public RepairWarrantyPackageResponse updateWarrantyPackage(UUID id, RepairWarrantyPackageRequest request) {
        RepairWarrantyPackage entity = warrantyPackageRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy gói bảo hành: " + id));
        if (request.code() != null && !request.code().isBlank()) {
            entity.setCode(request.code().trim().toUpperCase(Locale.ROOT));
        }
        applyWarrantyFields(entity, request);
        return toWarrantyResponse(warrantyPackageRepository.save(entity));
    }

    @Transactional
    public void deleteWarrantyPackage(UUID id) {
        RepairWarrantyPackage entity = warrantyPackageRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy gói bảo hành: " + id));
        entity.setIsDeleted(true);
        entity.setDeletedAt(Instant.now());
        entity.setUpdatedAt(Instant.now());
        warrantyPackageRepository.save(entity);
    }

    private void applyCatalogFields(RepairServiceCatalog entity, RepairServiceCatalogRequest req, UUID actorId) {
        entity.setName(req.name().trim());
        entity.setCategory(req.category() != null && !req.category().isBlank() ? req.category().trim().toUpperCase(Locale.ROOT) : "TECHNICAL_FAULT");
        entity.setPowerTier(req.powerTier() != null && !req.powerTier().isBlank() ? req.powerTier().trim().toUpperCase(Locale.ROOT) : "ALL");
        entity.setSeverity(req.severity() != null && !req.severity().isBlank() ? req.severity().trim().toUpperCase(Locale.ROOT) : "MEDIUM");
        entity.setDefaultPrice(req.defaultPrice() != null ? req.defaultPrice() : BigDecimal.ZERO);
        entity.setUnit(req.unit() != null && !req.unit().isBlank() ? req.unit().trim() : "Mạch");
        entity.setKeywords(req.keywords() != null && !req.keywords().isBlank() ? req.keywords().trim() : null);
        entity.setExcludedKeywords(req.excludedKeywords() != null && !req.excludedKeywords().isBlank() ? req.excludedKeywords().trim() : null);
        entity.setDescription(req.description() != null ? req.description().trim() : null);
        entity.setIsActive(req.isActive() == null || Boolean.TRUE.equals(req.isActive()));
        entity.setSortOrder(req.sortOrder() != null ? req.sortOrder() : 0);
        entity.setUpdatedBy(actorId);
    }

    private void applyWarrantyFields(RepairWarrantyPackage entity, RepairWarrantyPackageRequest req) {
        entity.setLabel(req.label().trim());
        entity.setDescription(req.description() != null && !req.description().isBlank() ? req.description().trim() : null);
        entity.setPolicyContent(req.policyContent() != null && !req.policyContent().isBlank() ? req.policyContent().trim() : null);
        entity.setMonths(req.months() != null ? req.months() : 6);
        entity.setDefaultFee(req.defaultFee() != null ? req.defaultFee() : BigDecimal.ZERO);
        boolean makeDefault = Boolean.TRUE.equals(req.isDefault());
        if (makeDefault) {
            List<RepairWarrantyPackage> existing = warrantyPackageRepository.findByIsDeletedFalseOrderBySortOrderAscMonthsAsc();
            for (RepairWarrantyPackage other : existing) {
                if (other.getId() != null && !other.getId().equals(entity.getId()) && Boolean.TRUE.equals(other.getIsDefault())) {
                    other.setIsDefault(false);
                    other.setUpdatedAt(Instant.now());
                    warrantyPackageRepository.save(other);
                }
            }
        }
        entity.setIsDefault(makeDefault);
        entity.setIsActive(req.isActive() == null || Boolean.TRUE.equals(req.isActive()));
        entity.setSortOrder(req.sortOrder() != null ? req.sortOrder() : 0);
        entity.setUpdatedAt(Instant.now());
    }

    private String normalizeOrGenerateCode(String raw, String prefix) {
        if (raw != null && !raw.isBlank()) {
            return raw.trim().toUpperCase(Locale.ROOT).replaceAll("\\s+", "_");
        }
        return prefix + "-" + UUID.randomUUID().toString().substring(0, 6).toUpperCase(Locale.ROOT);
    }

    private RepairServiceCatalogResponse toCatalogResponse(RepairServiceCatalog e) {
        return new RepairServiceCatalogResponse(
                e.getId(),
                e.getCode(),
                e.getName(),
                e.getCategory(),
                e.getPowerTier(),
                e.getSeverity(),
                e.getDefaultPrice(),
                e.getUnit(),
                e.getKeywords(),
                e.getExcludedKeywords(),
                e.getDescription(),
                Boolean.TRUE.equals(e.getIsActive()),
                e.getSortOrder() != null ? e.getSortOrder() : 0,
                e.getUpdatedAt()
        );
    }

    private RepairWarrantyPackageResponse toWarrantyResponse(RepairWarrantyPackage e) {
        return new RepairWarrantyPackageResponse(
                e.getId(),
                e.getCode(),
                e.getLabel(),
                e.getDescription(),
                e.getPolicyContent(),
                e.getMonths() != null ? e.getMonths() : 6,
                e.getDefaultFee() != null ? e.getDefaultFee() : BigDecimal.ZERO,
                Boolean.TRUE.equals(e.getIsDefault()),
                Boolean.TRUE.equals(e.getIsActive()),
                e.getSortOrder() != null ? e.getSortOrder() : 0
        );
    }
}
