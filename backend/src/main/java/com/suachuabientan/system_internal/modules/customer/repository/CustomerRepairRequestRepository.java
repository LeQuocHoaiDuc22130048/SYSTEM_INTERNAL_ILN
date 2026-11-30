package com.suachuabientan.system_internal.modules.customer.repository;

import com.suachuabientan.system_internal.modules.customer.entity.CustomerRepairRequest;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerRepairRequestStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

import java.util.Optional;
import java.util.UUID;

public interface CustomerRepairRequestRepository
        extends JpaRepository<CustomerRepairRequest, UUID>, JpaSpecificationExecutor<CustomerRepairRequest> {

    Optional<CustomerRepairRequest> findByIdAndIsDeletedFalse(UUID id);

    Optional<CustomerRepairRequest> findByIdAndCustomerIdAndIsDeletedFalse(UUID id, UUID customerId);

    boolean existsByRequestCode(String requestCode);

    Page<CustomerRepairRequest> findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(
            UUID customerId, Pageable pageable);

    long countByStatusAndIsDeletedFalse(CustomerRepairRequestStatus status);
}
