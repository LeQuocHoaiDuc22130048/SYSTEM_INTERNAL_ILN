package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.CreateCustomerFeedbackRequest;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerFeedbackResponse;
import com.suachuabientan.system_internal.modules.customer.dto.ReplyCustomerFeedbackRequest;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerFeedback;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerFeedbackReply;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerFeedbackReplyRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerFeedbackRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class OmnichannelCustomerFeedbackTest {

    @Mock private CustomerFeedbackRepository feedbackRepository;
    @Mock private CustomerAccountRepository customerAccountRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private UserRepository userRepository;
    @Mock private CustomerFeedbackReplyRepository feedbackReplyRepository;
    @Mock private CustomerEmailService customerEmailService;
    @Mock private CustomerSupportChatService customerSupportChatService;
    @Mock private NotificationService notificationService;

    private CustomerFeedbackService feedbackService;
    private ZaloDispatchService zaloDispatchService;

    @BeforeEach
    void setUp() {
        zaloDispatchService = new ZaloDispatchService();
        feedbackService = new CustomerFeedbackService(
                feedbackRepository,
                customerAccountRepository,
                customerRepository,
                userRepository
        );
        feedbackService.setFeedbackReplyRepository(feedbackReplyRepository);
        feedbackService.setCustomerEmailService(customerEmailService);
        feedbackService.setZaloDispatchService(zaloDispatchService);
        feedbackService.setCustomerSupportChatService(customerSupportChatService);
        feedbackService.setNotificationService(notificationService);
    }

    @Test
    void createFeedback_withEmailPreference_backfillsContactsAndSendsConfirmationEmail() {
        UUID userId = UUID.randomUUID();
        UUID customerId = UUID.randomUUID();

        CustomerAccount account = CustomerAccount.builder()
                .userId(userId)
                .customerId(customerId)
                .contactName("Anh Tuan")
                .active(true)
                .build();
        Customer customer = new Customer();
        customer.setId(customerId);
        customer.setCustomerCode("KH-100");
        customer.setCustomerName("Nha May Tuan Phat");

        when(customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId))
                .thenReturn(Optional.of(account));
        when(customerRepository.findByIdAndIsDeletedFalse(customerId)).thenReturn(Optional.of(customer));
        when(userRepository.findByIdAndIsDeletedFalse(userId)).thenReturn(Optional.of(new UserEntity()));
        when(feedbackRepository.save(any(CustomerFeedback.class))).thenAnswer(inv -> {
            CustomerFeedback f = inv.getArgument(0);
            f.setId(UUID.randomUUID());
            return f;
        });
        when(customerEmailService.isConfigured()).thenReturn(true);

        CreateCustomerFeedbackRequest req = new CreateCustomerFeedbackRequest();
        req.setOrderCode("RO-20261223-001");
        req.setType("WARRANTY_ISSUE");
        req.setRating(4);
        req.setContent("Can ho tro cai dat tham so bien tan");
        req.setPreferredChannel("EMAIL");
        req.setContactEmail("tuan@factory.vn");
        req.setContactPhone("0912345678");

        CustomerFeedbackResponse res = feedbackService.createFeedback(userId, req);

        assertEquals("EMAIL", res.getPreferredChannel());
        assertEquals("tuan@factory.vn", res.getCustomerEmail());
        assertEquals("0912345678", res.getCustomerPhone());
        assertEquals("tuan@factory.vn", customer.getEmail());
        assertEquals("0912345678", account.getPhone());
        verify(customerEmailService).sendFeedbackConfirmationEmail(
                eq("tuan@factory.vn"), eq("Nha May Tuan Phat"), eq("RO-20261223-001"), anyString(), anyString());
    }

    @Test
    void replyFeedback_multiChannel_dispatchesEmailZaloAndDirectChatAndSavesTimeline() {
        UUID feedbackId = UUID.randomUUID();
        UUID customerId = UUID.randomUUID();
        UUID staffId = UUID.randomUUID();
        UUID convId = UUID.randomUUID();
        UUID msgId = UUID.randomUUID();

        CustomerFeedback feedback = new CustomerFeedback();
        feedback.setId(feedbackId);
        feedback.setCustomerId(customerId);
        feedback.setCustomerName("Cong Ty Minh Anh");
        feedback.setCustomerPhone("+84 912 345 678");
        feedback.setCustomerEmail("minhanh@gmail.com");
        feedback.setOrderCode("RO-20261220-008");
        feedback.setType("WARRANTY_ISSUE");
        feedback.setTypeName("Khiếu nại / Bảo hành");
        feedback.setContent("May bao loi OC");
        feedback.setStatus("PENDING");

        when(feedbackRepository.findByIdAndIsDeletedFalse(feedbackId)).thenReturn(Optional.of(feedback));
        when(feedbackRepository.save(any(CustomerFeedback.class))).thenAnswer(inv -> inv.getArgument(0));
        when(customerEmailService.sendFeedbackReplyEmail(any(), any(), any(), any(), any(), any(), any()))
                .thenReturn(new CustomerEmailService.EmailDeliveryResult(true, null));
        when(customerSupportChatService.pushFeedbackReplyToCustomerChat(eq(customerId), eq(staffId), eq("RO-20261220-008"), anyString(), anyString()))
                .thenReturn(new CustomerSupportChatService.ChatDispatchResult(convId, msgId, true, null));
        when(feedbackReplyRepository.save(any(CustomerFeedbackReply.class))).thenAnswer(inv -> {
            CustomerFeedbackReply r = inv.getArgument(0);
            r.setId(UUID.randomUUID());
            return r;
        });
        when(feedbackReplyRepository.findByFeedbackIdAndIsDeletedFalseOrderByCreatedAtAsc(feedbackId))
                .thenAnswer(inv -> List.of());

        ReplyCustomerFeedbackRequest req = new ReplyCustomerFeedbackRequest();
        req.setStatus("IN_PROGRESS");
        req.setReply("Ky thuat vien se kiem tra va goi lai trong 30 phut.");
        req.setRepliedBy("Ky su Nam");
        req.setChannels(List.of("EMAIL", "ZALO", "IN_APP_CHAT"));

        CustomerFeedbackResponse res = feedbackService.replyFeedback(feedbackId, req, staffId, "nam");

        ArgumentCaptor<CustomerFeedbackReply> replyCaptor = ArgumentCaptor.forClass(CustomerFeedbackReply.class);
        verify(feedbackReplyRepository).save(replyCaptor.capture());
        CustomerFeedbackReply savedReply = replyCaptor.getValue();

        assertEquals("SENT", savedReply.getEmailStatus());
        assertEquals("minhanh@gmail.com", savedReply.getEmailRecipient());
        assertEquals("OPENED_ZALO", savedReply.getZaloStatus());
        assertEquals("https://zalo.me/0912345678", savedReply.getZaloDeepLink());
        assertEquals("SENT", savedReply.getChatStatus());
        assertEquals(convId, savedReply.getChatConversationId());
        assertEquals(msgId, savedReply.getChatMessageId());

        assertEquals("https://zalo.me/0912345678", res.getLatestZaloDeepLink());
        assertNotNull(res.getLatestZaloMessage());
        assertTrue(res.getLatestZaloMessage().contains("RO-20261220-008"));
        assertTrue(res.getLastReplyChannels().containsAll(List.of("PORTAL", "EMAIL", "ZALO", "IN_APP_CHAT")));
    }

    @Test
    void retryReplyEmail_updatesFailedReplyToSent() {
        UUID feedbackId = UUID.randomUUID();
        UUID replyId = UUID.randomUUID();

        CustomerFeedback feedback = new CustomerFeedback();
        feedback.setId(feedbackId);
        feedback.setCustomerName("Anh Hung");
        feedback.setOrderCode("RO-999");
        feedback.setStatusName("Đang xử lý");

        CustomerFeedbackReply failedReply = CustomerFeedbackReply.builder()
                .feedbackId(feedbackId)
                .senderName("Admin")
                .message("Da xu ly xong")
                .channels("PORTAL,EMAIL")
                .emailRecipient("hung@gmail.com")
                .emailStatus("FAILED")
                .emailError("Timeout")
                .build();
        failedReply.setId(replyId);

        when(feedbackRepository.findByIdAndIsDeletedFalse(feedbackId)).thenReturn(Optional.of(feedback));
        when(feedbackReplyRepository.findByIdAndFeedbackIdAndIsDeletedFalse(replyId, feedbackId))
                .thenReturn(Optional.of(failedReply));
        when(customerEmailService.isConfigured()).thenReturn(true);
        when(customerEmailService.sendFeedbackReplyEmail(eq("hung@gmail.com"), any(), any(), any(), any(), any(), any()))
                .thenReturn(new CustomerEmailService.EmailDeliveryResult(true, null));
        when(feedbackReplyRepository.findByFeedbackIdAndIsDeletedFalseOrderByCreatedAtAsc(feedbackId))
                .thenReturn(List.of(failedReply));

        CustomerFeedbackResponse res = feedbackService.retryReplyEmail(feedbackId, replyId, null);

        assertEquals("SENT", failedReply.getEmailStatus());
        assertNull(failedReply.getEmailError());
        assertEquals(1, res.getReplies().size());
        assertEquals("SENT", res.getReplies().get(0).getEmailStatus());
    }
}
