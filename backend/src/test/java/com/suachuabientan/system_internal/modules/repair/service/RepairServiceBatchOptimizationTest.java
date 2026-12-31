package com.suachuabientan.system_internal.modules.repair.service;

import com.suachuabientan.system_internal.common.util.OrderCodeGenerator;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.service.CustomerService;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.warehouse.enums.BoardStatus;
import com.suachuabientan.system_internal.modules.warehouse.repository.BoardItemRepository;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class RepairServiceBatchOptimizationTest {

    @Test
    void getAllUsesBatchQueriesInsteadOfPerOrderNPlusOne() {
        RepairOrderRepository orderRepo = mock(RepairOrderRepository.class);
        RepairDeviceRepository deviceRepo = mock(RepairDeviceRepository.class);
        RepairImageRepository imageRepo = mock(RepairImageRepository.class);
        RepairTimelineRepository timelineRepo = mock(RepairTimelineRepository.class);
        UserRepository userRepo = mock(UserRepository.class);
        OrderCodeGenerator codeGen = mock(OrderCodeGenerator.class);
        NotificationService notifSvc = mock(NotificationService.class);
        RepairMediaStorageService storageSvc = mock(RepairMediaStorageService.class);
        CustomerService customerSvc = mock(CustomerService.class);

        RepairService service = new RepairService(
                orderRepo, deviceRepo, imageRepo, timelineRepo, userRepo,
                codeGen, notifSvc, storageSvc, customerSvc);

        UUID techId = UUID.randomUUID();
        UserEntity tech = new UserEntity();
        tech.setId(techId);
        tech.setFullName("KTV A");

        RepairOrder o1 = RepairOrder.builder().orderCode("RO-1").deviceName("D1").customerName("C1")
                .status(RepairStatus.PENDING).assignedTo(techId).build();
        o1.setId(UUID.randomUUID());
        o1.setCreatedAt(Instant.now());
        RepairOrder o2 = RepairOrder.builder().orderCode("RO-2").deviceName("D2").customerName("C2")
                .status(RepairStatus.IN_PROGRESS).assignedTo(techId).build();
        o2.setId(UUID.randomUUID());
        o2.setCreatedAt(Instant.now());

        when(orderRepo.searchOrders(any(), any(), any(), any(), any(), anyBoolean(), any()))
                .thenReturn(new PageImpl<>(List.of(o1, o2)));
        when(imageRepo.findByOrderIdInAndIsDeletedFalse(any())).thenReturn(List.of());
        when(deviceRepo.findByOrderIdIn(any())).thenReturn(List.of());
        when(timelineRepo.findByOrderIdInOrderByCreatedAtDesc(any())).thenReturn(List.of());
        when(userRepo.findAllById(any())).thenReturn(List.of(tech));

        var page = service.getAll(null, null, null, null, false, PageRequest.of(0, 20), null);

        assertEquals(2, page.getContent().size());
        assertEquals("KTV A", page.getContent().get(0).assignedTo().fullName());

        // Verify constant 1-call batch queries, ZERO per-order N+1 calls
        verify(imageRepo, times(1)).findByOrderIdInAndIsDeletedFalse(any());
        verify(imageRepo, never()).findByOrderIdAndIsDeletedFalseOrderByUploadedAtAsc(any());
        verify(deviceRepo, times(1)).findByOrderIdIn(any());
        verify(deviceRepo, never()).findByOrderIdOrderByCreatedAtAsc(any());
        verify(timelineRepo, times(1)).findByOrderIdInOrderByCreatedAtDesc(any());
        verify(timelineRepo, never()).findByOrderIdOrderByCreatedAtDesc(any());
        verify(userRepo, times(1)).findAllById(any());
        verify(userRepo, never()).findByIdAndIsDeletedFalse(any());
    }

    @Test
    void getDashboardSummaryAggregatesOrdersAndBoardsWithoutLoadingFullEntities() {
        RepairOrderRepository orderRepo = mock(RepairOrderRepository.class);
        BoardItemRepository boardRepo = mock(BoardItemRepository.class);

        RepairService service = new RepairService(
                orderRepo,
                mock(RepairDeviceRepository.class),
                mock(RepairImageRepository.class),
                mock(RepairTimelineRepository.class),
                mock(UserRepository.class),
                mock(OrderCodeGenerator.class),
                mock(NotificationService.class),
                mock(RepairMediaStorageService.class),
                mock(CustomerService.class));
        service.setBoardItemRepository(boardRepo);

        RepairOrder pendingUnassigned = RepairOrder.builder()
                .orderCode("RO-1").deviceName("Inv1").customerName("A")
                .status(RepairStatus.PENDING).build();
        pendingUnassigned.setId(UUID.randomUUID());
        pendingUnassigned.setCreatedAt(Instant.now());

        RepairOrder inProg = RepairOrder.builder()
                .orderCode("RO-2").deviceName("Inv2").customerName("B")
                .status(RepairStatus.IN_PROGRESS).assignedTo(UUID.randomUUID()).build();
        inProg.setId(UUID.randomUUID());
        inProg.setCreatedAt(Instant.now());

        RepairOrder done = RepairOrder.builder()
                .orderCode("RO-3").deviceName("Inv3").customerName("C")
                .status(RepairStatus.COMPLETED).build();
        done.setId(UUID.randomUUID());
        done.setCreatedAt(Instant.now());

        when(orderRepo.findDashboardOrdersInRange(any(), any(), any()))
                .thenReturn(List.of(pendingUnassigned, inProg, done));
        when(boardRepo.countGroupedByStatus()).thenReturn(List.of(
                new Object[]{BoardStatus.AVAILABLE, 12L},
                new Object[]{BoardStatus.MAINTENANCE, 3L},
                new Object[]{BoardStatus.CHECKED_OUT, 5L}
        ));

        var summary = service.getDashboardSummary(null, null, null);

        assertEquals(3, summary.totalOrders());
        assertEquals(1, summary.inProgressOrders());
        assertEquals(1, summary.completedOrders());
        assertEquals(1, summary.unassignedOrders());
        assertEquals(20, summary.boardStats().totalBoards());
        assertEquals(12, summary.boardStats().availableBoards());
        assertEquals(3, summary.boardStats().maintenanceBoards());
        assertEquals(3, summary.orders().size());
    }

    @Test
    void getOrderStatsCountsAllStatusesSeparatelyAndRespectsStaffScope() {
        RepairOrderRepository orderRepo = mock(RepairOrderRepository.class);
        RepairService service = new RepairService(
                orderRepo,
                mock(RepairDeviceRepository.class),
                mock(RepairImageRepository.class),
                mock(RepairTimelineRepository.class),
                mock(UserRepository.class),
                mock(OrderCodeGenerator.class),
                mock(NotificationService.class),
                mock(RepairMediaStorageService.class),
                mock(CustomerService.class));

        when(orderRepo.countOrdersGroupedByStatus(isNull())).thenReturn(List.of(
                new Object[]{"PENDING", 17L},
                new Object[]{"WAITING_FOR_CHECK", 3L},
                new Object[]{"CHECKING", 5L},
                new Object[]{"CHECKED", 2L},
                new Object[]{"IN_PROGRESS", 11L},
                new Object[]{"COMPLETED", 8L},
                new Object[]{"DELIVERED", 4L},
                new Object[]{"CANCELLED", 1L},
                new Object[]{"RETURNED", 2L}
        ));

        var adminAccount = new UserEntity();
        adminAccount.setId(UUID.randomUUID());
        adminAccount.setUsername("manager");
        adminAccount.setRole(com.suachuabientan.system_internal.modules.auth.enums.UserRole.MANAGER);
        adminAccount.setStatus(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE);
        var managerPrincipal = new com.suachuabientan.system_internal.security.model.CustomUserDetails(adminAccount);

        var stats = service.getOrderStats(managerPrincipal);

        assertEquals(53L, stats.totalOrders());
        assertEquals(20L, stats.pendingOrders());
        assertEquals(7L, stats.checkingOrders());
        assertEquals(11L, stats.inProgressOrders());
        assertEquals(8L, stats.completedOrders(), "COMPLETED must not include DELIVERED");
        assertEquals(4L, stats.deliveredOrders());
        assertEquals(1L, stats.cancelledOrders());
        assertEquals(2L, stats.returnedOrders());
        verify(orderRepo).countOrdersGroupedByStatus(isNull());

        UUID staffId = UUID.randomUUID();
        var staffAccount = new UserEntity();
        staffAccount.setId(staffId);
        staffAccount.setUsername("tech");
        staffAccount.setRole(com.suachuabientan.system_internal.modules.auth.enums.UserRole.TECHNICIAN);
        staffAccount.setStatus(com.suachuabientan.system_internal.modules.auth.enums.UserStatus.ACTIVE);
        var staffPrincipal = new com.suachuabientan.system_internal.security.model.CustomUserDetails(staffAccount);

        when(orderRepo.countOrdersGroupedByStatus(staffId.toString())).thenReturn(List.<Object[]>of(
                new Object[]{"IN_PROGRESS", 2L}
        ));

        var staffStats = service.getOrderStats(staffPrincipal);
        assertEquals(2L, staffStats.totalOrders());
        assertEquals(2L, staffStats.inProgressOrders());
        verify(orderRepo).countOrdersGroupedByStatus(staffId.toString());
    }
}
