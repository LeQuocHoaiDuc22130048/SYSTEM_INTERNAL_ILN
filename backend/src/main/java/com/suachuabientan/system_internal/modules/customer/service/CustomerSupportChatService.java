package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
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
import com.suachuabientan.system_internal.modules.messaging.enums.ConversationMemberRole;
import com.suachuabientan.system_internal.modules.messaging.enums.ConversationType;
import com.suachuabientan.system_internal.modules.messaging.repository.ConversationMemberRepository;
import com.suachuabientan.system_internal.modules.messaging.repository.ConversationRepository;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingResponseMapper;
import com.suachuabientan.system_internal.modules.messaging.service.MessagingService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class CustomerSupportChatService {
    private static final String SUPPORT_GROUP_PREFIX = "Hỗ trợ • ";
    private static final int MAX_CONVERSATION_NAME_LENGTH = 100;
    private static final List<UserRole> PRIMARY_SUPPORT_ROLES = List.of(
            UserRole.SUPER_ADMIN,
            UserRole.ADMIN,
            UserRole.MANAGER
    );
    private static final List<UserRole> FALLBACK_SUPPORT_ROLES = List.of(
            UserRole.TECHNICIAN,
            UserRole.EMPLOYEE
    );

    private final ConversationRepository conversationRepository;
    private final ConversationMemberRepository conversationMemberRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final CustomerRepository customerRepository;
    private final UserRepository userRepository;
    private final MessagingService messagingService;
    private final MessagingResponseMapper responseMapper;

    @Transactional
    public ConversationResponse getOrCreateSupportConversation(UUID customerUserId) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        return responseMapper.toConversationResponse(conversation, customerUserId);
    }

    @Transactional
    public Page<MessageResponse> getMessages(UUID customerUserId, Pageable pageable) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        return messagingService.getMessages(conversation.getId(), customerUserId, pageable);
    }

    @Transactional
    public MessageResponse sendMessage(UUID customerUserId, SendMessageRequest request) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        return messagingService.sendMessage(conversation.getId(), request, customerUserId);
    }

    @Transactional
    public MessageResponse sendMediaMessage(
            UUID customerUserId,
            MultipartFile file,
            String content,
            String messageType,
            UUID parentMessageId) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        return messagingService.sendMediaMessage(
                conversation.getId(),
                file,
                content,
                messageType,
                parentMessageId,
                customerUserId
        );
    }

    @Transactional
    public void markAsRead(UUID customerUserId) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        messagingService.markAsRead(conversation.getId(), customerUserId);
    }

    private Conversation resolveOrCreateConversation(UUID customerUserId) {
        List<Conversation> existing = conversationRepository.findByMember(customerUserId);
        if (!existing.isEmpty()) {
            Conversation supportConversation = existing.stream()
                    .filter(c -> c.getType() == ConversationType.GROUP
                            && c.getName() != null
                            && c.getName().startsWith(SUPPORT_GROUP_PREFIX))
                    .findFirst()
                    .orElse(existing.get(0));
            ensureSupportStaffPresent(supportConversation.getId(), customerUserId);
            return supportConversation;
        }

        UserEntity customerUser = userRepository.findByIdAndIsDeletedFalse(customerUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy tài khoản: " + customerUserId));

        List<UserEntity> supportStaff = findSupportStaff(customerUserId);
        if (supportStaff.isEmpty()) {
            throw new BusinessException(
                    "Hiện chưa có kỹ thuật viên hoặc CSKH trực tuyến. Vui lòng gọi hotline để được hỗ trợ trực tiếp.",
                    400
            );
        }

        String displayName = resolveCustomerDisplayName(customerUser);
        String conversationName = buildConversationName(displayName);

        Conversation conversation = Conversation.builder()
                .type(ConversationType.GROUP)
                .name(conversationName)
                .build();
        Conversation saved = conversationRepository.save(conversation);

        Instant now = Instant.now();
        List<ConversationMember> members = new ArrayList<>();
        members.add(ConversationMember.builder()
                .conversationId(saved.getId())
                .userId(customerUserId)
                .joinAt(now)
                .lastReadAt(now)
                .isAdmin(false)
                .role(ConversationMemberRole.MEMBER)
                .canChat(true)
                .notificationsMuted(false)
                .build());

        for (UserEntity staff : supportStaff) {
            members.add(ConversationMember.builder()
                    .conversationId(saved.getId())
                    .userId(staff.getId())
                    .joinAt(now)
                    .lastReadAt(null)
                    .isAdmin(true)
                    .role(ConversationMemberRole.ADMIN)
                    .canChat(true)
                    .notificationsMuted(false)
                    .build());
        }
        conversationMemberRepository.saveAll(members);

        return saved;
    }

    private void ensureSupportStaffPresent(UUID conversationId, UUID customerUserId) {
        List<ConversationMember> members = conversationMemberRepository.findByConversationId(conversationId);
        boolean hasOtherMember = members.stream()
                .anyMatch(member -> !member.getUserId().equals(customerUserId));
        if (hasOtherMember) {
            return;
        }
        List<UserEntity> supportStaff = findSupportStaff(customerUserId);
        if (supportStaff.isEmpty()) {
            return;
        }
        Instant now = Instant.now();
        List<ConversationMember> newMembers = supportStaff.stream()
                .map(staff -> ConversationMember.builder()
                        .conversationId(conversationId)
                        .userId(staff.getId())
                        .joinAt(now)
                        .lastReadAt(null)
                        .isAdmin(true)
                        .role(ConversationMemberRole.ADMIN)
                        .canChat(true)
                        .notificationsMuted(false)
                        .build())
                .toList();
        conversationMemberRepository.saveAll(newMembers);
    }

    private List<UserEntity> findSupportStaff(UUID excludeUserId) {
        List<UserEntity> primary = userRepository
                .findByRoleInAndStatusAndIsDeletedFalse(PRIMARY_SUPPORT_ROLES, UserStatus.ACTIVE)
                .stream()
                .filter(user -> !user.getId().equals(excludeUserId))
                .toList();
        if (!primary.isEmpty()) {
            return primary;
        }
        return userRepository
                .findByRoleInAndStatusAndIsDeletedFalse(FALLBACK_SUPPORT_ROLES, UserStatus.ACTIVE)
                .stream()
                .filter(user -> !user.getId().equals(excludeUserId))
                .toList();
    }

    private String resolveCustomerDisplayName(UserEntity customerUser) {
        CustomerAccount account = customerAccountRepository
                .findByUserIdAndActiveTrueAndIsDeletedFalse(customerUser.getId())
                .orElse(null);
        if (account != null) {
            Customer customer = customerRepository
                    .findByIdAndIsDeletedFalse(account.getCustomerId())
                    .orElse(null);
            if (customer != null && StringUtils.hasText(customer.getCustomerName())) {
                return customer.getCustomerName().trim();
            }
        }
        if (StringUtils.hasText(customerUser.getFullName())) {
            return customerUser.getFullName().trim();
        }
        return customerUser.getUsername();
    }

    private String buildConversationName(String displayName) {
        String full = SUPPORT_GROUP_PREFIX + displayName;
        if (full.length() <= MAX_CONVERSATION_NAME_LENGTH) {
            return full;
        }
        return full.substring(0, MAX_CONVERSATION_NAME_LENGTH);
    }
}
