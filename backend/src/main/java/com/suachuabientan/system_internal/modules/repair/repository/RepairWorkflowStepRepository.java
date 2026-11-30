package com.suachuabientan.system_internal.modules.repair.repository;

import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface RepairWorkflowStepRepository extends JpaRepository<RepairWorkflowStep, UUID> {

    List<RepairWorkflowStep> findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc();

    List<RepairWorkflowStep> findByIsDeletedFalseAndActiveTrueOrderByDisplayOrderAscCreatedAtAsc();

    List<RepairWorkflowStep> findByIsDeletedFalseAndActiveTrueAndStepTypeOrderByDisplayOrderAscCreatedAtAsc(
            RepairWorkflowStepType stepType);

    Optional<RepairWorkflowStep> findByIdAndIsDeletedFalse(UUID id);

    Optional<RepairWorkflowStep> findByStepKeyAndIsDeletedFalse(String stepKey);

    Optional<RepairWorkflowStep> findFirstByMappedStatusAndIsDeletedFalseAndActiveTrueOrderByDisplayOrderAsc(
            RepairStatus mappedStatus);

    Optional<RepairWorkflowStep> findFirstByMappedStatusAndIsDeletedFalseOrderByDisplayOrderAsc(
            RepairStatus mappedStatus);

    boolean existsByStepKeyAndIsDeletedFalse(String stepKey);
}
