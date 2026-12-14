package com.suachuabientan.system_internal.modules.repair.repository;

import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface RepairImageRepository extends JpaRepository<RepairImage, UUID> {

    List<RepairImage> findByOrderIdAndIsDeletedFalseOrderByUploadedAtAsc(UUID orderId);

    List<RepairImage> findByOrderIdInAndIsDeletedFalse(Collection<UUID> orderIds);

    List<RepairImage> findByIsDeletedFalse();

    List<RepairImage> findByOrderIdAndTimelineIdIsNotNullAndIsDeletedFalseOrderByUploadedAtAsc(UUID orderId);

    List<RepairImage> findByTimelineIdAndIsDeletedFalseOrderByUploadedAtAsc(UUID timelineId);
}
