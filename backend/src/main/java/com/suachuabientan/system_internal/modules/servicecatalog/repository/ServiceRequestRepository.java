package com.suachuabientan.system_internal.modules.servicecatalog.repository;

import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceRequest;
import com.suachuabientan.system_internal.modules.servicecatalog.enums.ServiceRequestStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;

@Repository
public interface ServiceRequestRepository
        extends JpaRepository<ServiceRequest, UUID>, JpaSpecificationExecutor<ServiceRequest> {

    Optional<ServiceRequest> findByIdAndIsDeletedFalse(UUID id);

    Optional<ServiceRequest> findByIdAndCustomerIdAndIsDeletedFalse(UUID id, UUID customerId);

    boolean existsByRequestCode(String requestCode);

    Page<ServiceRequest> findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(
            UUID customerId, Pageable pageable);

    long countByStatusAndIsDeletedFalse(ServiceRequestStatus status);

    long countByStatusAndPriorityIgnoreCaseAndIsDeletedFalse(ServiceRequestStatus status, String priority);
}
