package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.customer.dto.*;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.entity.CustomerAccount;
import com.suachuabientan.system_internal.modules.customer.entity.RepairOrderConfirmation;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerType;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerAccountRepository;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.customer.repository.RepairOrderConfirmationRepository;
import com.suachuabientan.system_internal.modules.notification.enums.NotificationType;
import com.suachuabientan.system_internal.modules.notification.service.NotificationService;
import com.suachuabientan.system_internal.modules.quotation.entity.RepairQuotationItem;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationItemDecision;
import com.suachuabientan.system_internal.modules.quotation.enums.QuotationStatus;
import com.suachuabientan.system_internal.modules.quotation.repository.RepairQuotationItemRepository;
import com.suachuabientan.system_internal.modules.repair.dto.request.PublishCustomerMediaRequest;
import com.suachuabientan.system_internal.modules.repair.dto.request.PublishCustomerUpdateRequest;
import com.suachuabientan.system_internal.modules.repair.dto.response.RepairWorkflowStepResponse;
import com.suachuabientan.system_internal.modules.repair.entity.RepairDevice;
import com.suachuabientan.system_internal.modules.repair.entity.RepairImage;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerMedia;
import com.suachuabientan.system_internal.modules.repair.entity.RepairCustomerUpdate;
import com.suachuabientan.system_internal.modules.repair.entity.RepairTimeline;
import com.suachuabientan.system_internal.modules.repair.entity.RepairWorkflowStep;
import com.suachuabientan.system_internal.modules.repair.enums.RepairStatus;
import com.suachuabientan.system_internal.modules.repair.repository.RepairDeviceRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairImageRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairTimelineRepository;
import com.suachuabientan.system_internal.modules.auth.dto.request.ChangePasswordRequest;
import com.suachuabientan.system_internal.modules.auth.service.AuthService;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairCustomerMediaRepository;
import com.suachuabientan.system_internal.modules.repair.repository.RepairCustomerUpdateRepository;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.repair.enums.RepairMediaType;
import com.suachuabientan.system_internal.modules.repair.service.RepairMediaStorageService;
import com.suachuabientan.system_internal.modules.repair.service.RepairWorkflowService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerPortalService {

    private final CustomerAccountRepository customerAccountRepository;
    private final CustomerRepository customerRepository;
    private final RepairOrderRepository repairOrderRepository;
    private final RepairDeviceRepository repairDeviceRepository;
    private final RepairCustomerUpdateRepository repairCustomerUpdateRepository;
    private final RepairCustomerMediaRepository repairCustomerMediaRepository;
    private final RepairImageRepository repairImageRepository;
    private final RepairTimelineRepository repairTimelineRepository;
    private final AuthService authService;
    private final UserRepository userRepository;
    private final RepairMediaStorageService repairMediaStorageService;

    private com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setMediaLifecycleService(
            com.suachuabientan.system_internal.modules.mediacleanup.service.MediaLifecycleService mediaLifecycleService) {
        this.mediaLifecycleService = mediaLifecycleService;
    }

    private NotificationService notificationService;
    private RepairOrderConfirmationRepository confirmationRepository;
    private RepairQuotationItemRepository quotationItemRepository;
    private RepairWorkflowService repairWorkflowService;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setNotificationService(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setConfirmationRepository(RepairOrderConfirmationRepository confirmationRepository) {
        this.confirmationRepository = confirmationRepository;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setQuotationItemRepository(RepairQuotationItemRepository quotationItemRepository) {
        this.quotationItemRepository = quotationItemRepository;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setRepairWorkflowService(RepairWorkflowService repairWorkflowService) {
        this.repairWorkflowService = repairWorkflowService;
    }

    @Transactional
    public String uploadFeedbackImage(UUID userId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Tệp ảnh tải lên không được để trống", 400);
        }
        getCurrentCustomerId(userId);
        RepairMediaStorageService.StoredMedia stored = repairMediaStorageService.store(file, RepairMediaType.IMAGE);
        return stored.publicUrl();
    }

    @Transactional(readOnly = true)
    public CustomerAccountProfileResponse getAccountProfile(UUID userId) {
        CustomerAccount account = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết với hồ sơ khách hàng nào hoặc đã bị khóa", 403));

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông tin tài khoản: " + userId));

        Customer customer = customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng: " + account.getCustomerId()));

        return new CustomerAccountProfileResponse(
                user.getId(),
                user.getUsername(),
                account.getContactName() != null ? account.getContactName() : user.getFullName(),
                account.getPhone() != null ? account.getPhone() : user.getPhone(),
                account.getEmail() != null ? account.getEmail() : user.getEmail(),
                user.getAvatarUrl(),
                customer.getId(),
                customer.getCustomerCode(),
                customer.getCustomerName(),
                customer.getAddress(),
                customer.getTaxCode(),
                user.hasPassword(),
                user.isGoogleLinked(),
                user.isGoogleLinked() ? user.getEmail() : null
        );
    }

    @Transactional
    public CustomerAccountProfileResponse updateAccountProfile(UUID userId, UpdateCustomerAccountProfileRequest request) {
        CustomerAccount account = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết với hồ sơ khách hàng nào hoặc đã bị khóa", 403));

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông tin tài khoản: " + userId));

        String contactName = request.contactName() != null ? request.contactName().strip() : "";
        String phone = request.phone() != null && !request.phone().isBlank() ? request.phone().strip() : null;
        String email = request.email() != null && !request.email().isBlank() ? request.email().strip() : null;

        user.setFullName(contactName);
        if (phone != null) {
            user.setPhone(phone);
        }
        userRepository.save(user);

        account.setContactName(contactName);
        account.setPhone(phone);
        account.setEmail(email);
        customerAccountRepository.save(account);

        if (request.companyName() != null || request.companyAddress() != null) {
            Customer customer = customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId())
                    .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng: " + account.getCustomerId()));
            boolean customerChanged = false;

            if (request.companyName() != null) {
                String trimmedCompany = request.companyName().strip();
                if (!trimmedCompany.isEmpty()) {
                    customer.setCustomerName(trimmedCompany);
                    customer.setType(CustomerType.COMPANY);
                } else if (!contactName.isEmpty()) {
                    customer.setCustomerName(contactName);
                    customer.setType(CustomerType.INDIVIDUAL);
                }
                customerChanged = true;
            }

            if (request.companyAddress() != null) {
                String trimmedAddress = request.companyAddress().strip();
                customer.setAddress(trimmedAddress.isEmpty() ? null : trimmedAddress);
                customerChanged = true;
            }

            if (customerChanged) {
                customerRepository.save(customer);
            }
        }

        return getAccountProfile(userId);
    }

    @Transactional
    public CustomerAccountProfileResponse updateAvatar(UUID userId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException("Tệp tải lên không được để trống", 400);
        }

        CustomerAccount account = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết với hồ sơ khách hàng nào hoặc đã bị khóa", 403));

        UserEntity user = userRepository.findByIdAndIsDeletedFalse(userId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy thông tin tài khoản: " + userId));

        String previousAvatarUrl = user.getAvatarUrl();
        RepairMediaStorageService.StoredMedia stored = repairMediaStorageService.store(file, RepairMediaType.IMAGE);
        user.setAvatarUrl(stored.publicUrl());
        userRepository.save(user);
        if (mediaLifecycleService != null) {
            if (previousAvatarUrl != null && !previousAvatarUrl.isBlank() && !previousAvatarUrl.equals(stored.publicUrl())) {
                mediaLifecycleService.releaseReferenceByUrl(
                        previousAvatarUrl,
                        com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType.USER_AVATAR,
                        user.getId().toString()
                );
            }
            mediaLifecycleService.attachReferenceByUrl(
                    stored.publicUrl(),
                    com.suachuabientan.system_internal.modules.mediacleanup.enums.MediaReferenceType.USER_AVATAR,
                    user.getId().toString(),
                    null
            );
        }

        return getAccountProfile(userId);
    }

    @Transactional(readOnly = true)
    public UUID getCurrentCustomerId(UUID userId) {
        CustomerAccount account = customerAccountRepository.findByUserIdAndActiveTrueAndIsDeletedFalse(userId)
                .orElseThrow(() -> new BusinessException("Tài khoản chưa được liên kết với hồ sơ khách hàng nào hoặc đã bị khóa", 403));
        customerRepository.findByIdAndIsDeletedFalse(account.getCustomerId()).ifPresent(customer -> {
            if (!customer.isActive()) {
                throw new BusinessException("Hồ sơ khách hàng đang tạm khóa", 403);
            }
        });
        return account.getCustomerId();
    }

    @Transactional(readOnly = true)
    public CustomerResponse getMyProfile(UUID userId) {
        UUID customerId = getCurrentCustomerId(userId);
        Customer customer = customerRepository.findByIdAndIsDeletedFalse(customerId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy hồ sơ khách hàng: " + customerId));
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

    @Transactional(readOnly = true)
    public List<CustomerWarrantyDeviceResponse> getMyActiveWarranties(UUID userId) {
        UUID customerId = getCurrentCustomerId(userId);
        List<RepairOrder> orders = repairOrderRepository.findByCustomerIdAndIsDeletedFalseOrderByReceivedAtDesc(customerId);
        if (orders == null || orders.isEmpty()) {
            return List.of();
        }

        List<RepairOrder> eligibleOrders = orders.stream()
                .filter(o -> o.getStatus() != RepairStatus.CANCELLED && o.getStatus() != RepairStatus.RETURNED)
                .toList();
        if (eligibleOrders.isEmpty()) {
            return List.of();
        }

        List<UUID> orderIds = eligibleOrders.stream().map(RepairOrder::getId).toList();
        Map<UUID, List<RepairDevice>> devicesByOrder = new java.util.HashMap<>();
        List<RepairDevice> allDevices = repairDeviceRepository.findByOrderIdIn(orderIds);
        if (allDevices != null) {
            for (RepairDevice d : allDevices) {
                if (d.getOrder() != null && d.getOrder().getId() != null) {
                    devicesByOrder.computeIfAbsent(d.getOrder().getId(), k -> new java.util.ArrayList<>()).add(d);
                }
            }
        }

        Map<UUID, RepairOrderConfirmation> confirmationByOrder = new java.util.HashMap<>();
        if (confirmationRepository != null) {
            for (RepairOrderConfirmation c : confirmationRepository.findByOrderIdInAndIsDeletedFalse(orderIds)) {
                confirmationByOrder.putIfAbsent(c.getOrderId(), c);
            }
        }

        Map<UUID, RepairQuotationItem> approvedQuotationByOrder = new java.util.HashMap<>();
        if (quotationItemRepository != null) {
            for (RepairQuotationItem item : quotationItemRepository.findByRepairOrderIdInWithQuotation(orderIds)) {
                if (item.getDecision() == QuotationItemDecision.APPROVED) {
                    approvedQuotationByOrder.putIfAbsent(item.getRepairOrderId(), item);
                }
            }
        }

        java.time.ZoneId vnZone = java.time.ZoneId.of("Asia/Ho_Chi_Minh");
        java.time.LocalDate today = java.time.LocalDate.now(vnZone);
        List<CustomerWarrantyDeviceResponse> activeItems = new java.util.ArrayList<>();

        for (RepairOrder order : eligibleOrders) {
            List<RepairDevice> orderDevices = devicesByOrder.getOrDefault(order.getId(), List.of());
            RepairOrderConfirmation confirmation = confirmationByOrder.get(order.getId());
            RepairQuotationItem quotationItem = approvedQuotationByOrder.get(order.getId());

            Instant startInstant = order.getDeliveredAt() != null
                    ? order.getDeliveredAt()
                    : (order.getCompletedAt() != null ? order.getCompletedAt() : order.getReceivedAt());
            java.time.LocalDate startDate = startInstant != null
                    ? startInstant.atZone(vnZone).toLocalDate()
                    : today;

            Integer packageMonths = resolveWarrantyMonths(quotationItem, confirmation);
            String packageLabel = resolveWarrantyPackageLabel(quotationItem, packageMonths);
            boolean orderFinished = order.getStatus() == RepairStatus.COMPLETED || order.getStatus() == RepairStatus.DELIVERED;

            if (!orderDevices.isEmpty()) {
                for (RepairDevice dev : orderDevices) {
                    RepairStatus devStatus = dev.getStatus() != null ? dev.getStatus() : order.getStatus();
                    if (devStatus == RepairStatus.CANCELLED || devStatus == RepairStatus.RETURNED) {
                        continue;
                    }
                    CustomerWarrantyDeviceResponse item = buildActiveWarrantyItem(
                            dev.getId(),
                            order,
                            dev.getDeviceName(),
                            dev.getDeviceType(),
                            dev.getSerialNumber(),
                            dev.getDescription(),
                            devStatus,
                            Boolean.TRUE.equals(dev.getUnderWarranty()) || Boolean.TRUE.equals(order.getUnderWarranty()),
                            dev.getWarrantyExpiry(),
                            orderFinished || devStatus == RepairStatus.COMPLETED || devStatus == RepairStatus.DELIVERED,
                            startDate,
                            packageMonths,
                            packageLabel,
                            today
                    );
                    if (item != null) {
                        activeItems.add(item);
                    }
                }
            } else if (order.getDeviceName() != null && !order.getDeviceName().isBlank()) {
                CustomerWarrantyDeviceResponse item = buildActiveWarrantyItem(
                        order.getId(),
                        order,
                        order.getDeviceName(),
                        order.getDeviceType(),
                        order.getSerialNumber(),
                        order.getDescription(),
                        order.getStatus(),
                        Boolean.TRUE.equals(order.getUnderWarranty()),
                        null,
                        orderFinished,
                        startDate,
                        packageMonths,
                        packageLabel,
                        today
                );
                if (item != null) {
                    activeItems.add(item);
                }
            }
        }

        activeItems.sort(java.util.Comparator
                .comparing(CustomerWarrantyDeviceResponse::warrantyExpiry,
                        java.util.Comparator.nullsLast(java.util.Comparator.naturalOrder()))
                .thenComparing(CustomerWarrantyDeviceResponse::receivedAt,
                        java.util.Comparator.nullsLast(java.util.Comparator.reverseOrder())));

        return activeItems;
    }

    private CustomerWarrantyDeviceResponse buildActiveWarrantyItem(
            UUID deviceId,
            RepairOrder order,
            String deviceName,
            String deviceType,
            String serialNumber,
            String description,
            RepairStatus status,
            boolean flaggedUnderWarranty,
            java.time.LocalDate explicitExpiry,
            boolean isFinished,
            java.time.LocalDate startDate,
            Integer packageMonths,
            String packageLabel,
            java.time.LocalDate today
    ) {
        java.time.LocalDate effectiveExpiry = explicitExpiry;
        Integer effectiveMonths = packageMonths;

        if (effectiveExpiry != null) {
            if (today.isAfter(effectiveExpiry)) {
                return null;
            }
        } else if (isFinished) {
            int months = (effectiveMonths != null && effectiveMonths > 0)
                    ? effectiveMonths
                    : (flaggedUnderWarranty ? 6 : 0);
            if (months <= 0) {
                return null;
            }
            effectiveMonths = months;
            effectiveExpiry = startDate.plusMonths(months);
            if (today.isAfter(effectiveExpiry)) {
                return null;
            }
        } else {
            return null;
        }

        Long daysRemaining = effectiveExpiry != null
                ? java.time.temporal.ChronoUnit.DAYS.between(today, effectiveExpiry)
                : null;

        String resolvedName = (deviceName != null && !deviceName.isBlank())
                ? deviceName.trim()
                : CustomerOrderResponse.buildOrderTitle(order.getDeviceName(), order.getDeviceType(), order.getDescription());
        String resolvedPackageLabel = packageLabel;
        if ((resolvedPackageLabel == null || resolvedPackageLabel.isBlank()) && effectiveMonths != null && effectiveMonths > 0) {
            resolvedPackageLabel = effectiveMonths == 12 ? "Bảo hành 12 tháng" : ("Bảo hành " + effectiveMonths + " tháng");
        }
        String statusLabel = CustomerOrderResponse.getFriendlyStatusLabel(status);
        String warrantyCode = order.getOrderCode() != null && !order.getOrderCode().isBlank()
                ? "BH-" + order.getOrderCode()
                : "BH-" + order.getId().toString().substring(0, 8).toUpperCase();

        return new CustomerWarrantyDeviceResponse(
                deviceId,
                order.getId(),
                order.getOrderCode(),
                warrantyCode,
                resolvedName,
                deviceType,
                serialNumber,
                description,
                status,
                statusLabel,
                startDate,
                effectiveExpiry,
                daysRemaining,
                effectiveMonths,
                resolvedPackageLabel,
                order.getDeliveredAt(),
                order.getCompletedAt(),
                order.getReceivedAt()
        );
    }

    private Integer resolveWarrantyMonths(RepairQuotationItem quotationItem, RepairOrderConfirmation confirmation) {
        if (quotationItem != null) {
            String code = quotationItem.getSelectedWarrantyCode();
            String optionsJson = quotationItem.getWarrantyOptionsJson();
            if (code != null && !code.isBlank() && optionsJson != null && !optionsJson.isBlank()) {
                try {
                    com.fasterxml.jackson.databind.JsonNode root = new com.fasterxml.jackson.databind.ObjectMapper().readTree(optionsJson);
                    if (root != null && root.isArray()) {
                        for (com.fasterxml.jackson.databind.JsonNode node : root) {
                            if (code.equalsIgnoreCase(node.path("code").asText(""))) {
                                int m = node.path("months").asInt(-1);
                                if (m >= 0) {
                                    return m;
                                }
                            }
                        }
                    }
                } catch (Exception ignored) {
                }
            }
            Integer parsedFromCode = extractMonthsFromText(code);
            if (parsedFromCode != null) {
                return parsedFromCode;
            }
            Integer parsedFromLabel = extractMonthsFromText(quotationItem.getSelectedWarrantyLabel());
            if (parsedFromLabel != null) {
                return parsedFromLabel;
            }
        }
        if (confirmation != null && confirmation.getWarrantyMonths() != null && confirmation.getWarrantyMonths() > 0) {
            return confirmation.getWarrantyMonths();
        }
        return null;
    }

    private Integer extractMonthsFromText(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        String normalized = text.trim();
        java.util.regex.Matcher monthMatcher = java.util.regex.Pattern
                .compile("(?:^|[^0-9])(\\d{1,3})\\s*(?:m\\b|tháng|thang)", java.util.regex.Pattern.CASE_INSENSITIVE | java.util.regex.Pattern.UNICODE_CASE)
                .matcher(normalized);
        if (monthMatcher.find()) {
            return Integer.parseInt(monthMatcher.group(1));
        }
        java.util.regex.Matcher yearMatcher = java.util.regex.Pattern
                .compile("(?:^|[^0-9])(\\d{1,2})\\s*(?:y\\b|year|năm|nam)", java.util.regex.Pattern.CASE_INSENSITIVE | java.util.regex.Pattern.UNICODE_CASE)
                .matcher(normalized);
        if (yearMatcher.find()) {
            return Integer.parseInt(yearMatcher.group(1)) * 12;
        }
        return null;
    }

    private String resolveWarrantyPackageLabel(RepairQuotationItem quotationItem, Integer months) {
        if (quotationItem != null && quotationItem.getSelectedWarrantyLabel() != null
                && !quotationItem.getSelectedWarrantyLabel().isBlank()) {
            return quotationItem.getSelectedWarrantyLabel().trim();
        }
        if (months != null && months > 0) {
            return months == 12 ? "Bảo hành 12 tháng" : ("Bảo hành " + months + " tháng");
        }
        return null;
    }

    @Transactional(readOnly = true)
    public Page<CustomerOrderResponse> getMyOrders(UUID userId, String keyword, RepairStatus status, Pageable pageable) {
        UUID customerId = getCurrentCustomerId(userId);
        String statusStr = status != null ? status.name() : null;
        Page<RepairOrder> page = repairOrderRepository.searchOrders(keyword, statusStr, null, null, customerId.toString(), false, pageable);
        List<UUID> orderIds = page.getContent().stream().map(RepairOrder::getId).toList();
        Map<UUID, OrderConfirmationMeta> metaMap = resolveConfirmationMetaBatch(orderIds);
        return page.map(order -> toOrderSummary(order, metaMap.get(order.getId())));
    }

    @Transactional(readOnly = true)
    public CustomerOrderDetailResponse getMyOrderDetail(UUID userId, UUID orderId) {
        UUID customerId = getCurrentCustomerId(userId);
        RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn hàng: " + orderId));

        if (order.getCustomerId() == null || !order.getCustomerId().equals(customerId)) {
            throw new ResourceNotFoundException("Không tìm thấy đơn hàng: " + orderId);
        }

        return buildOrderDetail(order);
    }

    @Transactional(readOnly = true)
    public CustomerOrderDetailResponse trackOrder(PortalTrackRequest request) {
        String orderCode = request.orderCode().strip();
        RepairOrder order = repairOrderRepository.findByOrderCodeAndIsDeletedFalse(orderCode)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn hàng: " + orderCode));

        String queryPhoneDigits = extractDigits(request.phone());
        if (queryPhoneDigits.isEmpty() || queryPhoneDigits.length() < 4) {
            throw new BusinessException("Vui lòng nhập tối thiểu 4 số cuối của số điện thoại", 400);
        }

        boolean matched = false;
        if (order.getCustomerPhone() != null) {
            String orderPhoneDigits = extractDigits(order.getCustomerPhone());
            if (orderPhoneDigits.equals(queryPhoneDigits) || orderPhoneDigits.endsWith(queryPhoneDigits)) {
                matched = true;
            }
        }

        if (!matched && order.getCustomerId() != null) {
            Customer customer = customerRepository.findByIdAndIsDeletedFalse(order.getCustomerId()).orElse(null);
            if (customer != null && customer.getPhone() != null) {
                String customerPhoneDigits = extractDigits(customer.getPhone());
                if (customerPhoneDigits.equals(queryPhoneDigits) || customerPhoneDigits.endsWith(queryPhoneDigits)) {
                    matched = true;
                }
            }
        }

        if (!matched) {
            throw new BusinessException("Số điện thoại xác thực không khớp với thông tin đơn hàng", 400);
        }

        return buildOrderDetail(order);
    }

    @Transactional(readOnly = true)
    public PublicInverterLookupResponse lookupInverterBySerial(String rawSerial) {
        if (rawSerial == null || rawSerial.isBlank()) {
            throw new BusinessException("Vui lòng nhập hoặc quét số S/N của biến tần", 400);
        }
        String sn = rawSerial.strip();

        List<RepairOrder> matchingOrders = repairOrderRepository.findAllBySerialNumberOrOrderCode(sn);
        if (matchingOrders == null || matchingOrders.isEmpty()) {
            throw new ResourceNotFoundException("Không tìm thấy thông tin biến tần với số S/N: " + sn);
        }

        RepairOrder latest = matchingOrders.get(0);
        CustomerOrderDetailResponse latestDetail = buildOrderDetail(latest);

        List<UUID> orderIds = matchingOrders.stream().map(RepairOrder::getId).toList();
        Map<UUID, OrderConfirmationMeta> metaMap = resolveConfirmationMetaBatch(orderIds);
        List<CustomerOrderResponse> history = matchingOrders.stream()
                .map(o -> toOrderSummary(o, metaMap.get(o.getId())))
                .toList();

        String deviceName = latestDetail.deviceName();
        String deviceType = latestDetail.deviceType();
        String resolvedSerial = (latestDetail.serialNumber() != null && !latestDetail.serialNumber().isBlank())
                ? latestDetail.serialNumber()
                : sn;
        Boolean underWarranty = Boolean.TRUE.equals(latest.getUnderWarranty());
        java.time.LocalDate warrantyExpiry = null;
        String description = latestDetail.description();
        String customerName = latestDetail.customerName();

        if (latestDetail.devices() != null && !latestDetail.devices().isEmpty()) {
            CustomerDeviceResponse primaryDev = latestDetail.devices().get(0);
            if (primaryDev.deviceName() != null && !primaryDev.deviceName().isBlank()) {
                deviceName = primaryDev.deviceName();
            }
            if (primaryDev.deviceType() != null && !primaryDev.deviceType().isBlank()) {
                deviceType = primaryDev.deviceType();
            }
            if (primaryDev.serialNumber() != null && !primaryDev.serialNumber().isBlank()) {
                resolvedSerial = primaryDev.serialNumber();
            }
            if (primaryDev.underWarranty() != null) {
                underWarranty = primaryDev.underWarranty();
            }
            warrantyExpiry = primaryDev.warrantyExpiry();
            if (primaryDev.description() != null && !primaryDev.description().isBlank()) {
                description = primaryDev.description();
            }
        }

        return new PublicInverterLookupResponse(
                resolvedSerial,
                deviceName,
                deviceType,
                underWarranty,
                warrantyExpiry,
                description,
                customerName,
                latestDetail,
                history,
                history.size()
        );
    }

    @Transactional
    public CustomerUpdateResponse publishCustomerUpdate(UUID orderId, PublishCustomerUpdateRequest request, UUID publishedBy) {
        RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn hàng: " + orderId));

        String message = request.resolveMessage();
        if (message.isBlank()) {
            throw new BusinessException("Nội dung cập nhật không được để trống", 400);
        }

        RepairCustomerUpdate update = RepairCustomerUpdate.builder()
                .orderId(order.getId())
                .deviceId(request.deviceId())
                .title(request.title().strip())
                .message(message)
                .statusAtTime(order.getStatus() != null ? order.getStatus().name() : null)
                .publishedBy(publishedBy)
                .publishedAt(Instant.now())
                .build();

        RepairCustomerUpdate saved = repairCustomerUpdateRepository.save(update);
        notifyCustomerAccountsForOrder(
                order,
                NotificationType.CUSTOMER_ORDER_UPDATED,
                "Cập nhật tiến độ đơn " + order.getOrderCode(),
                request.title().strip() + ": " + (message.length() > 140 ? message.substring(0, 140) + "…" : message)
        );
        return toUpdateResponse(saved);
    }

    @Transactional
    public void changePassword(UUID userId, ChangePasswordRequest request) {
        authService.changePassword(userId, request);
        customerAccountRepository.findByUserIdAndIsDeletedFalse(userId)
                .ifPresent(account -> {
                    account.setMustChangePassword(false);
                    customerAccountRepository.save(account);
                });
    }

    @Transactional
    public CustomerMediaResponse publishCustomerMedia(UUID orderId, PublishCustomerMediaRequest request, UUID publishedBy) {
        RepairOrder order = repairOrderRepository.findByIdAndIsDeletedFalse(orderId)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy đơn hàng: " + orderId));

        RepairImage image = repairImageRepository.findById(request.mediaId())
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy tệp đính kèm: " + request.mediaId()));

        if (!image.getOrderId().equals(order.getId())) {
            throw new BusinessException("Hình ảnh không thuộc đơn hàng này", 400);
        }

        RepairCustomerMedia media = repairCustomerMediaRepository.findByOrderIdAndMediaIdAndIsDeletedFalse(order.getId(), request.mediaId())
                .orElseGet(() -> RepairCustomerMedia.builder()
                        .orderId(order.getId())
                        .mediaId(request.mediaId())
                        .publishedBy(publishedBy)
                        .publishedAt(Instant.now())
                        .build());

        media.setCaption(request.caption() != null ? request.caption().strip() : image.getCaption());
        RepairCustomerMedia saved = repairCustomerMediaRepository.save(media);

        String captionPreview = saved.getCaption() != null && !saved.getCaption().isBlank()
                ? saved.getCaption()
                : "Kỹ thuật viên vừa đăng hình ảnh kiểm tra / nghiệm thu thiết bị.";
        notifyCustomerAccountsForOrder(
                order,
                NotificationType.CUSTOMER_MEDIA_PUBLISHED,
                "Hình ảnh mới cho đơn " + order.getOrderCode(),
                captionPreview
        );

        return new CustomerMediaResponse(
                saved.getId(),
                saved.getMediaId(),
                image.getImageUrl(),
                saved.getCaption(),
                saved.getPublishedAt()
        );
    }

    @Transactional(readOnly = true)
    public List<CustomerUpdateResponse> getPublishedUpdates(UUID orderId) {
        List<CustomerUpdateResponse> published = repairCustomerUpdateRepository
                .findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId)
                .stream()
                .map(this::toUpdateResponse)
                .toList();

        List<RepairTimeline> timeline = repairTimelineRepository != null
                ? repairTimelineRepository.findByOrderIdOrderByCreatedAtDesc(orderId)
                : List.of();

        if ((timeline == null || timeline.isEmpty())) {
            return published;
        }

        Map<UUID, List<CustomerMediaResponse>> mediaByTimeline = loadTimelineCustomerMediaMap(orderId);
        Map<UUID, RepairWorkflowStep> stepById = loadWorkflowStepMap();

        boolean hasPublished = !published.isEmpty();
        List<CustomerUpdateResponse> timelineUpdates = timeline.stream()
                .filter(tl -> {
                    if (tl.getAction() == null || tl.getAction().startsWith("Xóa ")) return false;
                    // Khi đã có bản ghi publish thủ công, vẫn luôn gộp các mốc cập nhật bước quy trình / trạng thái (kèm ảnh)
                    if (hasPublished) {
                        return tl.getWorkflowStepId() != null
                                || tl.getStatusCode() != null
                                || mediaByTimeline.containsKey(tl.getId());
                    }
                    return !tl.getAction().startsWith("Upload ")
                            && !"Chỉnh sửa thông tin".equals(tl.getAction())
                            && !"Thay đổi ưu tiên".equals(tl.getAction())
                            && !"Phân công kỹ thuật viên".equals(tl.getAction())
                            && !"Gán khách hàng".equals(tl.getAction());
                })
                .map(tl -> {
                    RepairWorkflowStep step = tl.getWorkflowStepId() != null ? stepById.get(tl.getWorkflowStepId()) : null;
                    String stepName = tl.getWorkflowStepName() != null && !tl.getWorkflowStepName().isBlank()
                            ? tl.getWorkflowStepName()
                            : (step != null ? step.getName() : null);
                    String title = stepName != null ? stepName : tl.getAction();
                    String note = tl.getNote() != null && !tl.getNote().isBlank()
                            ? tl.getNote().strip()
                            : (step != null && step.getDescription() != null && !step.getDescription().isBlank()
                                    ? step.getDescription().strip()
                                    : title);
                    return new CustomerUpdateResponse(
                            tl.getId(),
                            title,
                            note,
                            tl.getStatusCode(),
                            tl.getCreatedAt(),
                            tl.getWorkflowStepId(),
                            tl.getWorkflowStepKey() != null ? tl.getWorkflowStepKey() : (step != null ? step.getStepKey() : null),
                            stepName,
                            step != null ? step.getColor() : null,
                            mediaByTimeline.getOrDefault(tl.getId(), List.of())
                    );
                })
                .toList();

        if (!hasPublished) {
            return timelineUpdates;
        }
        if (timelineUpdates.isEmpty()) {
            return published;
        }

        List<CustomerUpdateResponse> merged = new java.util.ArrayList<>(published.size() + timelineUpdates.size());
        merged.addAll(timelineUpdates);
        merged.addAll(published);
        merged.sort((a, b) -> {
            Instant ta = a.publishedAt() != null ? a.publishedAt() : Instant.EPOCH;
            Instant tb = b.publishedAt() != null ? b.publishedAt() : Instant.EPOCH;
            return tb.compareTo(ta);
        });
        return merged;
    }

    @Transactional(readOnly = true)
    public List<CustomerMediaResponse> getPublishedMedia(UUID orderId) {
        List<RepairCustomerMedia> mediaList = repairCustomerMediaRepository.findByOrderIdAndIsDeletedFalseOrderByPublishedAtDesc(orderId);
        List<RepairImage> orderImages = repairImageRepository.findByOrderIdAndIsDeletedFalseOrderByUploadedAtAsc(orderId);

        if (mediaList.isEmpty() && orderImages.isEmpty()) {
            return List.of();
        }

        java.util.Set<String> softDeletedUrls = (mediaLifecycleService != null && !orderImages.isEmpty())
                ? mediaLifecycleService.findSoftDeletedUrls(orderImages.stream().map(RepairImage::getImageUrl).toList())
                : java.util.Set.of();
        if (!softDeletedUrls.isEmpty()) {
            orderImages = orderImages.stream()
                    .filter(img -> img.getImageUrl() == null || !softDeletedUrls.contains(img.getImageUrl().trim()))
                    .toList();
        }

        Map<UUID, RepairImage> imageMap = orderImages.stream()
                .collect(Collectors.toMap(RepairImage::getId, Function.identity(), (a, b) -> a));

        Map<UUID, RepairCustomerMedia> publishedMap = mediaList.stream()
                .collect(Collectors.toMap(RepairCustomerMedia::getMediaId, Function.identity(), (a, b) -> a));

        List<CustomerMediaResponse> result = new java.util.ArrayList<>();
        // 1. Uu tien cac anh duoc cong bo rieng voi chu thich danh cho khach hang
        for (RepairCustomerMedia m : mediaList) {
            RepairImage img = imageMap.get(m.getMediaId());
            if (img != null) {
                String url = img.getImageUrl() != null ? img.getImageUrl() : "";
                result.add(new CustomerMediaResponse(
                        m.getId(),
                        m.getMediaId(),
                        url,
                        m.getCaption(),
                        m.getPublishedAt(),
                        img.getMediaType() != null ? img.getMediaType().name() : RepairMediaType.IMAGE.name(),
                        img.getTimelineId(),
                        img.getWorkflowStepId()
                ));
            }
        }

        // 2. Tu dong bo sung cac anh kiem tra cua don hang neu chua co trong danh sach tren
        for (RepairImage img : orderImages) {
            if (!publishedMap.containsKey(img.getId())) {
                String caption = img.getCaption() != null && !img.getCaption().isBlank()
                        ? img.getCaption()
                        : "Ảnh kiểm tra thiết bị";
                result.add(new CustomerMediaResponse(
                        img.getId(),
                        img.getId(),
                        img.getImageUrl(),
                        caption,
                        img.getUploadedAt() != null ? img.getUploadedAt() : Instant.now(),
                        img.getMediaType() != null ? img.getMediaType().name() : RepairMediaType.IMAGE.name(),
                        img.getTimelineId(),
                        img.getWorkflowStepId()
                ));
            }
        }

        return result;
    }

    private Map<UUID, List<CustomerMediaResponse>> loadTimelineCustomerMediaMap(UUID orderId) {
        List<RepairImage> statusImages = repairImageRepository
                .findByOrderIdAndTimelineIdIsNotNullAndIsDeletedFalseOrderByUploadedAtAsc(orderId);
        if (statusImages == null || statusImages.isEmpty()) {
            return Map.of();
        }
        java.util.Set<String> softDeletedUrls = mediaLifecycleService != null
                ? mediaLifecycleService.findSoftDeletedUrls(statusImages.stream().map(RepairImage::getImageUrl).toList())
                : java.util.Set.of();
        Map<UUID, List<CustomerMediaResponse>> result = new java.util.HashMap<>();
        for (RepairImage img : statusImages) {
            if (img.getTimelineId() == null) continue;
            if (img.getImageUrl() != null && softDeletedUrls.contains(img.getImageUrl().trim())) continue;
            result.computeIfAbsent(img.getTimelineId(), k -> new java.util.ArrayList<>())
                    .add(new CustomerMediaResponse(
                            img.getId(),
                            img.getId(),
                            img.getImageUrl(),
                            img.getCaption(),
                            img.getUploadedAt() != null ? img.getUploadedAt() : Instant.now(),
                            img.getMediaType() != null ? img.getMediaType().name() : RepairMediaType.IMAGE.name(),
                            img.getTimelineId(),
                            img.getWorkflowStepId()
                    ));
        }
        return result;
    }

    private Map<UUID, RepairWorkflowStep> loadWorkflowStepMap() {
        if (repairWorkflowService == null) {
            return Map.of();
        }
        List<RepairWorkflowStep> steps = repairWorkflowService.listAllStepEntities();
        if (steps == null || steps.isEmpty()) {
            return Map.of();
        }
        return steps.stream().collect(Collectors.toMap(RepairWorkflowStep::getId, Function.identity(), (a, b) -> a));
    }

    private CustomerOrderDetailResponse buildOrderDetail(RepairOrder order) {
        List<RepairDevice> deviceEntities = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(order.getId());
        List<CustomerDeviceResponse> devices;
        if (deviceEntities != null && !deviceEntities.isEmpty()) {
            devices = deviceEntities.stream()
                    .map(d -> {
                        String statusLbl = CustomerOrderResponse.getFriendlyStatusLabel(
                                d.getStatus() != null ? d.getStatus() : order.getStatus());
                        String techName = resolveUserFullName(d.getAssignedTo());
                        return new CustomerDeviceResponse(
                                d.getId(),
                                d.getDeviceName(),
                                d.getDeviceName(),
                                d.getDeviceType(),
                                d.getDeviceType(),
                                d.getSerialNumber(),
                                d.getDescription(),
                                d.getDescription(),
                                d.getDescription(),
                                d.getStatus() != null ? d.getStatus() : order.getStatus(),
                                statusLbl,
                                statusLbl,
                                d.getUnderWarranty(),
                                d.getWarrantyExpiry(),
                                techName
                        );
                    })
                    .toList();
        } else if (order.getDeviceName() != null && !order.getDeviceName().isBlank()) {
            String statusLbl = CustomerOrderResponse.getFriendlyStatusLabel(order.getStatus());
            devices = List.of(new CustomerDeviceResponse(
                    order.getId(),
                    order.getDeviceName(),
                    order.getDeviceName(),
                    order.getDeviceType(),
                    order.getDeviceType(),
                    order.getSerialNumber(),
                    order.getDescription(),
                    order.getDescription(),
                    order.getDescription(),
                    order.getStatus(),
                    statusLbl,
                    statusLbl,
                    order.getUnderWarranty(),
                    null,
                    resolveUserFullName(order.getAssignedTo())
            ));
        } else {
            devices = List.of();
        }

        List<CustomerUpdateResponse> updates = getPublishedUpdates(order.getId());
        List<CustomerMediaResponse> media = getPublishedMedia(order.getId());

        String primaryDeviceName = order.getDeviceName();
        String primaryDeviceType = order.getDeviceType();
        String primarySerial = order.getSerialNumber();
        if ((primaryDeviceName == null || primaryDeviceName.isBlank()) && !devices.isEmpty()) {
            primaryDeviceName = devices.get(0).deviceName();
            primaryDeviceType = devices.get(0).deviceType();
            primarySerial = devices.get(0).serialNumber();
        }

        RepairWorkflowStep currentStep = repairWorkflowService != null
                ? repairWorkflowService.resolveStep(order.getWorkflowStepId(), order.getStatus())
                : null;
        List<RepairWorkflowStepResponse> workflowSteps = repairWorkflowService != null
                ? repairWorkflowService.listSteps(false)
                : List.of();

        String statusLabel = currentStep != null
                ? currentStep.getName()
                : CustomerOrderResponse.getFriendlyStatusLabel(order.getStatus());
        String orderTitle = CustomerOrderResponse.buildOrderTitle(primaryDeviceName, primaryDeviceType, order.getDescription());

        UserEntity assignedTech = resolveUser(order.getAssignedTo());
        if (assignedTech == null && order.getAssignees() != null && !order.getAssignees().isEmpty()) {
            assignedTech = resolveUser(order.getAssignees().iterator().next());
        }
        UserEntity receiver = resolveUser(order.getReceivedBy());
        OrderConfirmationMeta meta = resolveConfirmationMetaBatch(List.of(order.getId())).get(order.getId());

        return new CustomerOrderDetailResponse(
                order.getId(),
                order.getOrderCode(),
                orderTitle,
                primaryDeviceName,
                primaryDeviceType,
                primarySerial,
                order.getStatus(),
                statusLabel,
                statusLabel,
                order.getReceivedAt(),
                order.getReceivedAt(),
                order.getEstimatedDone(),
                order.getEstimatedDone(),
                order.getCompletedAt(),
                order.getDeliveredAt(),
                order.getCustomerName(),
                order.getDescription(),
                assignedTech != null ? assignedTech.getFullName() : null,
                assignedTech != null ? assignedTech.getEmployeeCode() : null,
                receiver != null ? receiver.getFullName() : null,
                devices,
                updates,
                media,
                meta != null ? meta.confirmationStatus() : null,
                meta != null ? meta.quotationId() : null,
                meta != null ? meta.quoteCode() : null,
                currentStep != null ? currentStep.getId() : order.getWorkflowStepId(),
                currentStep != null ? currentStep.getStepKey() : null,
                currentStep != null ? currentStep.getName() : statusLabel,
                currentStep != null ? currentStep.getColor() : null,
                currentStep != null && currentStep.getStepType() != null ? currentStep.getStepType().name() : null,
                workflowSteps
        );
    }

    private CustomerOrderResponse toOrderSummary(RepairOrder order, OrderConfirmationMeta meta) {
        List<RepairDevice> devices = repairDeviceRepository.findByOrderIdOrderByCreatedAtAsc(order.getId());
        String deviceName = order.getDeviceName();
        String deviceType = order.getDeviceType();
        String serialNumber = order.getSerialNumber();
        String description = order.getDescription();

        if (devices != null && !devices.isEmpty()) {
            RepairDevice first = devices.get(0);
            if (deviceName == null || deviceName.isBlank()) {
                deviceName = first.getDeviceName();
            }
            if (deviceType == null || deviceType.isBlank()) {
                deviceType = first.getDeviceType();
            }
            if (serialNumber == null || serialNumber.isBlank()) {
                serialNumber = first.getSerialNumber();
            }
            if (description == null || description.isBlank()) {
                description = first.getDescription();
            }
        }

        int count = (devices != null && !devices.isEmpty()) ? devices.size() : 1;
        RepairWorkflowStep currentStep = repairWorkflowService != null
                ? repairWorkflowService.resolveStep(order.getWorkflowStepId(), order.getStatus())
                : null;
        String statusLabel = currentStep != null
                ? currentStep.getName()
                : CustomerOrderResponse.getFriendlyStatusLabel(order.getStatus());
        String orderTitle = CustomerOrderResponse.buildOrderTitle(deviceName, deviceType, description);

        return new CustomerOrderResponse(
                order.getId(),
                order.getOrderCode(),
                orderTitle,
                deviceName,
                deviceType,
                serialNumber,
                description,
                order.getStatus(),
                statusLabel,
                statusLabel,
                order.getReceivedAt(),
                order.getReceivedAt(),
                order.getEstimatedDone(),
                order.getEstimatedDone(),
                order.getCompletedAt(),
                order.getDeliveredAt(),
                count,
                count,
                meta != null ? meta.confirmationStatus() : null,
                meta != null ? meta.quotationId() : null,
                meta != null ? meta.quoteCode() : null,
                currentStep != null ? currentStep.getId() : order.getWorkflowStepId(),
                currentStep != null ? currentStep.getStepKey() : null,
                currentStep != null ? currentStep.getName() : statusLabel,
                currentStep != null ? currentStep.getColor() : null,
                currentStep != null && currentStep.getStepType() != null ? currentStep.getStepType().name() : null
        );
    }

    private record OrderConfirmationMeta(String confirmationStatus, UUID quotationId, String quoteCode) {}

    private Map<UUID, OrderConfirmationMeta> resolveConfirmationMetaBatch(List<UUID> orderIds) {
        if (orderIds == null || orderIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, String> legacyConfirmMap = new java.util.HashMap<>();
        if (confirmationRepository != null) {
            for (RepairOrderConfirmation c : confirmationRepository.findByOrderIdInAndIsDeletedFalse(orderIds)) {
                if (c.getConfirmationStatus() != null) {
                    legacyConfirmMap.put(c.getOrderId(), c.getConfirmationStatus());
                }
            }
        }

        Map<UUID, RepairQuotationItem> latestQuotationItemMap = new java.util.HashMap<>();
        if (quotationItemRepository != null) {
            for (RepairQuotationItem item : quotationItemRepository.findByRepairOrderIdInWithQuotation(orderIds)) {
                QuotationStatus qStatus = item.getQuotation() != null ? item.getQuotation().getStatus() : null;
                if (qStatus != null
                        && qStatus != QuotationStatus.DRAFT
                        && qStatus != QuotationStatus.PENDING_APPROVAL
                        && qStatus != QuotationStatus.CANCELLED) {
                    latestQuotationItemMap.putIfAbsent(item.getRepairOrderId(), item);
                }
            }
        }

        Map<UUID, OrderConfirmationMeta> result = new java.util.HashMap<>();
        for (UUID oid : orderIds) {
            RepairQuotationItem qItem = latestQuotationItemMap.get(oid);
            String legacyStatus = legacyConfirmMap.get(oid);
            if (qItem != null) {
                String derivedStatus;
                if ("PAYMENT_SUBMITTED".equalsIgnoreCase(legacyStatus)) {
                    derivedStatus = "PAYMENT_SUBMITTED";
                } else if (qItem.getDecision() == QuotationItemDecision.APPROVED) {
                    derivedStatus = "APPROVED";
                } else if (qItem.getDecision() == QuotationItemDecision.REJECTED) {
                    derivedStatus = "REJECTED";
                } else {
                    derivedStatus = "PENDING_CUSTOMER";
                }
                result.put(oid, new OrderConfirmationMeta(
                        derivedStatus,
                        qItem.getQuotation().getId(),
                        qItem.getQuotation().getQuoteCode()
                ));
            } else if (legacyStatus != null) {
                result.put(oid, new OrderConfirmationMeta(legacyStatus, null, null));
            }
        }
        return result;
    }

    private void notifyCustomerAccountsForOrder(RepairOrder order, NotificationType type, String title, String body) {
        if (notificationService == null || order.getCustomerId() == null) {
            return;
        }
        try {
            List<CustomerAccount> accounts = customerAccountRepository
                    .findByCustomerIdAndIsDeletedFalseOrderByCreatedAtDesc(order.getCustomerId());
            for (CustomerAccount acc : accounts) {
                if (acc.isActive()) {
                    notificationService.sendToUser(
                            acc.getUserId(),
                            type,
                            title,
                            body,
                            "REPAIR_ORDER",
                            order.getId().toString(),
                            true
                    );
                }
            }
        } catch (Exception ex) {
            log.warn("Không thể gửi thông báo tiến độ đơn {} cho khách hàng: {}", order.getOrderCode(), ex.getMessage());
        }
    }

    private UserEntity resolveUser(UUID userId) {
        if (userId == null || userRepository == null) return null;
        return userRepository.findByIdAndIsDeletedFalse(userId).orElse(null);
    }

    private String resolveUserFullName(UUID userId) {
        UserEntity u = resolveUser(userId);
        return u != null ? u.getFullName() : null;
    }

    private CustomerUpdateResponse toUpdateResponse(RepairCustomerUpdate u) {
        return new CustomerUpdateResponse(
                u.getId(),
                u.getTitle(),
                u.getMessage(),
                u.getStatusAtTime(),
                u.getPublishedAt()
        );
    }

    private String extractDigits(String input) {
        if (input == null) return "";
        return input.replaceAll("[^0-9]", "");
    }
}
