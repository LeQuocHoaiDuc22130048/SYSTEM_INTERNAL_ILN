package com.suachuabientan.system_internal.modules.quotation.repository;

import com.suachuabientan.system_internal.modules.quotation.entity.RepairWarrantyPackage;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface RepairWarrantyPackageRepository extends JpaRepository<RepairWarrantyPackage, UUID> {
    List<RepairWarrantyPackage> findByIsDeletedFalseOrderBySortOrderAscMonthsAsc();

    List<RepairWarrantyPackage> findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscMonthsAsc();

    Optional<RepairWarrantyPackage> findByIdAndIsDeletedFalse(UUID id);

    Optional<RepairWarrantyPackage> findByCodeIgnoreCase(String code);
}
