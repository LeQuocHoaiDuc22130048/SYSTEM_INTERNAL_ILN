package com.suachuabientan.system_internal.modules.warehouse.repository;

import com.suachuabientan.system_internal.modules.warehouse.entity.InverterItem;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface InverterItemRepository extends JpaRepository<InverterItem, UUID> {

    Optional<InverterItem> findByIdAndIsDeletedFalse(UUID id);

    Optional<InverterItem> findByQrCodeIgnoreCaseAndIsDeletedFalse(String qrCode);

    Optional<InverterItem> findBySerialNumberIgnoreCaseAndIsDeletedFalse(String serialNumber);

    Optional<InverterItem> findBySourceRepairOrderIdAndIsDeletedFalse(UUID sourceRepairOrderId);

    boolean existsByQrCode(String qrCode);

    boolean existsBySerialNumberIgnoreCaseAndIsDeletedFalse(String serialNumber);

    boolean existsBySerialNumberIgnoreCaseAndIdNotAndIsDeletedFalse(String serialNumber, UUID id);

    List<InverterItem> findByIsDeletedFalseOrderByCreatedAtDesc();

    @Query("""
            SELECT i FROM InverterItem i
            WHERE i.isDeleted = false
              AND (
                LOWER(TRIM(COALESCE(i.location, ''))) = LOWER(TRIM(:locationText))
                OR i.currentLocationId IN :locationIds
              )
            """)
    List<InverterItem> findByLocationOrLocationIds(
            @Param("locationText") String locationText,
            @Param("locationIds") List<UUID> locationIds
    );

    @Query("""
            SELECT i FROM InverterItem i
            WHERE i.isDeleted = false
              AND LOWER(TRIM(COALESCE(i.location, ''))) = LOWER(TRIM(:locationText))
            """)
    List<InverterItem> findByLocationText(@Param("locationText") String locationText);

    @Query(value = """
            SELECT * FROM inverter_items i
            WHERE i.is_deleted = false
              AND (:keyword IS NULL OR :keyword = '' OR
                   LOWER(i.name) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(i.qr_code) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.brand, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.model, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.power_rating, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.serial_number, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.source_order_code, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.customer_name, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.customer_phone, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.location, '')) LIKE LOWER(CONCAT('%', :keyword, '%')))
              AND (:status IS NULL OR :status = '' OR i.status = :status)
              AND (:conditionStatus IS NULL OR :conditionStatus = '' OR i.condition_status = :conditionStatus)
              AND (:brand IS NULL OR :brand = '' OR LOWER(COALESCE(i.brand, '')) LIKE LOWER(CONCAT('%', :brand, '%')))
              AND (:location IS NULL OR :location = '' OR LOWER(COALESCE(i.location, '')) LIKE LOWER(CONCAT('%', :location, '%')))
            ORDER BY i.created_at DESC
            """,
            countQuery = """
            SELECT COUNT(*) FROM inverter_items i
            WHERE i.is_deleted = false
              AND (:keyword IS NULL OR :keyword = '' OR
                   LOWER(i.name) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(i.qr_code) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.brand, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.model, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.power_rating, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.serial_number, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.source_order_code, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.customer_name, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.customer_phone, '')) LIKE LOWER(CONCAT('%', :keyword, '%')) OR
                   LOWER(COALESCE(i.location, '')) LIKE LOWER(CONCAT('%', :keyword, '%')))
              AND (:status IS NULL OR :status = '' OR i.status = :status)
              AND (:conditionStatus IS NULL OR :conditionStatus = '' OR i.condition_status = :conditionStatus)
              AND (:brand IS NULL OR :brand = '' OR LOWER(COALESCE(i.brand, '')) LIKE LOWER(CONCAT('%', :brand, '%')))
              AND (:location IS NULL OR :location = '' OR LOWER(COALESCE(i.location, '')) LIKE LOWER(CONCAT('%', :location, '%')))
            """,
            nativeQuery = true)
    Page<InverterItem> searchInverters(
            @Param("keyword") String keyword,
            @Param("status") String status,
            @Param("conditionStatus") String conditionStatus,
            @Param("brand") String brand,
            @Param("location") String location,
            Pageable pageable
    );
}
