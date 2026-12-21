package com.suachuabientan.system_internal.modules.warehouse.repository;

import com.suachuabientan.system_internal.modules.warehouse.entity.InverterCheckout;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface InverterCheckoutRepository extends JpaRepository<InverterCheckout, UUID> {

    Optional<InverterCheckout> findByIdAndIsDeletedFalse(UUID id);

    @Query("""
            SELECT c FROM InverterCheckout c
            WHERE c.inverterItemId = :inverterItemId
              AND c.checkoutStatus = com.suachuabientan.system_internal.modules.warehouse.enums.CheckoutStatus.OPEN
              AND c.returnedAt IS NULL
              AND c.isDeleted = false
            ORDER BY c.takenAt DESC
            """)
    Optional<InverterCheckout> findActiveByInverterItemId(@Param("inverterItemId") UUID inverterItemId);

    @Query("""
            SELECT c FROM InverterCheckout c
            WHERE c.inverterItemId = :inverterItemId
              AND c.takenBy = :takenBy
              AND c.checkoutStatus = com.suachuabientan.system_internal.modules.warehouse.enums.CheckoutStatus.OPEN
              AND c.returnedAt IS NULL
              AND c.isDeleted = false
            ORDER BY c.takenAt DESC
            """)
    Optional<InverterCheckout> findActiveByInverterItemIdAndTakenBy(
            @Param("inverterItemId") UUID inverterItemId,
            @Param("takenBy") UUID takenBy
    );

    Page<InverterCheckout> findByInverterItemIdAndIsDeletedFalseOrderByTakenAtDesc(
            UUID inverterItemId,
            Pageable pageable
    );
}
