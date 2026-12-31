package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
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
    private final SupportChatFaqRepository supportChatFaqRepository;
    private final SupportChatFaqService supportChatFaqService;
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
    public AskSupportFaqResponse askPresetFaq(UUID customerUserId, UUID faqId, String orderCode) {
        SupportChatFaq faq = supportChatFaqRepository.findByIdAndIsDeletedFalse(faqId)
                .filter(f -> Boolean.TRUE.equals(f.getIsActive()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy câu hỏi thường gặp đang hoạt động: " + faqId));

        Conversation conversation = resolveOrCreateConversation(customerUserId);

        String customerContent = StringUtils.hasText(orderCode)
                ? "[Đơn #" + orderCode.trim() + "] " + faq.getQuestion()
                : faq.getQuestion();
        SendMessageRequest customerReq = new SendMessageRequest(customerContent, null, "TEXT", null, null);
        MessageResponse customerMessage = messagingService.sendMessage(conversation.getId(), customerReq, customerUserId);

        MessageResponse autoReplyMessage = null;
        UUID staffSenderId = resolveFallbackStaffUserId(customerUserId);
        if (staffSenderId != null) {
            ensureStaffMemberPresent(conversation.getId(), staffSenderId);
            String replyContent = "[Trả lời tự động]\n" + faq.getAnswer().trim();
            SendMessageRequest replyReq = new SendMessageRequest(replyContent, null, "TEXT", null, null);
            autoReplyMessage = messagingService.sendMessage(conversation.getId(), replyReq, staffSenderId);
        }

        return new AskSupportFaqResponse(
                supportChatFaqService.toResponse(faq),
                customerMessage,
                autoReplyMessage
        );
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

    @Transactional(readOnly = true)
    public SupportChatUnreadSummary getUnreadSummaryForCustomer(UUID customerUserId) {
        List<Conversation> existing = conversationRepository.findByMember(customerUserId);
        if (existing.isEmpty()) {
            return new SupportChatUnreadSummary(0, 0, null);
        }
        Conversation supportConversation = existing.stream()
                .filter(c -> c.getType() == ConversationType.GROUP
                        && c.getName() != null
                        && c.getName().startsWith(SUPPORT_GROUP_PREFIX))
                .findFirst()
                .orElse(existing.get(0));
        long unread = responseMapper.countUnreadForMember(supportConversation.getId(), customerUserId);
        return new SupportChatUnreadSummary(unread, unread > 0 ? 1 : 0, supportConversation.getId());
    }

    @Transactional
    public void markAsRead(UUID customerUserId) {
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        messagingService.markAsRead(conversation.getId(), customerUserId);
    }

    // ── Admin / CSKH Support Chat APIs ────────────────────────────────────────

    @Transactional(readOnly = true)
    public SupportChatUnreadSummary getUnreadSummaryForStaff(UUID staffUserId) {
        List<Conversation> conversations = conversationRepository
                .findSupportGroupConversations(SUPPORT_GROUP_PREFIX, null);
        long totalUnread = 0;
        int unreadConversations = 0;
        for (Conversation c : conversations) {
            long unread = responseMapper.countUnreadForSupportStaff(c.getId(), staffUserId);
            if (unread > 0) {
                totalUnread += unread;
                unreadConversations++;
            }
        }
        return new SupportChatUnreadSummary(totalUnread, unreadConversations, null);
    }

    @Transactional(readOnly = true)
    public List<ConversationResponse> listSupportConversationsForStaff(UUID staffUserId, String keyword) {
        String cleanKeyword = StringUtils.hasText(keyword) ? keyword.trim() : null;
        List<Conversation> conversations = conversationRepository
                .findSupportGroupConversations(SUPPORT_GROUP_PREFIX, cleanKeyword);
        return conversations.stream()
                .map(c -> responseMapper.toConversationResponse(c, staffUserId))
                .toList();
    }

    @Transactional
    public ConversationResponse getOrCreateSupportConversationByCustomerId(UUID customerId, UUID staffUserId) {
        UUID customerUserId = resolvePrimaryCustomerUserId(customerId);
        Conversation conversation = resolveOrCreateConversation(customerUserId);
        ensureStaffMemberPresent(conversation.getId(), staffUserId);
        return responseMapper.toConversationResponse(conversation, staffUserId);
    }

    @Transactional
    public Page<MessageResponse> getMessagesForStaff(UUID conversationId, UUID staffUserId, Pageable pageable) {
        Conversation conversation = requireSupportConversation(conversationId);
        ensureStaffMemberPresent(conversation.getId(), staffUserId);
        return messagingService.getMessages(conversation.getId(), staffUserId, pageable);
    }

    @Transactional
    public MessageResponse sendMessageAsStaff(UUID conversationId, SendMessageRequest request, UUID staffUserId) {
        Conversation conversation = requireSupportConversation(conversationId);
        ensureStaffMemberPresent(conversation.getId(), staffUserId);
        return messagingService.sendMessage(conversation.getId(), request, staffUserId);
    }

    @Transactional
    public MessageResponse sendMediaMessageAsStaff(
            UUID conversationId,
            MultipartFile file,
            String content,
            String messageType,
            UUID parentMessageId,
            UUID staffUserId) {
        Conversation conversation = requireSupportConversation(conversationId);
        ensureStaffMemberPresent(conversation.getId(), staffUserId);
        return messagingService.sendMediaMessage(
                conversation.getId(),
                file,
                content,
                messageType,
                parentMessageId,
                staffUserId
        );
    }

    @Transactional
    public void markAsReadAsStaff(UUID conversationId, UUID staffUserId) {
        Conversation conversation = requireSupportConversation(conversationId);
        ensureStaffMemberPresent(conversation.getId(), staffUserId);
        messagingService.markAsRead(conversation.getId(), staffUserId);
    }

    @Transactional
    public ChatDispatchResult pushFeedbackReplyToCustomerChat(
            UUID customerId,
            UUID staffUserId,
            String orderCode,
            String feedbackTypeName,
            String replyMessage) {
        if (customerId == null) {
            return new ChatDispatchResult(null, null, false, "Phản hồi không gắn với tài khoản khách hàng");
        }
        try {
            UUID customerUserId = resolvePrimaryCustomerUserId(customerId);
            Conversation conversation = resolveOrCreateConversation(customerUserId);
            UUID senderId = staffUserId != null ? staffUserId : resolveFallbackStaffUserId(customerUserId);
            if (senderId == null) {
                return new ChatDispatchResult(conversation.getId(), null, false, "Không xác định được tài khoản nhân viên gửi tin");
            }
            ensureStaffMemberPresent(conversation.getId(), senderId);

            String header = StringUtils.hasText(orderCode)
                    ? "[Phản hồi CSKH • " + orderCode.trim() + "]"
                    : "[Phản hồi CSKH" + (StringUtils.hasText(feedbackTypeName) ? " • " + feedbackTypeName.trim() : "") + "]";
            String content = header + "\n" + (replyMessage != null ? replyMessage.trim() : "");

            SendMessageRequest msgReq = new SendMessageRequest(content, null, "TEXT", null, null);
            MessageResponse sent = messagingService.sendMessage(conversation.getId(), msgReq, senderId);
            return new ChatDispatchResult(conversation.getId(), sent.id(), true, null);
        } catch (Exception ex) {
            return new ChatDispatchResult(null, null, false, ex.getMessage());
        }
    }

    private Conversation requireSupportConversation(UUID conversationId) {
        Conversation conversation = conversationRepository.findByIdAndIsDeletedFalse(conversationId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy cuộc trò chuyện hỗ trợ: " + conversationId));
        if (conversation.getType() != ConversationType.GROUP
                || conversation.getName() == null
                || !conversation.getName().startsWith(SUPPORT_GROUP_PREFIX)) {
            throw new BusinessException("Cuộc trò chuyện này không thuộc kênh hỗ trợ khách hàng", 403);
        }
        return conversation;
    }

    private UUID resolvePrimaryCustomerUserId(UUID customerId) {
        List<CustomerAccount> accounts = customerAccountRepository
                .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(customerId)
                .stream()
                .filter(CustomerAccount::isActive)
                .toList();
        if (accounts.isEmpty()) {
            throw new BusinessException("Khách hàng này chưa có tài khoản Portal/App đang hoạt động để chat trực tiếp", 400);
        }
        return accounts.stream()
                .filter(CustomerAccount::isPrimary)
                .findFirst()
                .orElse(accounts.get(0))
                .getUserId();
    }

    private UUID resolveFallbackStaffUserId(UUID excludeUserId) {
        List<UserEntity> staff = findSupportStaff(excludeUserId);
        return staff.isEmpty() ? null : staff.get(0).getId();
    }

    private void ensureStaffMemberPresent(UUID conversationId, UUID staffUserId) {
        if (staffUserId == null) {
            return;
        }
        boolean alreadyMember = conversationMemberRepository.findByConversationId(conversationId)
                .stream()
                .anyMatch(m -> staffUserId.equals(m.getUserId()));
        if (alreadyMember) {
            return;
        }
        conversationMemberRepository.save(ConversationMember.builder()
                .conversationId(conversationId)
                .userId(staffUserId)
                .joinAt(Instant.now())
                .lastReadAt(null)
                .isAdmin(true)
                .role(ConversationMemberRole.ADMIN)
                .canChat(true)
                .notificationsMuted(false)
                .build());
    }

    public record ChatDispatchResult(UUID conversationId, UUID messageId, boolean sent, String error) {}

    public record SupportChatUnreadSummary(long unreadCount, int unreadConversations, UUID conversationId) {}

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
