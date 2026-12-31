package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.AskSupportFaqResponse;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.SupportChatFaq;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.customer.repository.SupportChatFaqRepository;
import com.suachuabientan.system_internal.modules.messaging.dto.request.SendMessageRequest;
import com.suachuabientan.system_internal.modules.messaging.dto.response.ConversationResponse;
import com.suachuabientan.system_internal.modules.messaging.dto.response.MessageResponse;
import com.suachuabientan.system_internal.modules.messaging.entity.Conversation;
import com.suachuabientan.system_internal.modules.messaging.entity.ConversationMember;
import com.suachuabientan.system_internal.modules.messaging.enums.ConversationType;
import com.suachuabientan.system_internal.modules.messaging.repository.ConversationMemberRepository;
import com.suachuabientan.system_internal.modules.messaging.repository.ConversationRepository;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingResponseMapper;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class CustomerSupportChatServiceTest {

    @Mock
    private ConversationRepository conversationRepository;
    @Mock
    private ConversationMemberRepository conversationMemberRepository;
    @Mock
    private CustomerAccountRepository customerAccountRepository;
    @Mock
    private CustomerRepository customerRepository;
    @Mock
    private SupportChatFaqRepository supportChatFaqRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private MessagingService messagingService;
    @Mock
    private MessagingResponseMapper responseMapper;

    private SupportChatFaqService supportChatFaqService;
    private CustomerSupportChatService service;

    @BeforeEach
    void setUp() {
        supportChatFaqService = new SupportChatFaqService(supportChatFaqRepository);
        service = new CustomerSupportChatService(
                conversationRepository,
                conversationMemberRepository,
                customerAccountRepository,
                customerRepository,
                supportChatFaqRepository,
                supportChatFaqService,
                userRepository,
                messagingService,
                responseMapper
        );
    }

    @Test
    void createsSupportGroupConversationWithActiveSupportStaffWhenNoneExists() {
        UUID customerUserId = UUID.randomUUID();
        UUID customerId = UUID.randomUUID();
        UUID adminId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();

        UserEntity customerUser = new UserEntity();
        customerUser.setId(customerUserId);
        customerUser.setUsername("khach_a");
        customerUser.setFullName("Khách A");
        customerUser.setRole(UserRole.CUSTOMER);

        UserEntity adminUser = new UserEntity();
        adminUser.setId(adminId);
        adminUser.setUsername("admin_1");
        adminUser.setFullName("Admin Hỗ Trợ");
        adminUser.setRole(UserRole.ADMIN);

        CustomerAccount account = CustomerAccount.builder()
                .userId(customerUserId)
                .customerId(customerId)
                .active(true)
                .build();
        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerName("Công ty TNHH Tự Động Hóa");

        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of());
        when(userRepository.findByIdAndIsDeletedFalse(customerUserId)).thenReturn(Optional.of(customerUser));
        when(userRepository.findByRoleInAndStatusAndIsDeletedFalse(
                List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER),
                UserStatus.ACTIVE
        )).thenReturn(List.of(adminUser));
        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(customerUserId))
                .thenReturn(Optional.of(account));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(conversationRepository.save(any(Conversation.class))).thenAnswer(inv -> {
            Conversation c = inv.getArgument(0);
            c.setId(convId);
            return c;
        });

        ConversationResponse expected = new ConversationResponse(
                convId,
                "GROUP",
                "Hỗ trợ • Công ty TNHH Tự Động Hóa",
                null,
                List.of(),
                null,
                null,
                false,
                null,
                false,
                0,
                Instant.now()
        );
        when(responseMapper.toConversationResponse(any(Conversation.class), eq(customerUserId)))
                .thenReturn(expected);

        ConversationResponse result = service.getOrCreateSupportConversation(customerUserId);

        assertThat(result.id()).isEqualTo(convId);
        assertThat(result.name()).isEqualTo("Hỗ trợ • Công ty TNHH Tự Động Hóa");

        ArgumentCaptor<Conversation> convCaptor = ArgumentCaptor.forClass(Conversation.class);
        verify(conversationRepository).save(convCaptor.capture());
        assertThat(convCaptor.getValue().getType()).isEqualTo(ConversationType.GROUP);
        assertThat(convCaptor.getValue().getName()).isEqualTo("Hỗ trợ • Công ty TNHH Tự Động Hóa");

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<ConversationMember>> membersCaptor = ArgumentCaptor.forClass(List.class);
        verify(conversationMemberRepository).saveAll(membersCaptor.capture());
        assertThat(membersCaptor.getValue())
                .extracting(ConversationMember::getUserId)
                .containsExactlyInAnyOrder(customerUserId, adminId);
    }

    @Test
    void reusesExistingSupportConversationAndDelegatesSendMessage() {
        UUID customerUserId = UUID.randomUUID();
        UUID staffId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();

        Conversation existing = Conversation.builder()
                .type(ConversationType.GROUP)
                .name("Hỗ trợ • Khách B")
                .build();
        existing.setId(convId);

        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of(existing));
        when(conversationMemberRepository.findByConversationId(convId)).thenReturn(List.of(
                ConversationMember.builder().conversationId(convId).userId(customerUserId).build(),
                ConversationMember.builder().conversationId(convId).userId(staffId).build()
        ));

        SendMessageRequest req = new SendMessageRequest("Xin chào kỹ thuật", null, "TEXT", null, null);
        MessageResponse expectedMsg = new MessageResponse(
                UUID.randomUUID(),
                convId,
                new MessageResponse.SenderInfo(customerUserId, "Khách B", null),
                "Xin chào kỹ thuật",
                null,
                "TEXT",
                Instant.now(),
                null,
                null,
                List.of(customerUserId),
                List.of(),
                List.of(),
                null,
                null
        );
        when(messagingService.sendMessage(convId, req, customerUserId)).thenReturn(expectedMsg);

        MessageResponse sent = service.sendMessage(customerUserId, req);

        assertThat(sent.content()).isEqualTo("Xin chào kỹ thuật");
        verify(conversationRepository, never()).save(any());
        verify(messagingService).sendMessage(convId, req, customerUserId);

        PageRequest pageable = PageRequest.of(0, 30);
        when(messagingService.getMessages(convId, customerUserId, pageable))
                .thenReturn(new PageImpl<>(List.of(expectedMsg)));
        Page<MessageResponse> page = service.getMessages(customerUserId, pageable);
        assertThat(page.getContent()).hasSize(1);
    }

    @Test
    void throwsBusinessExceptionWhenNoActiveSupportStaffAvailable() {
        UUID customerUserId = UUID.randomUUID();
        UserEntity customerUser = new UserEntity();
        customerUser.setId(customerUserId);
        customerUser.setUsername("khach_c");
        customerUser.setRole(UserRole.CUSTOMER);

        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of());
        when(userRepository.findByIdAndIsDeletedFalse(customerUserId)).thenReturn(Optional.of(customerUser));
        when(userRepository.findByRoleInAndStatusAndIsDeletedFalse(any(), eq(UserStatus.ACTIVE)))
                .thenReturn(List.of());

        assertThatThrownBy(() -> service.getOrCreateSupportConversation(customerUserId))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("hotline");
    }

    @Test
    void getUnreadSummaryForCustomer_doesNotCreateConversationWhenMissing() {
        UUID customerUserId = UUID.randomUUID();
        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of());

        var summary = service.getUnreadSummaryForCustomer(customerUserId);

        assertThat(summary.unreadCount()).isZero();
        assertThat(summary.unreadConversations()).isZero();
        assertThat(summary.conversationId()).isNull();
        verify(conversationRepository, never()).save(any());
    }

    @Test
    void getUnreadSummaryForCustomer_returnsUnreadCountForSupportConversation() {
        UUID customerUserId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();
        Conversation support = Conversation.builder()
                .type(ConversationType.GROUP)
                .name("Hỗ trợ • Khách VIP")
                .build();
        support.setId(convId);

        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of(support));
        when(responseMapper.countUnreadForMember(convId, customerUserId)).thenReturn(3L);

        var summary = service.getUnreadSummaryForCustomer(customerUserId);

        assertThat(summary.unreadCount()).isEqualTo(3L);
        assertThat(summary.unreadConversations()).isEqualTo(1);
        assertThat(summary.conversationId()).isEqualTo(convId);
    }

    @Test
    void getUnreadSummaryForStaff_aggregatesUnreadAcrossSupportConversations() {
        UUID staffUserId = UUID.randomUUID();
        UUID conv1Id = UUID.randomUUID();
        UUID conv2Id = UUID.randomUUID();

        Conversation c1 = Conversation.builder().type(ConversationType.GROUP).name("Hỗ trợ • A").build();
        c1.setId(conv1Id);
        Conversation c2 = Conversation.builder().type(ConversationType.GROUP).name("Hỗ trợ • B").build();
        c2.setId(conv2Id);

        when(conversationRepository.findSupportGroupConversations("Hỗ trợ • ", null))
                .thenReturn(List.of(c1, c2));
        when(responseMapper.countUnreadForSupportStaff(conv1Id, staffUserId)).thenReturn(2L);
        when(responseMapper.countUnreadForSupportStaff(conv2Id, staffUserId)).thenReturn(0L);

        var summary = service.getUnreadSummaryForStaff(staffUserId);

        assertThat(summary.unreadCount()).isEqualTo(2L);
        assertThat(summary.unreadConversations()).isEqualTo(1);
        assertThat(summary.conversationId()).isNull();
    }

    @Test
    void askPresetFaq_sendsCustomerQuestionAndInstantAutoReplyFromSupportStaff() {
        UUID customerUserId = UUID.randomUUID();
        UUID staffId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();
        UUID faqId = UUID.randomUUID();

        SupportChatFaq faq = SupportChatFaq.builder()
                .question("Thời gian bảo hành linh kiện thay thế là bao lâu?")
                .shortLabel("Chính sách bảo hành")
                .answer("Bảo hành từ 12 đến 24 tháng tùy dòng biến tần.")
                .category("WARRANTY")
                .displayOrder(1)
                .showAsQuickChip(true)
                .isActive(true)
                .build();
        faq.setId(faqId);

        Conversation existing = Conversation.builder()
                .type(ConversationType.GROUP)
                .name("Hỗ trợ • Khách C")
                .build();
        existing.setId(convId);

        UserEntity adminUser = new UserEntity();
        adminUser.setId(staffId);
        adminUser.setUsername("cskh_1");
        adminUser.setFullName("Hỗ trợ Inverter Like New");
        adminUser.setRole(UserRole.ADMIN);

        when(supportChatFaqRepository.findByIdAndIsDeletedFalse(faqId)).thenReturn(Optional.of(faq));
        when(conversationRepository.findByMember(customerUserId)).thenReturn(List.of(existing));
        when(conversationMemberRepository.findByConversationId(convId)).thenReturn(List.of(
                ConversationMember.builder().conversationId(convId).userId(customerUserId).build(),
                ConversationMember.builder().conversationId(convId).userId(staffId).build()
        ));
        when(userRepository.findByRoleInAndStatusAndIsDeletedFalse(
                List.of(UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER),
                UserStatus.ACTIVE
        )).thenReturn(List.of(adminUser));

        MessageResponse customerMsg = new MessageResponse(
                UUID.randomUUID(),
                convId,
                new MessageResponse.SenderInfo(customerUserId, "Khách C", null),
                "[Đơn #IC-01] Thời gian bảo hành linh kiện thay thế là bao lâu?",
                null,
                "TEXT",
                Instant.now(),
                null,
                null,
                List.of(customerUserId),
                List.of(),
                List.of(),
                null,
                null
        );
        MessageResponse autoReplyMsg = new MessageResponse(
                UUID.randomUUID(),
                convId,
                new MessageResponse.SenderInfo(staffId, "Hỗ trợ Inverter Like New", null),
                "[Trả lời tự động]\nBảo hành từ 12 đến 24 tháng tùy dòng biến tần.",
                null,
                "TEXT",
                Instant.now(),
                null,
                null,
                List.of(staffId),
                List.of(),
                List.of(),
                null,
                null
        );

        when(messagingService.sendMessage(eq(convId), any(SendMessageRequest.class), eq(customerUserId)))
                .thenReturn(customerMsg);
        when(messagingService.sendMessage(eq(convId), any(SendMessageRequest.class), eq(staffId)))
                .thenReturn(autoReplyMsg);

        AskSupportFaqResponse result = service.askPresetFaq(customerUserId, faqId, "IC-01");

        assertThat(result.faq().id()).isEqualTo(faqId);
        assertThat(result.customerMessage().content())
                .isEqualTo("[Đơn #IC-01] Thời gian bảo hành linh kiện thay thế là bao lâu?");
        assertThat(result.autoReplyMessage().content())
                .isEqualTo("[Trả lời tự động]\nBảo hành từ 12 đến 24 tháng tùy dòng biến tần.");
    }
}
