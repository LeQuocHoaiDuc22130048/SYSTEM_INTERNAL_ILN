package com.suachuabientan.system_internal.modules.servicecatalog.repository;

import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceCatalogItem;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface ServiceCatalogRepository extends JpaRepository<ServiceCatalogItem, UUID> {

    @Query("SELECT s FROM ServiceCatalogItem s WHERE s.isDeleted = false AND s.isActive = true ORDER BY s.displayOrder ASC, s.createdAt ASC")
    List<ServiceCatalogItem> findAllActive();

    @Query("SELECT s FROM ServiceCatalogItem s WHERE s.isDeleted = false ORDER BY s.displayOrder ASC, s.createdAt ASC")
    List<ServiceCatalogItem> findAllNonDeleted();

    @Query("SELECT s FROM ServiceCatalogItem s WHERE s.isDeleted = false AND LOWER(s.code) = LOWER(:code)")
    Optional<ServiceCatalogItem> findByCodeIgnoreCase(@Param("code") String code);

    @Query("SELECT s FROM ServiceCatalogItem s WHERE LOWER(s.code) = LOWER(:code)")
    Optional<ServiceCatalogItem> findAnyByCodeIgnoreCase(@Param("code") String code);
}
