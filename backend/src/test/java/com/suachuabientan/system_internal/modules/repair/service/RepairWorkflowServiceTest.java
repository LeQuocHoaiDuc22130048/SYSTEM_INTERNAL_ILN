package com.suachuabientan.system_internal.modules.repair.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.repair.dto.request.ReorderWorkflowStepsRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.SaveRepairWorkflowStepRequest;
import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.enums.RepairWorkflowStepType;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairWorkflowStepRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class RepairWorkflowServiceTest {

    @Mock
    private RepairWorkflowStepRepository workflowStepRepository;

    @Mock
    private RepairOrderRepository repairOrderRepository;

    private RepairWorkflowService service;

    @BeforeEach
    void setUp() {
        service = new RepairWorkflowService(workflowStepRepository);
        service.setRepairOrderRepository(repairOrderRepository);
    }

    @Test
    void listStepsIncludesOrderCountsAndSortsMainBeforeTerminal() {
        UUID mainId = UUID.randomUUID();
        UUID termId = UUID.randomUUID();

        RepairWorkflowStep terminal = RepairWorkflowStep.builder()
                .stepKey("RETURNED")
                .name("Đã trả hàng")
                .stepType(RepairWorkflowStepType.TERMINAL)
                .mappedStatus(RepairStatus.RETURNED)
                .displayOrder(101)
                .color("#EC4899")
                .active(true)
                .build();
        terminal.setId(termId);

        RepairWorkflowStep main = RepairWorkflowStep.builder()
                .stepKey("PENDING")
                .name("Chưa kiểm tra")
                .stepType(RepairWorkflowStepType.MAIN)
                .mappedStatus(RepairStatus.PENDING)
                .displayOrder(1)
                .color("#F59E0B")
                .active(true)
                .build();
        main.setId(mainId);

        when(workflowStepRepository.findByIsDeletedFalseAndActiveTrueOrderByDisplayOrderAscCreatedAtAsc())
                .thenReturn(List.of(terminal, main));
        when(repairOrderRepository.countOrdersByWorkflowStep())
                .thenReturn(List.of(new Object[]{mainId, 7L}, new Object[]{termId, 2L}));

        var steps = service.listSteps(false);
        assertEquals(2, steps.size());
        assertEquals("Chưa kiểm tra", steps.get(0).name());
        assertEquals(7L, steps.get(0).orderCount());
        assertEquals("Đã trả hàng", steps.get(1).name());
        assertEquals(2L, steps.get(1).orderCount());
    }

    @Test
    void deleteStepRejectsRemovingLastActiveMainStep() {
        UUID id = UUID.randomUUID();
        RepairWorkflowStep onlyMain = RepairWorkflowStep.builder()
                .stepKey("PENDING")
                .name("Chưa kiểm tra")
                .stepType(RepairWorkflowStepType.MAIN)
                .mappedStatus(RepairStatus.PENDING)
                .active(true)
                .build();
        onlyMain.setId(id);

        when(workflowStepRepository.findByIdAndIsDeletedFalse(id)).thenReturn(Optional.of(onlyMain));
        when(workflowStepRepository.findByIsDeletedFalseAndActiveTrueAndStepTypeOrderByDisplayOrderAscCreatedAtAsc(
                RepairWorkflowStepType.MAIN)).thenReturn(List.of(onlyMain));

        assertThrows(BusinessException.class, () -> service.deleteStep(id, UUID.randomUUID()));
        verify(workflowStepRepository, never()).save(any());
    }

    @Test
    void createAndReorderStepsPersistCorrectOrder() {
        UUID userId = UUID.randomUUID();
        UUID id1 = UUID.randomUUID();
        UUID id2 = UUID.randomUUID();

        when(workflowStepRepository.existsByStepKeyAndIsDeletedFalse(any())).thenReturn(false);
        when(workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc())
                .thenReturn(List.of());
        when(workflowStepRepository.save(any(RepairWorkflowStep.class))).thenAnswer(inv -> {
            RepairWorkflowStep s = inv.getArgument(0);
            s.setId(id1);
            return s;
        });

        var created = service.createStep(new SaveRepairWorkflowStepRequest(
                null, "Chờ linh kiện", "Đang đặt linh kiện từ hãng",
                RepairWorkflowStepType.MAIN, RepairStatus.IN_PROGRESS,
                null, "#06b6d4", "wrench", true
        ), userId);

        assertEquals("CHO_LINH_KIEN", created.stepKey());
        assertEquals("#06B6D4", created.color());

        RepairWorkflowStep s1 = RepairWorkflowStep.builder()
                .stepKey("S1").name("Bước 1").stepType(RepairWorkflowStepType.MAIN)
                .mappedStatus(RepairStatus.PENDING).displayOrder(1).active(true).build();
        s1.setId(id1);
        RepairWorkflowStep s2 = RepairWorkflowStep.builder()
                .stepKey("S2").name("Bước 2").stepType(RepairWorkflowStepType.MAIN)
                .mappedStatus(RepairStatus.CHECKING).displayOrder(2).active(true).build();
        s2.setId(id2);

        when(workflowStepRepository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc())
                .thenReturn(List.of(s1, s2));
        when(repairOrderRepository.countOrdersByWorkflowStep()).thenReturn(List.of());

        var reordered = service.reorderSteps(new ReorderWorkflowStepsRequest(List.of(id2, id1)), userId);
        assertEquals(id2, reordered.get(0).id());
        assertEquals(1, reordered.get(0).displayOrder());
        assertEquals(id1, reordered.get(1).id());
        assertEquals(2, reordered.get(1).displayOrder());
    }
}
