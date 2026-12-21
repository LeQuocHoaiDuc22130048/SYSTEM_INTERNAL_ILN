package com.suachuabientan.system_internal.modules.warehouse.repository;

import com.suachuabientan.system_internal.modules.warehouse.entity.InverterTransferRequest;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterTransferStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface InverterTransferRequestRepository extends JpaRepository<InverterTransferRequest, UUID> {

    Optional<InverterTransferRequest> findByIdAndIsDeletedFalse(UUID id);

    boolean existsByRepairOrderIdAndStatusAndIsDeletedFalse(UUID repairOrderId, InverterTransferStatus status);

    Optional<InverterTransferRequest> findFirstByRepairOrderIdAndIsDeletedFalseOrderByRequestedAtDesc(UUID repairOrderId);

    Page<InverterTransferRequest> findByIsDeletedFalseOrderByRequestedAtDesc(Pageable pageable);

    Page<InverterTransferRequest> findByStatusAndIsDeletedFalseOrderByRequestedAtDesc(
            InverterTransferStatus status,
            Pageable pageable
    );

    List<InverterTransferRequest> findByRepairOrderIdAndIsDeletedFalseOrderByRequestedAtDesc(UUID repairOrderId);

    long countByStatusAndIsDeletedFalse(InverterTransferStatus status);
}
