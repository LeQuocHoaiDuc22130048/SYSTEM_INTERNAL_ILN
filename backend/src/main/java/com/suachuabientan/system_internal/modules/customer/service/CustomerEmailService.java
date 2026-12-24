package com.suachuabientan.system_internal.modules.customer.service;

import jakarta.mail.internet.InternetAddress;
import jakarta.mail.internet.MimeMessage;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.util.HtmlUtils;

import java.nio.charset.StandardCharsets;

@Slf4j
@Service
public class CustomerEmailService {

    private final ObjectProvider<JavaMailSender> mailSenderProvider;
    private final String mailUsername;
    private final String mailPassword;
    private final String mailFrom;
    private final String mailFromName;
    private final String portalUrl;

    public CustomerEmailService(
            ObjectProvider<JavaMailSender> mailSenderProvider,
            @Value("${spring.mail.username:}") String mailUsername,
            @Value("${spring.mail.password:}") String mailPassword,
            @Value("${app.mail.from:}") String mailFrom,
            @Value("${app.mail.from-name:Inverter Like New}") String mailFromName,
            @Value("${app.mail.portal-url:https://inverterlikenew.com/#portal}") String portalUrl) {
        this.mailSenderProvider = mailSenderProvider;
        this.mailUsername = mailUsername != null ? mailUsername.trim() : "";
        this.mailPassword = mailPassword != null ? mailPassword.trim() : "";
        this.mailFrom = StringUtils.hasText(mailFrom) ? mailFrom.trim() : this.mailUsername;
        this.mailFromName = StringUtils.hasText(mailFromName) ? mailFromName.trim() : "Inverter Like New";
        this.portalUrl = StringUtils.hasText(portalUrl) ? portalUrl.trim() : "https://inverterlikenew.com/#portal";
    }

    public boolean isConfigured() {
        return mailSenderProvider.getIfAvailable() != null
                && StringUtils.hasText(mailUsername)
                && StringUtils.hasText(mailPassword)
                && StringUtils.hasText(mailFrom);
    }

    public String getMailFrom() {
        return StringUtils.hasText(mailFrom) ? mailFrom : null;
    }

    public EmailDeliveryResult sendFeedbackReplyEmail(
            String toEmail,
            String customerName,
            String orderCode,
            String feedbackTypeName,
            String replyMessage,
            String staffName,
            String statusName) {
        if (!StringUtils.hasText(toEmail)) {
            return new EmailDeliveryResult(false, "Khách hàng chưa có địa chỉ Email để gửi phản hồi");
        }
        if (!isConfigured()) {
            return new EmailDeliveryResult(false, "Máy chủ chưa cấu hình SMTP Email (MAIL_USERNAME / MAIL_PASSWORD)");
        }

        String safeRecipient = toEmail.trim();
        String safeOrder = StringUtils.hasText(orderCode) ? orderCode.trim() : "Ý kiến chung";
        String subject = "[Inverter Like New] Phản hồi hỗ trợ — " + safeOrder;
        String htmlBody = buildReplyHtml(
                customerName,
                safeOrder,
                feedbackTypeName,
                replyMessage,
                staffName,
                statusName
        );
        return sendHtml(safeRecipient, subject, htmlBody);
    }

    public EmailDeliveryResult sendFeedbackConfirmationEmail(
            String toEmail,
            String customerName,
            String orderCode,
            String feedbackTypeName,
            String content) {
        if (!StringUtils.hasText(toEmail) || !isConfigured()) {
            return new EmailDeliveryResult(false, "SMTP chưa cấu hình hoặc thiếu email");
        }

        String safeOrder = StringUtils.hasText(orderCode) ? orderCode.trim() : "Ý kiến chung";
        String subject = "[Inverter Like New] Đã tiếp nhận phản hồi của Quý khách — " + safeOrder;
        String safeCustomer = HtmlUtils.htmlEscape(StringUtils.hasText(customerName) ? customerName : "Quý khách");
        String safeType = HtmlUtils.htmlEscape(StringUtils.hasText(feedbackTypeName) ? feedbackTypeName : "Phản hồi khách hàng");
        String safeContent = HtmlUtils.htmlEscape(content != null ? content : "").replace("\n", "<br/>");
        String safePortal = HtmlUtils.htmlEscape(portalUrl);

        String htmlBody = """
                <div style="font-family:Arial,Helvetica,sans-serif;max-width:600px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:14px;overflow:hidden;">
                  <div style="background:linear-gradient(135deg,#132668,#1a6ee5);color:#ffffff;padding:20px 24px;">
                    <h2 style="margin:0;font-size:18px;">Inverter Like New — Xác nhận tiếp nhận phản hồi</h2>
                  </div>
                  <div style="padding:22px 24px;color:#1e293b;line-height:1.6;font-size:14px;">
                    <p style="margin-top:0;">Kính gửi <strong>%s</strong>,</p>
                    <p>Chúng tôi đã tiếp nhận <strong>%s</strong> (mã tham chiếu: <strong>%s</strong>) của Quý khách với nội dung:</p>
                    <div style="background:#f8fafc;border-left:4px solid #1a6ee5;padding:12px 14px;border-radius:6px;margin:14px 0;color:#334155;">%s</div>
                    <p>Đội ngũ CSKH &amp; Kỹ thuật sẽ kiểm tra và phản hồi tới Quý khách trong thời gian sớm nhất.</p>
                    <div style="margin:20px 0;">
                      <a href="%s" style="display:inline-block;background:#1a6ee5;color:#ffffff;text-decoration:none;padding:10px 18px;border-radius:8px;font-weight:600;">Mở Cổng khách hàng / Chat trực tiếp</a>
                    </div>
                  </div>
                </div>
                """.formatted(safeCustomer, safeType, HtmlUtils.htmlEscape(safeOrder), safeContent, safePortal);

        return sendHtml(toEmail.trim(), subject, htmlBody);
    }

    private String buildReplyHtml(
            String customerName,
            String orderCode,
            String feedbackTypeName,
            String replyMessage,
            String staffName,
            String statusName) {
        String safeCustomer = HtmlUtils.htmlEscape(StringUtils.hasText(customerName) ? customerName : "Quý khách");
        String safeOrder = HtmlUtils.htmlEscape(orderCode);
        String safeType = HtmlUtils.htmlEscape(StringUtils.hasText(feedbackTypeName) ? feedbackTypeName : "Phản hồi CSKH");
        String safeReply = HtmlUtils.htmlEscape(replyMessage != null ? replyMessage : "").replace("\n", "<br/>");
        String safeStaff = HtmlUtils.htmlEscape(StringUtils.hasText(staffName) ? staffName : "Đội ngũ CSKH Inverter Like New");
        String safeStatus = HtmlUtils.htmlEscape(StringUtils.hasText(statusName) ? statusName : "Đang xử lý");
        String safePortal = HtmlUtils.htmlEscape(portalUrl);

        return """
                <div style="font-family:Arial,Helvetica,sans-serif;max-width:600px;margin:0 auto;background:#ffffff;border:1px solid #e2e8f0;border-radius:14px;overflow:hidden;">
                  <div style="background:linear-gradient(135deg,#132668,#1a6ee5);color:#ffffff;padding:20px 24px;">
                    <h2 style="margin:0;font-size:18px;">Inverter Like New — Phản hồi từ CSKH &amp; Kỹ thuật</h2>
                    <p style="margin:6px 0 0;font-size:13px;opacity:0.9;">%s • Mã tham chiếu: %s</p>
                  </div>
                  <div style="padding:22px 24px;color:#1e293b;line-height:1.6;font-size:14px;">
                    <p style="margin-top:0;">Kính gửi <strong>%s</strong>,</p>
                    <p>Yêu cầu phản hồi của Quý khách vừa được cập nhật trạng thái: <strong style="color:#1a6ee5;">%s</strong>.</p>
                    <div style="background:#eff6ff;border-left:4px solid #1a6ee5;padding:14px 16px;border-radius:8px;margin:16px 0;color:#0f172a;">
                      <div style="font-size:12px;color:#475569;margin-bottom:6px;">Phản hồi từ <strong>%s</strong>:</div>
                      <div>%s</div>
                    </div>
                    <p>Quý khách có thể mở Cổng khách hàng để xem chi tiết hoặc nhắn tin trực tiếp với kỹ thuật viên:</p>
                    <div style="margin:20px 0;">
                      <a href="%s" style="display:inline-block;background:#1a6ee5;color:#ffffff;text-decoration:none;padding:11px 20px;border-radius:8px;font-weight:600;">Xem phản hồi &amp; Chat trực tiếp</a>
                    </div>
                    <hr style="border:none;border-top:1px solid #e2e8f0;margin:20px 0;"/>
                    <p style="font-size:12px;color:#64748b;margin:0;">Email này được gửi tự động từ Hệ thống Chăm sóc Khách hàng Inverter Like New.</p>
                  </div>
                </div>
                """.formatted(safeType, safeOrder, safeCustomer, safeStatus, safeStaff, safeReply, safePortal);
    }

    private EmailDeliveryResult sendHtml(String toEmail, String subject, String htmlBody) {
        JavaMailSender sender = mailSenderProvider.getIfAvailable();
        if (sender == null) {
            return new EmailDeliveryResult(false, "JavaMailSender chưa khả dụng");
        }
        try {
            MimeMessage mimeMessage = sender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(mimeMessage, true, StandardCharsets.UTF_8.name());
            helper.setFrom(new InternetAddress(mailFrom, mailFromName, StandardCharsets.UTF_8.name()));
            helper.setTo(toEmail);
            helper.setSubject(subject);
            helper.setText(htmlBody, true);
            sender.send(mimeMessage);
            log.info("Đã gửi email phản hồi tới {}", toEmail);
            return new EmailDeliveryResult(true, null);
        } catch (Exception ex) {
            log.warn("Gửi email tới {} thất bại: {}", toEmail, ex.getMessage());
            return new EmailDeliveryResult(false, ex.getMessage());
        }
    }

    public record EmailDeliveryResult(boolean sent, String error) {}
}
