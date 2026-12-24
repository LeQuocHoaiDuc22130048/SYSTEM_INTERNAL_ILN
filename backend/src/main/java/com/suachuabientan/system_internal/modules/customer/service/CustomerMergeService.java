package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerAccountResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerMergeResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerResponse;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.security.service.AuthCacheService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.List;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerMergeService {

    private final CustomerRepository customerRepository;
    private final CustomerAccountRepository customerAccountRepository;
    private final UserRepository userRepository;
    private final JdbcTemplate jdbcTemplate;

    private AuthCacheService authCacheService;

    @Autowired(required = false)
    public void setAuthCacheService(AuthCacheService authCacheService) {
        this.authCacheService = authCacheService;
    }

    /**
     * Gộp toàn bộ dữ liệu từ hồ sơ khách hàng nguồn (source) sang hồ sơ khách hàng đích (target),
     * sau đó vô hiệu hóa và xóa mềm hồ sơ nguồn.
     */
    @Transactional
    public CustomerMergeResponse mergeCustomers(UUID targetCustomerId, UUID sourceCustomerId, UUID actorUserId) {
        if (targetCustomerId == null || sourceCustomerId == null) {
            throw new BusinessException("Thiếu mã hồ sơ khách hàng nguồn hoặc đích", 400);
        }
        if (targetCustomerId.equals(sourceCustomerId)) {
            throw new BusinessException("Không thể gộp cùng một hồ sơ khách hàng", 400);
        }

        Customer target = customerRepository.findByIdAndIsDeletedFalse(targetCustomerId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng đích: " + targetCustomerId));
        Customer source = customerRepository.findByIdAndIsDeletedFalse(sourceCustomerId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng nguồn: " + sourceCustomerId));

        if (!target.isActive()) {
            throw new BusinessException("Hồ sơ khách hàng đích đang ngừng hoạt động, không thể gộp vào", 400);
        }

        List<CustomerAccount> sourceAccounts = customerAccountRepository
                .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(sourceCustomerId);
        boolean targetHasPrimary = customerAccountRepository
                .existsByCustomerIdAndActiveTrueAndIsDeletedFalse(targetCustomerId);

        int movedAccounts = 0;
        for (CustomerAccount acc : sourceAccounts) {
            acc.setCustomerId(targetCustomerId);
            if (targetHasPrimary) {
                acc.setPrimary(false);
            } else if (acc.isActive() && acc.isPrimary()) {
                targetHasPrimary = true;
            }
            customerAccountRepository.save(acc);
            evictUserCache(acc.getUserId());
            movedAccounts++;
        }

        MergeCounts counts = moveCustomerData(sourceCustomerId, targetCustomerId);
        backfillCustomerFields(target, source);
        customerRepository.save(target);

        source.setActive(false);
        source.softDelete(actorUserId);
        customerRepository.save(source);

        log.info("Gộp hồ sơ khách hàng thành công: source={} -> target={}, orders={}, accounts={}, requests={}, feedbacks={}, quotations={}, inverters={}, by={}",
                sourceCustomerId, targetCustomerId, counts.orders(), movedAccounts,
                counts.repairRequests(), counts.feedbacks(), counts.quotations(), counts.inverters(), actorUserId);

        return new CustomerMergeResponse(
                toCustomerResponse(target),
                sourceCustomerId,
                counts.orders(),
                movedAccounts,
                counts.repairRequests(),
                counts.feedbacks(),
                counts.quotations(),
                counts.inverters()
        );
    }

    /**
     * Chuyển một tài khoản khách hàng sang hồ sơ khách hàng đích.
     * Nếu mergeSourceIfEmpty=true và hồ sơ cũ không còn tài khoản nào khác, tự động gộp dữ liệu và xóa mềm hồ sơ cũ.
     */
    @Transactional
    public CustomerAccountResponse reassignAccount(
            UUID currentCustomerId,
            UUID accountId,
            UUID targetCustomerId,
            boolean mergeSourceIfEmpty,
            UUID actorUserId) {
        if (targetCustomerId == null) {
            throw new BusinessException("Vui lòng chọn hồ sơ khách hàng đích", 400);
        }

        CustomerAccount account = customerAccountRepository.findByIdAndIsDeletedFalse(accountId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy tài khoản: " + accountId));
        if (!account.getCustomerId().equals(currentCustomerId)) {
            throw new BusinessException("Tài khoản không thuộc hồ sơ khách hàng hiện tại", 400);
        }
        if (currentCustomerId.equals(targetCustomerId)) {
            throw new BusinessException("Tài khoản đã thuộc hồ sơ khách hàng này", 400);
        }

        Customer target = customerRepository.findByIdAndIsDeletedFalse(targetCustomerId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng đích: " + targetCustomerId));
        if (!target.isActive()) {
            throw new BusinessException("Hồ sơ khách hàng đích đang ngừng hoạt động", 400);
        }

        boolean targetAlreadyHasActive = customerAccountRepository
                .existsByCustomerIdAndActiveTrueAndIsDeletedFalseAndIdNot(targetCustomerId, account.getId());
        account.setCustomerId(targetCustomerId);
        account.setPrimary(!targetAlreadyHasActive);
        customerAccountRepository.save(account);
        evictUserCache(account.getUserId());

        if (!StringUtils.hasText(target.getEmail()) && StringUtils.hasText(account.getEmail())) {
            target.setEmail(account.getEmail().trim());
            customerRepository.save(target);
        }

        if (mergeSourceIfEmpty) {
            long remainingAccounts = customerAccountRepository
                    .countByCustomerIdAndIsDeletedFalseAndIdNot(currentCustomerId, account.getId());
            if (remainingAccounts == 0) {
                customerRepository.findByIdAndIsDeletedFalse(currentCustomerId).ifPresent(source -> {
                    moveCustomerData(currentCustomerId, targetCustomerId);
                    backfillCustomerFields(target, source);
                    customerRepository.save(target);
                    source.setActive(false);
                    source.softDelete(actorUserId);
                    customerRepository.save(source);
                });
            }
        }

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(account.getUserId()).orElse(null);
        log.info("Chuyển tài khoản khách hàng: accountId={}, from={} -> to={}, mergeSourceIfEmpty={}, by={}",
                accountId, currentCustomerId, targetCustomerId, mergeSourceIfEmpty, actorUserId);

        return new CustomerAccountResponse(
                account.getId(),
                account.getUserId(),
                account.getCustomerId(),
                user != null ? user.getUsername() : "",
                account.getContactName(),
                account.getPhone(),
                account.getEmail(),
                account.isActive(),
                account.isMustChangePassword(),
                account.getCreatedAt(),
                user != null && user.isGoogleLinked(),
                user == null || user.hasPassword()
        );
    }

    /**
     * Dùng nội bộ khi khách hàng tự liên kết sang hồ sơ cũ: gộp dữ liệu từ hồ sơ tạm sang hồ sơ cũ
     * nếu hồ sơ tạm không còn tài khoản nào khác.
     */
    @Transactional
    public void mergeAndArchiveTemporaryCustomer(UUID sourceCustomerId, UUID targetCustomerId, UUID excludeAccountId, UUID actorUserId) {
        if (sourceCustomerId == null || targetCustomerId == null || sourceCustomerId.equals(targetCustomerId)) {
            return;
        }
        long remainingAccounts = customerAccountRepository
                .countByCustomerIdAndIsDeletedFalseAndIdNot(sourceCustomerId, excludeAccountId);
        if (remainingAccounts > 0) {
            return;
        }
        Customer source = customerRepository.findByIdAndIsDeletedFalse(sourceCustomerId).orElse(null);
        Customer target = customerRepository.findByIdAndIsDeletedFalse(targetCustomerId).orElse(null);
        if (source == null || target == null) {
            return;
        }
        moveCustomerData(sourceCustomerId, targetCustomerId);
        backfillCustomerFields(target, source);
        customerRepository.save(target);

        source.setActive(false);
        source.softDelete(actorUserId);
        customerRepository.save(source);
    }

    private MergeCounts moveCustomerData(UUID sourceCustomerId, UUID targetCustomerId) {
        int movedOrders = updateCustomerForeignKey("repair_orders", targetCustomerId, sourceCustomerId);
        updateCustomerForeignKey("customer_invitations", targetCustomerId, sourceCustomerId);
        int movedFeedbacks = updateCustomerForeignKey("customer_feedbacks", targetCustomerId, sourceCustomerId);
        int movedQuotations = updateCustomerForeignKey("repair_quotations", targetCustomerId, sourceCustomerId);
        int movedRequests = updateCustomerForeignKey("customer_repair_requests", targetCustomerId, sourceCustomerId);
        int movedInverterItems = updateCustomerForeignKey("inverter_items", targetCustomerId, sourceCustomerId);
        int movedInverterTransfers = updateCustomerForeignKey("inverter_transfer_requests", targetCustomerId, sourceCustomerId);
        return new MergeCounts(movedOrders, movedRequests, movedFeedbacks, movedQuotations, movedInverterItems + movedInverterTransfers);
    }

    private int updateCustomerForeignKey(String tableName, UUID targetCustomerId, UUID sourceCustomerId) {
        try {
            return jdbcTemplate.update(
                    "UPDATE " + tableName + " SET customer_id = ? WHERE customer_id = ?",
                    targetCustomerId,
                    sourceCustomerId
            );
        } catch (Exception ex) {
            log.warn("Bỏ qua cập nhật bảng {} khi gộp khách hàng {} -> {}: {}",
                    tableName, sourceCustomerId, targetCustomerId, ex.getMessage());
            return 0;
        }
    }

    private void backfillCustomerFields(Customer target, Customer source) {
        if (!StringUtils.hasText(target.getPhone()) && StringUtils.hasText(source.getPhone())) {
            target.setPhone(source.getPhone().trim());
        }
        if (!StringUtils.hasText(target.getEmail()) && StringUtils.hasText(source.getEmail())) {
            target.setEmail(source.getEmail().trim());
        }
        if (!StringUtils.hasText(target.getAddress()) && StringUtils.hasText(source.getAddress())) {
            target.setAddress(source.getAddress().trim());
        }
        if (!StringUtils.hasText(target.getTaxCode()) && StringUtils.hasText(source.getTaxCode())) {
            target.setTaxCode(source.getTaxCode().trim());
        }
        if (StringUtils.hasText(source.getNotes())) {
            String appended = "Gộp từ " + source.getCustomerCode() + ": " + source.getNotes().trim();
            if (!StringUtils.hasText(target.getNotes())) {
                target.setNotes(appended);
            } else if (!target.getNotes().contains(source.getCustomerCode())) {
                String merged = target.getNotes().trim() + "\n" + appended;
                target.setNotes(merged.length() > 2000 ? merged.substring(0, 2000) : merged);
            }
        }
    }

    private void evictUserCache(UUID userId) {
        if (authCacheService != null && userId != null) {
            authCacheService.evictByUserId(userId);
        }
    }

    private CustomerResponse toCustomerResponse(Customer customer) {
        return new CustomerResponse(
                customer.getId(),
                customer.getCustomerCode(),
                customer.getCustomerName(),
                customer.getType(),
                customer.getPhone(),
                customer.getEmail(),
                customer.getAddress(),
                customer.getTaxCode(),
                customer.getNotes(),
                customer.isActive(),
                customer.getCreatedAt(),
                customer.getUpdatedAt()
        );
    }

    private record MergeCounts(int orders, int repairRequests, int feedbacks, int quotations, int inverters) {}
}
