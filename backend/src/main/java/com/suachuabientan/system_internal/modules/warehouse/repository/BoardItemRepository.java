package com.suachuabientan.system_internal.modules.warehouse.repository;

import com.suachuabientan.system_internal.modules.warehouse.entity.BoardItem;
import com.suachuabientan.system_internal.modules.warehouse.enums.BoardStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface BoardItemRepository extends JpaRepository<BoardItem, UUID> {
    Optional<BoardItem> findByQrCodeAndIsDeletedFalse(String qrCode);

    Optional<BoardItem> findByIdAndIsDeletedFalse(UUID id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM BoardItem b WHERE b.id = :id AND b.isDeleted = false")
    Optional<BoardItem> findByIdForUpdate(@Param("id") UUID id);


    boolean existsByQrCodeAndIsDeletedFalse(String qrCode);

    boolean existsBySerialNumberAndIsDeletedFalse(String serialNumber);

    boolean existsBySerialNumberAndIdNotAndIsDeletedFalse(String serialNumber, UUID id);

    Page<BoardItem> findByIsDeletedFalse(Pageable pageable);

    Page<BoardItem> findByStatusAndIsDeletedFalse(Pageable pageable, BoardStatus status);

    /**
     * Tìm kiếm theo tên, category, location
     */
    @Query(value = """
            SELECT * FROM board_items b
            WHERE b.is_deleted = false
              AND (
                  CAST(:keyword AS TEXT) IS NULL
                  OR LOWER(b.name)          LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.category)      LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.location)      LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.qr_code)       LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.serial_number) LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.model)         LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.board_type)    LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
              )
              AND (
                  CAST(:status AS TEXT) IS NULL
                  OR b.status = CAST(:status AS TEXT)
              )
            ORDER BY b.created_at DESC
            """,
            countQuery = """
            SELECT COUNT(*) FROM board_items b
            WHERE b.is_deleted = false
              AND (
                  CAST(:keyword AS TEXT) IS NULL
                  OR LOWER(b.name)          LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.category)      LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.location)      LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.qr_code)       LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.serial_number) LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.model)         LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
                  OR LOWER(b.board_type)    LIKE LOWER(CONCAT('%', CAST(:keyword AS TEXT), '%'))
              )
              AND (
                  CAST(:status AS TEXT) IS NULL
                  OR b.status = CAST(:status AS TEXT)
              )
            """,
            nativeQuery = true)
    Page<BoardItem> searchBoards(

            @Param("keyword") String keyword,
            @Param("status") String status,
            Pageable pageable);

    /**
     * Đếm theo status - dùng cho thống kê dashboard
     *
     */
    @Query("""
                SELECT COUNT(b) FROM BoardItem b
                WHERE b.isDeleted = false AND b.status = :status
            """)
    long countByStatus(@Param("status") BoardStatus status);

    @Query("""
                SELECT b.status, COUNT(b) FROM BoardItem b
                WHERE b.isDeleted = false
                GROUP BY b.status
            """)
    java.util.List<Object[]> countGroupedByStatus();

    @Query("SELECT b FROM BoardItem b WHERE b.isDeleted = false AND (" +
           "LOWER(TRIM(COALESCE(b.location, ''))) = LOWER(TRIM(:locationCode)) OR " +
           "LOWER(TRIM(COALESCE(b.location, ''))) = LOWER(TRIM(REPLACE(REPLACE(:locationCode, '_QR', ''), '_qr', '')))" +
           ")")
    java.util.List<BoardItem> findByLocationText(
            @Param("locationCode") String locationCode
    );

    @Query("SELECT b FROM BoardItem b WHERE b.isDeleted = false AND (" +
           "(b.currentLocationId IS NOT NULL AND b.currentLocationId IN :locationIds) OR " +
           "LOWER(TRIM(COALESCE(b.location, ''))) = LOWER(TRIM(:locationCode)) OR " +
           "LOWER(TRIM(COALESCE(b.location, ''))) = LOWER(TRIM(REPLACE(REPLACE(:locationCode, '_QR', ''), '_qr', '')))" +
           ")")
    java.util.List<BoardItem> findByLocationOrLocationIds(
            @Param("locationCode") String locationCode,
            @Param("locationIds") java.util.List<UUID> locationIds
    );
}
