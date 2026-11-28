package com.suachuabientan.system_internal.modules.quotation.repository;

import com.suachuabientan.system_internal.modules.quotation.entity.RepairServiceCatalog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface RepairServiceCatalogRepository extends JpaRepository<RepairServiceCatalog, UUID> {
    List<RepairServiceCatalog> findByIsDeletedFalseOrderBySortOrderAscNameAsc();

    List<RepairServiceCatalog> findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscNameAsc();

    Optional<RepairServiceCatalog> findByIdAndIsDeletedFalse(UUID id);

    Optional<RepairServiceCatalog> findByCodeIgnoreCase(String code);
}
