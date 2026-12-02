package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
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
    private UserRepository userRepository;
    @Mock
    private MessagingService messagingService;
    @Mock
    private MessagingResponseMapper responseMapper;

    private CustomerSupportChatService service;

    @BeforeEach
    void setUp() {
        service = new CustomerSupportChatService(
                conversationRepository,
                conversationMemberRepository,
                customerAccountRepository,
                customerRepository,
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
}
