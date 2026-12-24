package com.suachuabientan.system_internal.modules.repair.repository;

import com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface RepairTimelineRepository extends JpaRepository<RepairTimeline, UUID> {
    /** Lịch sử theo thứ tự mới nhất trước */
    List<RepairTimeline> findByOrderIdOrderByCreatedAtDesc(UUID orderId);

    /** Batch-load lịch sử cho nhiều đơn (tránh N+1) */
    List<RepairTimeline> findByOrderIdInOrderByCreatedAtDesc(Collection<UUID> orderIds);
}
