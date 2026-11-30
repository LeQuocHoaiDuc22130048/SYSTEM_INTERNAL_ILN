package com.suachuabientan.system_internal.modules.repair.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.repair.dto.request.ReorderWorkflowStepsRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.SaveRepairWorkflowStepRequest;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairWorkflowStepResponse;
import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairWorkflowStepRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.text.Normalizer;
import java.util.*;

@Service
@RequiredArgsConstructor
public class RepairWorkflowService {

    private final RepairWorkflowStepRepository workflowStepRepository;
    private RepairOrderRepository repairOrderRepository;

    @Autowired(required = false)
    public void setRepairOrderRepository(RepairOrderRepository repairOrderRepository) {
        this.repairOrderRepository = repairOrderRepository;
    }

    @Transactional(readOnly = true)
    public List<RepairWorkflowStepResponse> listSteps(boolean includeInactive) {
        List<RepairWorkflowStep> steps = includeInactive
                ? workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc()
                : workflowStepRepository.findByIsDeletedFalseAndActiveTrueOrderByDisplayOrderAscCreatedAtAsc();

        Map<UUID, Long> countMap = loadOrderCountMap();
        return sortSteps(steps).stream()
                .map(step -> toResponse(step, countMap.getOrDefault(step.getId(), 0L)))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<RepairWorkflowStep> listActiveStepEntities() {
        return sortSteps(workflowStepRepository.findByIsDeletedFalseAndActiveTrueOrderByDisplayOrderAscCreatedAtAsc());
    }

    @Transactional(readOnly = true)
    public List<RepairWorkflowStep> listAllStepEntities() {
        return sortSteps(workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc());
    }

    @Transactional(readOnly = true)
    public RepairWorkflowStep resolveStep(UUID stepId, RepairStatus fallbackStatus) {
        if (stepId != null) {
            Optional<RepairWorkflowStep> byId = workflowStepRepository.findByIdAndIsDeletedFalse(stepId)
                    .or(() -> workflowStepRepository.findById(stepId));
            if (byId.isPresent()) {
                return byId.get();
            }
        }
        RepairStatus targetStatus = fallbackStatus != null ? fallbackStatus : RepairStatus.PENDING;
        RepairStatus normalizedStatus = normalizeLegacyStatus(targetStatus);
        return workflowStepRepository
                .findFirstByMappedStatusAndIsDeletedFalseAndActiveTrueOrderByDisplayOrderAsc(normalizedStatus)
                .or(() -> workflowStepRepository.findFirstByMappedStatusAndIsDeletedFalseOrderByDisplayOrderAsc(normalizedStatus))
                .orElse(null);
    }

    @Transactional(readOnly = true)
    public RepairWorkflowStep findRequiredActiveStep(UUID stepId) {
        RepairWorkflowStep step = workflowStepRepository.findByIdAndIsDeletedFalse(stepId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bước quy trình: " + stepId));
        if (!Boolean.TRUE.equals(step.getActive())) {
            throw new BusinessException("Bước quy trình \"" + step.getName() + "\" đang tạm tắt", 400);
        }
        return step;
    }

    @Transactional
    public RepairWorkflowStepResponse createStep(SaveRepairWorkflowStepRequest request, UUID userId) {
        String name = request.name().strip();
        String key = buildUniqueKey(request.stepKey(), name);
        RepairWorkflowStepType stepType = request.stepType();

        List<RepairWorkflowStep> existing = workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc();
        int nextOrder = request.displayOrder() != null
                ? request.displayOrder()
                : computeNextOrder(existing, stepType);

        RepairWorkflowStep step = RepairWorkflowStep.builder()
                .stepKey(key)
                .name(name)
                .description(request.description() != null ? request.description().strip() : null)
                .stepType(stepType)
                .mappedStatus(request.mappedStatus())
                .displayOrder(nextOrder)
                .color(normalizeColor(request.color(), stepType))
                .icon(normalizeIcon(request.icon(), stepType))
                .active(request.active() == null || request.active())
                .isSystem(false)
                .build();
        step.setCreatedBy(userId);
        step.setUpdatedBy(userId);

        return toResponse(workflowStepRepository.save(step));
    }

    @Transactional
    public RepairWorkflowStepResponse updateStep(UUID id, SaveRepairWorkflowStepRequest request, UUID userId) {
        RepairWorkflowStep step = workflowStepRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bước quy trình: " + id));

        boolean willBeActive = request.active() == null ? Boolean.TRUE.equals(step.getActive()) : request.active();
        if (!willBeActive && step.getStepType() == RepairWorkflowStepType.MAIN) {
            long activeMainCount = workflowStepRepository
                    .findByIsDeletedFalseAndActiveTrueAndStepTypeOrderByDisplayOrderAscCreatedAtAsc(RepairWorkflowStepType.MAIN)
                    .stream()
                    .filter(s -> !s.getId().equals(id))
                    .count();
            if (activeMainCount == 0) {
                throw new BusinessException("Quy trình sửa chữa cần ít nhất 1 bước chính đang hoạt động", 400);
            }
        }

        step.setName(request.name().strip());
        step.setDescription(request.description() != null ? request.description().strip() : null);
        step.setStepType(request.stepType());
        step.setMappedStatus(request.mappedStatus());
        if (request.displayOrder() != null) {
            step.setDisplayOrder(request.displayOrder());
        }
        step.setColor(normalizeColor(request.color(), request.stepType()));
        step.setIcon(normalizeIcon(request.icon(), request.stepType()));
        step.setActive(willBeActive);
        step.setUpdatedBy(userId);

        return toResponse(workflowStepRepository.save(step));
    }

    @Transactional
    public List<RepairWorkflowStepResponse> reorderSteps(ReorderWorkflowStepsRequest request, UUID userId) {
        List<RepairWorkflowStep> allSteps = workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc();
        Map<UUID, RepairWorkflowStep> byId = new HashMap<>();
        for (RepairWorkflowStep s : allSteps) {
            byId.put(s.getId(), s);
        }

        int mainOrder = 1;
        int terminalOrder = 100;
        for (UUID id : request.orderedIds()) {
            RepairWorkflowStep step = byId.get(id);
            if (step == null) continue;
            if (step.getStepType() == RepairWorkflowStepType.TERMINAL) {
                step.setDisplayOrder(terminalOrder++);
            } else {
                step.setDisplayOrder(mainOrder++);
            }
            step.setUpdatedBy(userId);
        }
        workflowStepRepository.saveAll(allSteps);
        return listSteps(true);
    }

    @Transactional
    public void deleteStep(UUID id, UUID userId) {
        RepairWorkflowStep step = workflowStepRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy bước quy trình: " + id));

        if (step.getStepType() == RepairWorkflowStepType.MAIN) {
            long activeMainCount = workflowStepRepository
                    .findByIsDeletedFalseAndActiveTrueAndStepTypeOrderByDisplayOrderAscCreatedAtAsc(RepairWorkflowStepType.MAIN)
                    .stream()
                    .filter(s -> !s.getId().equals(id))
                    .count();
            if (activeMainCount == 0) {
                throw new BusinessException("Không thể xóa bước quy trình chính cuối cùng", 400);
            }
        }

        step.setActive(false);
        step.softDelete(userId);
        workflowStepRepository.save(step);
    }

    public RepairWorkflowStepResponse toResponse(RepairWorkflowStep step) {
        return toResponse(step, 0L);
    }

    public RepairWorkflowStepResponse toResponse(RepairWorkflowStep step, long orderCount) {
        return new RepairWorkflowStepResponse(
                step.getId(),
                step.getStepKey(),
                step.getName(),
                step.getDescription(),
                step.getStepType(),
                step.getMappedStatus(),
                step.getDisplayOrder(),
                step.getColor(),
                step.getIcon(),
                step.getActive(),
                step.getIsSystem(),
                orderCount
        );
    }

    private Map<UUID, Long> loadOrderCountMap() {
        if (repairOrderRepository == null) {
            return Map.of();
        }
        List<Object[]> rows = repairOrderRepository.countOrdersByWorkflowStep();
        if (rows == null || rows.isEmpty()) {
            return Map.of();
        }
        Map<UUID, Long> counts = new HashMap<>();
        for (Object[] row : rows) {
            if (row != null && row.length >= 2 && row[0] instanceof UUID stepId && row[1] instanceof Number num) {
                counts.put(stepId, num.longValue());
            }
        }
        return counts;
    }

    private List<RepairWorkflowStep> sortSteps(List<RepairWorkflowStep> steps) {
        return steps.stream()
                .sorted(Comparator
                        .comparing((RepairWorkflowStep s) -> s.getStepType() == RepairWorkflowStepType.TERMINAL ? 1 : 0)
                        .thenComparing(s -> s.getDisplayOrder() != null ? s.getDisplayOrder() : 999)
                        .thenComparing(RepairWorkflowStep::getCreatedAt, Comparator.nullsLast(Comparator.naturalOrder())))
                .toList();
    }

    private RepairStatus normalizeLegacyStatus(RepairStatus status) {
        if (status == RepairStatus.WAITING_FOR_CHECK) return RepairStatus.PENDING;
        if (status == RepairStatus.CHECKED) return RepairStatus.CHECKING;
        return status;
    }

    private int computeNextOrder(List<RepairWorkflowStep> existing, RepairWorkflowStepType type) {
        int base = type == RepairWorkflowStepType.TERMINAL ? 100 : 1;
        return existing.stream()
                .filter(s -> s.getStepType() == type)
                .map(RepairWorkflowStep::getDisplayOrder)
                .filter(Objects::nonNull)
                .max(Integer::compareTo)
                .map(max -> max + 1)
                .orElse(base);
    }

    private String buildUniqueKey(String rawKey, String name) {
        String source = (rawKey != null && !rawKey.isBlank()) ? rawKey : name;
        String normalized = Normalizer.normalize(source, Normalizer.Form.NFD)
                .replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
                .replace('đ', 'd')
                .replace('Đ', 'D')
                .toUpperCase(Locale.ROOT)
                .replaceAll("[^A-Z0-9]+", "_")
                .replaceAll("^_+|_+$", "");
        if (normalized.isEmpty()) {
            normalized = "STEP";
        }
        if (normalized.length() > 48) {
            normalized = normalized.substring(0, 48);
        }
        String candidate = normalized;
        int suffix = 2;
        while (workflowStepRepository.existsByStepKeyAndIsDeletedFalse(candidate)) {
            candidate = normalized + "_" + suffix++;
        }
        return candidate;
    }

    private String normalizeColor(String color, RepairWorkflowStepType type) {
        if (color != null && color.strip().matches("^#[0-9A-Fa-f]{6}$")) {
            return color.strip().toUpperCase(Locale.ROOT);
        }
        return type == RepairWorkflowStepType.TERMINAL ? "#EF4444" : "#3B82F6";
    }

    private String normalizeIcon(String icon, RepairWorkflowStepType type) {
        if (icon != null && !icon.isBlank()) {
            return icon.strip().toLowerCase(Locale.ROOT);
        }
        return type == RepairWorkflowStepType.TERMINAL ? "x-circle" : "wrench";
    }
}
