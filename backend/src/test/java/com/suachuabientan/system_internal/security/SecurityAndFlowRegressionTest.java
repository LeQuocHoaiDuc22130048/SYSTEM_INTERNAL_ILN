package com.suachuabientan.system_internal.security;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.common.util.MediaUrlSigner;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.RefreshTokenRepository;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.attendance.tablet.TabletDeviceRepository;
import com.suachuabientan.system_internal.modules.device.dto.DeviceRequest;
import com.suachuabientan.system_internal.modules.device.repository.DeviceRepository;
import com.suachuabientan.system_internal.modules.device.service.DeviceService;
import com.suachuabientan.system_internal.modules.device.service.NetworkPingService;
import com.suachuabientan.system_internal.modules.messaging.entity.Message;
import com.suachuabientan.system_internal.modules.messaging.enums.MessageType;
import com.suachuabientan.system_internal.modules.messaging.repository.*;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingResponseMapper;
import com.suachuabientan.system_internal.modules.quotation.dto.RepairServiceCatalogRequest;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairServiceCatalog;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairWarrantyPackage;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairServiceCatalogRepository;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairWarrantyPackageRepository;
import com.suachuabientan.system_internal.modules.quotation.service.RepairPricingCatalogService;
import com.suachuabientan.system_internal.modules.repair.controller.RepairMediaController;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import com.suachuabientan.system_internal.modules.update.controller.AppUpdateController;
import com.suachuabientan.system_internal.modules.update.service.AppUpdateService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import com.suachuabientan.system_internal.security.model.WebSocketUserAuthentication;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import com.suachuabientan.system_internal.security.websocket.JwtStompChannelInterceptor;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageBuilder;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.util.ReflectionTestUtils;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class SecurityAndFlowRegressionTest {

    @AfterEach
    void cleanupSecurityContext() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void repairMediaControllerBlocksUnsignedCustomerTokenButAllowsSignedUrl() {
        RepairMediaStorageService storage = mock(RepairMediaStorageService.class);
        MediaUrlSigner signer = new MediaUrlSigner("regression-secret-key-at-least-32-bytes", 3600);
        RepairMediaController controller = new RepairMediaController(storage);
        controller.setMediaUrlSigner(signer);

        UserEntity customer = new UserEntity();
        customer.setId(UUID.randomUUID());
        customer.setUsername("customer1");
        customer.setRole(UserRole.CUSTOMER);
        customer.setStatus(UserStatus.ACTIVE);
        CustomUserDetails customerDetails = new CustomUserDetails(customer, Set.of(), Set.of("CUSTOMER_PORTAL_VIEW"));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> controller.getMedia("other-customer-proof.jpg", null, null, customerDetails));
        assertEquals(403, ex.getStatusCode());
        verifyNoInteractions(storage);

        long exp = Instant.now().getEpochSecond() + 300;
        String sig = signer.computeSignature("other-customer-proof.jpg", exp);
        when(storage.load("other-customer-proof.jpg")).thenReturn(
                new RepairMediaStorageService.DownloadedMedia(
                        mock(io.minio.GetObjectResponse.class), "image/jpeg", 0));
        assertEquals(200, controller.getMedia("other-customer-proof.jpg", exp, sig, customerDetails).getStatusCode().value());
    }

    @Test
    void stompInterceptorEnforcesMembershipBlocksDirectTopicSendAndAllowsCustomerNotifications() {
        JwtUtil jwt = mock(JwtUtil.class);
        UserDetailsServiceImpl users = mock(UserDetailsServiceImpl.class);
        ConversationMemberRepository members = mock(ConversationMemberRepository.class);
        JwtStompChannelInterceptor interceptor = new JwtStompChannelInterceptor(jwt, users);
        interceptor.setConversationMemberRepository(members);

        UUID staffId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();
        UserEntity staff = new UserEntity();
        staff.setId(staffId);
        staff.setUsername("staff1");
        staff.setRole(UserRole.EMPLOYEE);
        staff.setStatus(UserStatus.ACTIVE);
        CustomUserDetails staffDetails = new CustomUserDetails(staff, Set.of(), Set.of("MESSAGING_USE", "MESSAGE_SEND"));
        when(users.loadUserByUsername("staff1")).thenReturn(staffDetails);

        // 1. Outsider SUBSCRIBE to private conversation -> rejected
        when(members.existsByConversationIdAndUserId(convId, staffId)).thenReturn(false);
        var subOutsider = StompHeaderAccessor.create(StompCommand.SUBSCRIBE);
        subOutsider.setUser(new WebSocketUserAuthentication(staffDetails));
        subOutsider.setDestination("/topic/conversation/" + convId);
        assertThrows(AccessDeniedException.class, () -> interceptor.preSend(
                MessageBuilder.createMessage(new byte[0], subOutsider.getMessageHeaders()), mock(MessageChannel.class)));

        // 2. Member SUBSCRIBE -> allowed, and afterSendCompletion clears SecurityContext
        when(members.existsByConversationIdAndUserId(convId, staffId)).thenReturn(true);
        var subMember = StompHeaderAccessor.create(StompCommand.SUBSCRIBE);
        subMember.setUser(new WebSocketUserAuthentication(staffDetails));
        subMember.setDestination("/topic/conversation/" + convId);
        subMember.setLeaveMutable(true);
        var memberMsg = MessageBuilder.createMessage(new byte[0], subMember.getMessageHeaders());
        assertNotNull(interceptor.preSend(memberMsg, mock(MessageChannel.class)));
        assertNotNull(SecurityContextHolder.getContext().getAuthentication());
        interceptor.afterSendCompletion(memberMsg, mock(MessageChannel.class), true, null);
        assertNull(SecurityContextHolder.getContext().getAuthentication());

        // 3. Direct client SEND to /topic/... -> rejected
        var directSend = StompHeaderAccessor.create(StompCommand.SEND);
        directSend.setUser(new WebSocketUserAuthentication(staffDetails));
        directSend.setDestination("/topic/conversation/" + convId);
        assertThrows(AccessDeniedException.class, () -> interceptor.preSend(
                MessageBuilder.createMessage(new byte[0], directSend.getMessageHeaders()), mock(MessageChannel.class)));

        // 4. Customer with CUSTOMER_PORTAL_VIEW subscribing to /user/queue/notifications -> allowed
        UserEntity customer = new UserEntity();
        customer.setId(UUID.randomUUID());
        customer.setUsername("cust1");
        customer.setRole(UserRole.CUSTOMER);
        customer.setStatus(UserStatus.ACTIVE);
        CustomUserDetails customerDetails = new CustomUserDetails(customer, Set.of(), Set.of("CUSTOMER_PORTAL_VIEW"));
        when(users.loadUserByUsername("cust1")).thenReturn(customerDetails);

        var subNotif = StompHeaderAccessor.create(StompCommand.SUBSCRIBE);
        subNotif.setUser(new WebSocketUserAuthentication(customerDetails));
        subNotif.setDestination("/user/queue/notifications");
        subNotif.setLeaveMutable(true);
        assertNotNull(interceptor.preSend(
                MessageBuilder.createMessage(new byte[0], subNotif.getMessageHeaders()), mock(MessageChannel.class)));
    }

    @Test
    void messagingResponseMapperHandlesSoftDeletedSenderWithout404() {
        UserRepository userRepo = mock(UserRepository.class);
        ConversationMemberRepository memberRepo = mock(ConversationMemberRepository.class);
        MessageRepository messageRepo = mock(MessageRepository.class);
        MessageReadRepository readRepo = mock(MessageReadRepository.class);
        MessageMentionRepository mentionRepo = mock(MessageMentionRepository.class);
        MessageReactionRepository reactionRepo = mock(MessageReactionRepository.class);

        MessagingResponseMapper mapper = new MessagingResponseMapper(
                memberRepo, messageRepo, readRepo, reactionRepo, mentionRepo, userRepo);

        UUID deletedSenderId = UUID.randomUUID();
        UUID msgId = UUID.randomUUID();
        Message msg = Message.builder()
                .conversationId(UUID.randomUUID())
                .senderId(deletedSenderId)
                .content("Hello")
                .messageType(MessageType.TEXT)
                .sentAt(Instant.now())
                .build();
        msg.setId(msgId);

        when(userRepo.findByIdAndIsDeletedFalse(deletedSenderId)).thenReturn(Optional.empty());
        when(userRepo.findById(deletedSenderId)).thenReturn(Optional.empty());
        when(readRepo.findByMessageId(msgId)).thenReturn(List.of());
        when(mentionRepo.findByMessageId(msgId)).thenReturn(List.of());
        when(reactionRepo.findByMessageId(msgId)).thenReturn(List.of());

        var res = mapper.toMessageResponse(msg);
        assertEquals("Người dùng đã xóa", res.sender().fullName());
        assertNull(res.sender().avatarUrl());
    }

    @Test
    void deviceServiceNeverDeletesOrMutatesUserEntities() {
        DeviceRepository deviceRepo = mock(DeviceRepository.class);
        UserRepository userRepo = mock(UserRepository.class);
        RefreshTokenRepository refreshRepo = mock(RefreshTokenRepository.class);
        TabletDeviceRepository tabletRepo = mock(TabletDeviceRepository.class);
        NetworkPingService pingService = mock(NetworkPingService.class);

        DeviceService service = new DeviceService(userRepo, refreshRepo, tabletRepo, deviceRepo, pingService);
        UUID superAdminId = UUID.randomUUID();
        when(deviceRepo.findByIdAndIsDeletedFalse(superAdminId)).thenReturn(Optional.empty());

        assertThrows(ResourceNotFoundException.class, () -> service.deleteDevice(superAdminId, UUID.randomUUID()));
        assertThrows(ResourceNotFoundException.class, () -> service.updateDevice(
                superAdminId, new DeviceRequest("D1", "Hack", "ATTENDANCE", "192.168.1.2", "1.0"), UUID.randomUUID()));
        verifyNoInteractions(userRepo);
        verifyNoInteractions(refreshRepo);
    }

    @Test
    void iosManifestRejectsXmlInjectionAndUsesChannelSpecificFilename() {
        AppUpdateService updateService = new AppUpdateService(null, null, null);
        AppUpdateController controller = new AppUpdateController(updateService);
        ReflectionTestUtils.setField(controller, "latestVersion", "1.2.0");
        ReflectionTestUtils.setField(controller, "iosBundleId", "com.test.app");
        ReflectionTestUtils.setField(controller, "iosAppTitle", "TestApp");
        ReflectionTestUtils.setField(controller, "publicBaseUrl", "https://app.example.com");

        AppUpdateService mockService = mock(AppUpdateService.class);
        when(mockService.getLatestReleased("IOS", "BETA")).thenReturn(null);
        when(mockService.buildReleaseFilename("IOS", "BETA", "1.2.3"))
                .thenReturn(updateService.buildReleaseFilename("IOS", "BETA", "1.2.3"));
        AppUpdateController safeController = new AppUpdateController(mockService);
        ReflectionTestUtils.setField(safeController, "latestVersion", "1.2.0");
        ReflectionTestUtils.setField(safeController, "iosBundleId", "com.test.app");
        ReflectionTestUtils.setField(safeController, "iosAppTitle", "TestApp");
        ReflectionTestUtils.setField(safeController, "publicBaseUrl", "https://app.example.com");

        BusinessException ex = assertThrows(BusinessException.class,
                () -> safeController.getIosManifest("1.0</string><key>x</key><string>", "PRODUCTION", null));
        assertEquals(400, ex.getStatusCode());

        String plist = safeController.getIosManifest("1.2.3", "BETA", null).getBody();
        assertNotNull(plist);
        assertTrue(plist.contains("system_internal_v1.2.3_beta.ipa"));
    }

    @Test
    void pricingCatalogUpdatePreservesOmittedMetadataAndSortsDefaultWarrantyFirst() {
        RepairServiceCatalogRepository catalogRepo = mock(RepairServiceCatalogRepository.class);
        RepairWarrantyPackageRepository warrantyRepo = mock(RepairWarrantyPackageRepository.class);
        RepairPricingCatalogService service = new RepairPricingCatalogService(catalogRepo, warrantyRepo);

        UUID id = UUID.randomUUID();
        RepairServiceCatalog existing = new RepairServiceCatalog();
        existing.setId(id);
        existing.setCode("ERR-IGBT");
        existing.setName("Thay IGBT");
        existing.setCategory("TECHNICAL_FAULT");
        existing.setPowerTier("GT_50KW");
        existing.setUnit("Bộ");
        existing.setKeywords("igbt,cong suat");
        existing.setExcludedKeywords("fan");
        existing.setDefaultPrice(new BigDecimal("1000000"));
        existing.setSortOrder(5);
        existing.setIsActive(true);
        existing.setIsDeleted(false);

        when(catalogRepo.findByIdAndIsDeletedFalse(id)).thenReturn(Optional.of(existing));
        when(catalogRepo.save(any())).thenAnswer(inv -> inv.getArgument(0));

        // Partial update omitting keywords, excludedKeywords, powerTier, unit, sortOrder
        service.updateCatalogItem(id, new RepairServiceCatalogRequest(
                null, "Thay IGBT mới", "TECHNICAL_FAULT", null, "HIGH",
                new BigDecimal("1500000"), null, null, null, "Updated", true, null
        ), UUID.randomUUID());

        assertEquals("GT_50KW", existing.getPowerTier());
        assertEquals("Bộ", existing.getUnit());
        assertEquals("igbt,cong suat", existing.getKeywords());
        assertEquals("fan", existing.getExcludedKeywords());
        assertEquals(5, existing.getSortOrder());

        // Warranty sorting: isDefault=true must come first even if sortOrder is higher
        RepairWarrantyPackage p1 = new RepairWarrantyPackage();
        p1.setCode("W3M"); p1.setLabel("3M"); p1.setMonths(3); p1.setDefaultFee(BigDecimal.ZERO); p1.setSortOrder(1); p1.setIsDefault(false);
        RepairWarrantyPackage p2 = new RepairWarrantyPackage();
        p2.setCode("W12M"); p2.setLabel("12M"); p2.setMonths(12); p2.setDefaultFee(new BigDecimal("500000")); p2.setSortOrder(2); p2.setIsDefault(true);
        when(warrantyRepo.findByIsActiveTrueAndIsDeletedFalseOrderBySortOrderAscMonthsAsc()).thenReturn(List.of(p1, p2));

        var opts = service.getActiveWarrantyOptionsOrDefault();
        assertEquals("W12M", opts.get(0).code());
    }
}
