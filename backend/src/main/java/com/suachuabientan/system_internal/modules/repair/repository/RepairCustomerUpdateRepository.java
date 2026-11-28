package com.suachuabientan.system_internal.modules.repair.repository;

import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerUpdate;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

@Repository
public interface RepairCustomerUpdateRepository extends JpaRepository<RepairCustomerUpdate, UUID> {
    List<RepairCustomerUpdate> findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(UUID orderId);

    List<RepairCustomerUpdate> findByOrderIdInAndIsDeletedFalseOrderByPublishedAtDesc(Collection<UUID> orderIds);
}
