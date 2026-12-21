package com.suachuabientan.system_internal.modules.warehouse.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.common.util.QrCodeGenerator;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.customer.entity.Customer;
import com.suachuabientan.system_internal.modules.customer.repository.CustomerRepository;
import com.suachuabientan.system_internal.modules.repair.entity.RepairOrder;
import com.suachuabientan.system_internal.modules.repair.repository.RepairOrderRepository;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.CreateInverterRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.InverterCheckoutRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.InverterReturnRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.request.UpdateInverterRequest;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterBatchCreateResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterCheckoutResponse;
import com.suachuabientan.system_internal.modules.warehouse.dto.response.InverterItemResponse;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterCheckout;
import com.suachuabientan.system_internal.modules.warehouse.entity.InverterItem;
import com.suachuabientan.system_internal.modules.warehouse.entity.StockMovement;
import com.suachuabientan.system_internal.modules.warehouse.entity.StoreLocation;
import com.suachuabientan.system_internal.modules.warehouse.enums.CheckoutStatus;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterCondition;
import com.suachuabientan.system_internal.modules.warehouse.enums.InverterStatus;
import com.suachuabientan.system_internal.modules.warehouse.enums.StockMovementType;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterCheckoutRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.InverterItemRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.StockMovementRepository;
import com.suachuabientan.system_internal.modules.warehouse.repository.StoreLocationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.*;

@Slf4j
@Service
@RequiredArgsConstructor
public class InverterService {

    private static final ZoneId VN_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private final InverterItemRepository inverterItemRepository;
    private final InverterCheckoutRepository inverterCheckoutRepository;
    private final StoreLocationRepository storeLocationRepository;
    private final StockMovementRepository stockMovementRepository;
    private final UserRepository userRepository;
    private final CustomerRepository customerRepository;
    private final RepairOrderRepository repairOrderRepository;
    private final QrCodeGenerator qrCodeGenerator;

    @Transactional
    public InverterBatchCreateResponse create(CreateInverterRequest request, UUID createdByUserId) {
        int qty = request.quantity() != null ? request.quantity() : 1;
        if (qty < 1 || qty > 100) {
            throw new BusinessException("Số lượng biến tần tạo mỗi lần phải từ 1 đến 100");
        }

        List<String> normalizedSerials = resolveBatchSerialNumbers(request, qty);
        UUID resolvedLocationId = resolveLocationId(request.currentLocationId(), request.location(), createdByUserId);
        StoreLocation resolvedLocation = resolvedLocationId != null
                ? storeLocationRepository.findByIdAndIsDeletedFalse(resolvedLocationId).orElse(null)
                : null;
        String displayLocation = resolvedLocation != null
                ? resolvedLocation.getCode()
                : trimToNull(request.location());

        InverterCondition condition = request.conditionStatus() != null
                ? request.conditionStatus()
                : InverterCondition.LIKENEW;

        // Ánh xạ thông tin đơn hàng, khách hàng, ngày nhận nếu liên kết đơn sửa chữa
        RepairOrder linkedOrder = resolveLinkedOrder(request.sourceRepairOrderId(), request.sourceOrderCode());
        UUID sourceOrderId = request.sourceRepairOrderId() != null
                ? request.sourceRepairOrderId()
                : (linkedOrder != null ? linkedOrder.getId() : null);
        String sourceOrderCode = firstNonBlank(request.sourceOrderCode(), linkedOrder != null ? linkedOrder.getOrderCode() : null);
        UUID customerId = request.customerId() != null
                ? request.customerId()
                : (linkedOrder != null ? linkedOrder.getCustomerId() : null);
        Customer linkedCustomer = resolveLinkedCustomer(customerId, request.customerId() != null);
        String customerName = firstNonBlank(
                linkedCustomer != null ? linkedCustomer.getCustomerName() : null,
                request.customerName(),
                linkedOrder != null ? linkedOrder.getCustomerName() : null
        );
        String customerPhone = firstNonBlank(
                linkedCustomer != null ? linkedCustomer.getPhone() : null,
                request.customerPhone(),
                linkedOrder != null ? linkedOrder.getCustomerPhone() : null
        );
        LocalDate receivedDate = request.receivedDate() != null
                ? request.receivedDate()
                : (linkedOrder != null && linkedOrder.getCreatedAt() != null
                        ? linkedOrder.getCreatedAt().atZone(VN_ZONE).toLocalDate()
                        : LocalDate.now());

        Set<String> generatedCodesInBatch = new HashSet<>();
        List<InverterItemResponse> createdResponses = new ArrayList<>(qty);
        String cleanName = trimToNull(request.name());
        String cleanBrand = trimToNull(request.brand());

        for (int i = 0; i < qty; i++) {
            String serial = normalizedSerials.get(i);
            String qrCode = resolveQrCodeForUnit(serial, generatedCodesInBatch);
            String resolvedName = cleanName != null
                    ? cleanName
                    : (cleanBrand != null ? "Biến tần " + cleanBrand + " (" + serial + ")" : "Biến tần " + serial);

            InverterItem item = InverterItem.builder()
                    .qrCode(qrCode)
                    .name(resolvedName)
                    .brand(cleanBrand)
                    .model(trimToNull(request.model()))
                    .powerRating(trimToNull(request.powerRating()))
                    .voltageSpec(trimToNull(request.voltageSpec()))
                    .serialNumber(serial)
                    .conditionStatus(condition)
                    .status(InverterStatus.AVAILABLE)
                    .location(displayLocation)
                    .currentLocationId(resolvedLocationId)
                    .sourceRepairOrderId(sourceOrderId)
                    .sourceOrderCode(sourceOrderCode)
                    .customerId(customerId)
                    .customerName(customerName)
                    .customerPhone(customerPhone)
                    .receivedDate(receivedDate)
                    .description(trimToNull(request.description()))
                    .note(trimToNull(request.note()))
                    .build();
            item.setCreatedBy(createdByUserId);
            item.setUpdatedBy(createdByUserId);

            InverterItem saved = inverterItemRepository.save(item);
            saveInverterMovement(
                    saved,
                    StockMovementType.IMPORT,
                    null,
                    resolvedLocationId,
                    "INVERTER_CREATE",
                    saved.getId(),
                    "Nhập kho biến tần (" + saved.getQrCode() + ")"
            );
            createdResponses.add(toResponse(saved, resolvedLocation));
        }

        log.info("Đã tạo {} biến tần mới trong kho (name={}) bởi user={}", qty, request.name(), createdByUserId);
        return new InverterBatchCreateResponse(createdResponses.size(), createdResponses);
    }

    @Transactional
    public InverterItem createFromApprovedTransfer(
            UUID sourceRepairOrderId,
            String sourceOrderCode,
            UUID customerId,
            String customerName,
            String customerPhone,
            LocalDate receivedDate,
            String name,
            String brand,
            String model,
            String powerRating,
            String voltageSpec,
            String serialNumber,
            InverterCondition conditionStatus,
            String targetLocation,
            UUID targetLocationId,
            String description,
            String note,
            UUID approvedByUserId
    ) {
        String cleanSerial = trimToNull(serialNumber);
        if (cleanSerial == null) {
            throw new BusinessException("Số Serial (S/N) biến tần không được để trống khi chuyển vào Kho Biến Tần");
        }
        if (inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse(cleanSerial)) {
            throw new BusinessException("Biến tần có số Serial '" + cleanSerial + "' đã tồn tại trong Kho Biến Tần", 409);
        }

        UUID resolvedLocId = resolveLocationId(
                targetLocationId != null ? targetLocationId.toString() : null,
                targetLocation,
                approvedByUserId
        );
        StoreLocation loc = resolvedLocId != null
                ? storeLocationRepository.findByIdAndIsDeletedFalse(resolvedLocId).orElse(null)
                : null;
        String displayLoc = loc != null ? loc.getCode() : trimToNull(targetLocation);

        String qrCode = resolveQrCodeForUnit(cleanSerial, new HashSet<>());
        String resolvedName = StringUtils.hasText(name) ? name.trim() : "Biến tần " + cleanSerial;

        InverterItem item = InverterItem.builder()
                .qrCode(qrCode)
                .name(resolvedName)
                .brand(trimToNull(brand))
                .model(trimToNull(model))
                .powerRating(trimToNull(powerRating))
                .voltageSpec(trimToNull(voltageSpec))
                .serialNumber(cleanSerial)
                .conditionStatus(conditionStatus != null ? conditionStatus : InverterCondition.REPAIRED)
                .status(InverterStatus.AVAILABLE)
                .location(displayLoc)
                .currentLocationId(resolvedLocId)
                .sourceRepairOrderId(sourceRepairOrderId)
                .sourceOrderCode(trimToNull(sourceOrderCode))
                .customerId(customerId)
                .customerName(trimToNull(customerName))
                .customerPhone(trimToNull(customerPhone))
                .receivedDate(receivedDate != null ? receivedDate : LocalDate.now())
                .description(trimToNull(description))
                .note(trimToNull(note))
                .build();
        item.setCreatedBy(approvedByUserId);
        item.setUpdatedBy(approvedByUserId);

        InverterItem saved = inverterItemRepository.save(item);
        saveInverterMovement(
                saved,
                StockMovementType.IMPORT,
                null,
                resolvedLocId,
                "INVERTER_TRANSFER_APPROVED",
                sourceRepairOrderId,
                "Chuyển biến tần từ đơn " + sourceOrderCode + " vào kho (" + saved.getQrCode() + ")"
        );
        log.info("Đã nhập kho biến tần từ đơn sửa chữa: orderCode={}, inverterId={}, qr={}",
                sourceOrderCode, saved.getId(), saved.getQrCode());
        return saved;
    }

    @Transactional(readOnly = true)
    public Page<InverterItemResponse> getAll(
            String keyword,
            InverterStatus status,
            InverterCondition conditionStatus,
            String brand,
            String location,
            Pageable pageable
    ) {
        String statusStr = status != null ? status.name() : null;
        String condStr = conditionStatus != null ? conditionStatus.name() : null;
        return inverterItemRepository
                .searchInverters(keyword, statusStr, condStr, brand, location, pageable)
                .map(this::toResponse);
    }

    @Transactional(readOnly = true)
    public InverterItemResponse getById(UUID id) {
        return toResponse(findInverterById(id));
    }

    @Transactional(readOnly = true)
    public InverterItemResponse scanQr(String codeOrQr) {
        if (!StringUtils.hasText(codeOrQr)) {
            throw new BusinessException("Mã QR biến tần không được để trống");
        }
        String cleanCode = codeOrQr.trim();

        Optional<InverterItem> found = inverterItemRepository.findByQrCodeIgnoreCaseAndIsDeletedFalse(cleanCode);
        if (found.isEmpty()) {
            found = inverterItemRepository.findBySerialNumberIgnoreCaseAndIsDeletedFalse(cleanCode);
        }
        if (found.isEmpty()) {
            try {
                UUID uuid = UUID.fromString(cleanCode);
                found = inverterItemRepository.findByIdAndIsDeletedFalse(uuid);
            } catch (IllegalArgumentException ignored) {
                // Not UUID
            }
        }

        InverterItem item = found.orElseThrow(
                () -> new ResourceNotFoundException("Không tìm thấy biến tần với mã QR: " + cleanCode)
        );
        return toResponse(item);
    }

    @Transactional
    public InverterItemResponse update(UUID id, UpdateInverterRequest request, UUID updatedByUserId) {
        InverterItem item = findInverterById(id);

        if (request.name() != null) {
            String trimmedName = trimToNull(request.name());
            if (trimmedName != null) {
                item.setName(trimmedName);
            }
        }
        if (request.brand() != null) item.setBrand(trimToNull(request.brand()));
        if (request.model() != null) item.setModel(trimToNull(request.model()));
        if (request.powerRating() != null) item.setPowerRating(trimToNull(request.powerRating()));
        if (request.voltageSpec() != null) item.setVoltageSpec(trimToNull(request.voltageSpec()));

        if (request.serialNumber() != null) {
            String newSerial = trimToNull(request.serialNumber());
            if (newSerial == null) {
                throw new BusinessException("Số Serial (S/N) không được để trống");
            }
            if (inverterItemRepository.existsBySerialNumberIgnoreCaseAndIdNotAndIsDeletedFalse(newSerial, id)) {
                throw new BusinessException("Số serial '" + newSerial + "' đã tồn tại ở biến tần khác", 409);
            }
            String oldSerial = item.getSerialNumber();
            item.setSerialNumber(newSerial);
            if (oldSerial != null && oldSerial.equalsIgnoreCase(item.getQrCode())
                    && !newSerial.equalsIgnoreCase(oldSerial)
                    && !inverterItemRepository.existsByQrCode(newSerial)) {
                item.setQrCode(newSerial);
            }
        }

        if (request.sourceRepairOrderId() != null) item.setSourceRepairOrderId(request.sourceRepairOrderId());
        if (request.sourceOrderCode() != null) item.setSourceOrderCode(trimToNull(request.sourceOrderCode()));
        if (Boolean.TRUE.equals(request.clearCustomer())) {
            item.setCustomerId(null);
            item.setCustomerName(null);
            item.setCustomerPhone(null);
        } else if (request.customerId() != null) {
            Customer linkedCustomer = resolveLinkedCustomer(request.customerId(), true);
            item.setCustomerId(linkedCustomer.getId());
            item.setCustomerName(trimToNull(linkedCustomer.getCustomerName()));
            item.setCustomerPhone(trimToNull(linkedCustomer.getPhone()));
        } else {
            if (request.customerName() != null) item.setCustomerName(trimToNull(request.customerName()));
            if (request.customerPhone() != null) item.setCustomerPhone(trimToNull(request.customerPhone()));
        }
        if (request.conditionStatus() != null) item.setConditionStatus(request.conditionStatus());
        if (request.receivedDate() != null) item.setReceivedDate(request.receivedDate());
        if (request.description() != null) item.setDescription(trimToNull(request.description()));
        if (request.note() != null) item.setNote(trimToNull(request.note()));

        if (request.currentLocationId() != null || request.location() != null) {
            UUID prevLocId = item.getCurrentLocationId();
            UUID newLocId = resolveLocationId(request.currentLocationId(), request.location(), updatedByUserId);
            item.setCurrentLocationId(newLocId);
            if (newLocId != null) {
                StoreLocation loc = storeLocationRepository.findByIdAndIsDeletedFalse(newLocId).orElse(null);
                item.setLocation(loc != null ? loc.getCode() : trimToNull(request.location()));
            } else {
                item.setLocation(trimToNull(request.location()));
            }
            if (!Objects.equals(prevLocId, newLocId)) {
                saveInverterMovement(
                        item,
                        StockMovementType.TRANSFER,
                        prevLocId,
                        newLocId,
                        "INVERTER_MOVE",
                        item.getId(),
                        "Chuyển vị trí biến tần"
                );
            }
        }

        if (request.status() != null) {
            if (item.isCheckedOut() && request.status() != InverterStatus.CHECKED_OUT) {
                throw new BusinessException("Không thể đổi trạng thái khi biến tần đang được xuất/mượn. Vui lòng trả về kho trước.");
            }
            if (!item.isCheckedOut() && request.status() == InverterStatus.CHECKED_OUT) {
                throw new BusinessException("Vui lòng sử dụng thao tác Xuất / Mượn biến tần thay vì đổi trạng thái trực tiếp.");
            }
            item.setStatus(request.status());
        }

        item.setUpdatedBy(updatedByUserId);
        InverterItem saved = inverterItemRepository.save(item);
        return toResponse(saved);
    }

    @Transactional
    public void delete(UUID id, UUID deletedByUserId) {
        InverterItem item = findInverterById(id);
        if (item.isCheckedOut()) {
            throw new BusinessException("Không thể xóa biến tần đang được xuất/mượn");
        }
        item.softDelete(deletedByUserId);
        inverterItemRepository.save(item);
    }

    @Transactional
    public InverterCheckoutResponse checkout(UUID inverterId, InverterCheckoutRequest request, UUID userId) {
        InverterItem item = findInverterById(inverterId);

        if (item.getStatus() != InverterStatus.AVAILABLE) {
            throw new BusinessException(
                    "Biến tần không ở trạng thái sẵn sàng để xuất kho. Trạng thái hiện tại: " + item.getStatus().name()
            );
        }

        item.setStatus(InverterStatus.CHECKED_OUT);
        item.setUpdatedBy(userId);
        inverterItemRepository.save(item);

        InverterCheckout checkout = InverterCheckout.builder()
                .inverterItemId(inverterId)
                .takenBy(userId)
                .repairOrderId(request.repairOrderId())
                .takenAt(Instant.now())
                .purpose(trimToNull(request.purpose()) != null ? request.purpose().trim() : "Xuất biến tần từ kho")
                .customerOrProject(trimToNull(request.customerOrProject()))
                .notes(trimToNull(request.note()))
                .checkoutStatus(CheckoutStatus.OPEN)
                .build();
        checkout.setCreatedBy(userId);
        checkout.setUpdatedBy(userId);

        InverterCheckout savedCheckout = inverterCheckoutRepository.save(checkout);

        saveInverterMovement(
                item,
                request.repairOrderId() != null ? StockMovementType.USE_FOR_REPAIR : StockMovementType.EXPORT,
                item.getCurrentLocationId(),
                null,
                "INVERTER_CHECKOUT",
                savedCheckout.getId(),
                savedCheckout.getPurpose()
        );

        return toCheckoutResponse(savedCheckout, item);
    }

    @Transactional
    public InverterCheckoutResponse returnInverter(UUID inverterId, UUID userId, boolean isManager, InverterReturnRequest request) {
        InverterItem item = findInverterById(inverterId);

        InverterCheckout activeCheckout;
        if (request.checkoutId() != null) {
            activeCheckout = inverterCheckoutRepository.findByIdAndIsDeletedFalse(request.checkoutId())
                    .orElseThrow(() -> new BusinessException("Không tìm thấy phiếu xuất biến tần với ID: " + request.checkoutId()));
            if (!inverterId.equals(activeCheckout.getInverterItemId())) {
                throw new BusinessException("Phiếu xuất này không thuộc biến tần được chọn");
            }
            if (!activeCheckout.isActive()) {
                throw new BusinessException("Phiếu xuất này đã được trả trước đó");
            }
            if (!isManager && !userId.equals(activeCheckout.getTakenBy())) {
                throw new BusinessException("Bạn không có quyền trả phiếu xuất của người khác");
            }
        } else if (isManager) {
            activeCheckout = inverterCheckoutRepository.findActiveByInverterItemId(inverterId)
                    .orElseThrow(() -> new BusinessException("Không tìm thấy phiếu xuất đang mở cho biến tần này"));
        } else {
            activeCheckout = inverterCheckoutRepository.findActiveByInverterItemIdAndTakenBy(inverterId, userId)
                    .orElseThrow(() -> new BusinessException("Bạn không có phiếu xuất đang mở nào cho biến tần này"));
        }

        if (request.conditionStatus() != null) {
            item.setConditionStatus(request.conditionStatus());
        }
        if (request.currentLocationId() != null || StringUtils.hasText(request.location())) {
            UUID newLocId = resolveLocationId(request.currentLocationId(), request.location(), userId);
            item.setCurrentLocationId(newLocId);
            if (newLocId != null) {
                StoreLocation loc = storeLocationRepository.findByIdAndIsDeletedFalse(newLocId).orElse(null);
                item.setLocation(loc != null ? loc.getCode() : trimToNull(request.location()));
            } else {
                item.setLocation(trimToNull(request.location()));
            }
        }

        item.setStatus(InverterStatus.AVAILABLE);
        item.setUpdatedBy(userId);
        inverterItemRepository.save(item);

        activeCheckout.setReturnedAt(Instant.now());
        activeCheckout.setCheckoutStatus(CheckoutStatus.RETURNED);
        if (StringUtils.hasText(request.notes())) {
            String prev = activeCheckout.getNotes();
            activeCheckout.setNotes(StringUtils.hasText(prev)
                    ? prev + " | Trả: " + request.notes().trim()
                    : request.notes().trim());
        }
        activeCheckout.setUpdatedBy(userId);
        InverterCheckout savedCheckout = inverterCheckoutRepository.save(activeCheckout);

        saveInverterMovement(
                item,
                StockMovementType.RETURN,
                null,
                item.getCurrentLocationId(),
                "INVERTER_RETURN",
                savedCheckout.getId(),
                savedCheckout.getNotes()
        );

        return toCheckoutResponse(savedCheckout, item);
    }

    @Transactional(readOnly = true)
    public Page<InverterCheckoutResponse> getHistory(UUID inverterId, Pageable pageable) {
        InverterItem item = findInverterById(inverterId);
        return inverterCheckoutRepository
                .findByInverterItemIdAndIsDeletedFalseOrderByTakenAtDesc(inverterId, pageable)
                .map(c -> toCheckoutResponse(c, item));
    }

    public UUID resolveLocationId(String locationIdStr, String legacyLocation, UUID userId) {
        if (StringUtils.hasText(locationIdStr)) {
            String trimmed = locationIdStr.trim();
            try {
                UUID locUuid = UUID.fromString(trimmed);
                return storeLocationRepository.findByIdAndIsDeletedFalse(locUuid)
                        .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy vị trí kho: " + locUuid))
                        .getId();
            } catch (IllegalArgumentException e) {
                return findOrCreateLocationByCode(trimmed, userId);
            }
        }
        if (StringUtils.hasText(legacyLocation)) {
            return findOrCreateLocationByCode(legacyLocation.trim(), userId);
        }
        return null;
    }

    // ── Helpers ───────────────────────────────────────────────────

    private String resolveQrCodeForUnit(String serialNumber, Set<String> generatedInBatch) {
        if (StringUtils.hasText(serialNumber)) {
            String candidate = serialNumber.trim();
            if (!generatedInBatch.contains(candidate) && !inverterItemRepository.existsByQrCode(candidate)) {
                generatedInBatch.add(candidate);
                return candidate;
            }
        }
        String qrCode;
        do {
            qrCode = qrCodeGenerator.generateInverterQrCode();
        } while (generatedInBatch.contains(qrCode) || inverterItemRepository.existsByQrCode(qrCode));
        generatedInBatch.add(qrCode);
        return qrCode;
    }

    private List<String> resolveBatchSerialNumbers(CreateInverterRequest request, int qty) {
        List<String> serials = new ArrayList<>();
        if (request.serialNumbers() != null && !request.serialNumbers().isEmpty()) {
            for (String s : request.serialNumbers()) {
                String trimmed = trimToNull(s);
                if (trimmed != null) serials.add(trimmed);
            }
        } else if (StringUtils.hasText(request.serialNumber())) {
            String raw = request.serialNumber().trim();
            if (qty > 1 && (raw.contains("\n") || raw.contains(",") || raw.contains(";"))) {
                for (String token : raw.split("[\\r\\n,;]+")) {
                    String trimmed = trimToNull(token);
                    if (trimmed != null) serials.add(trimmed);
                }
            } else {
                serials.add(raw);
            }
        }

        if (serials.isEmpty()) {
            throw new BusinessException("Số Serial (S/N) không được để trống");
        }

        if (serials.size() != qty) {
            throw new BusinessException(
                    "Khi nhập " + qty + " biến tần, vui lòng nhập đúng "
                            + qty + " số Serial (S/N) riêng biệt (hiện có " + serials.size() + ")."
            );
        }

        Set<String> seenLower = new HashSet<>();
        for (String serial : serials) {
            String lower = serial.toLowerCase(Locale.ROOT);
            if (!seenLower.add(lower)) {
                throw new BusinessException("Danh sách số serial bị trùng lặp: '" + serial + "'");
            }
            if (inverterItemRepository.existsBySerialNumberIgnoreCaseAndIsDeletedFalse(serial)) {
                throw new BusinessException("Số serial '" + serial + "' đã tồn tại trong hệ thống", 409);
            }
        }

        return serials;
    }

    private UUID findOrCreateLocationByCode(String rawCode, UUID userId) {
        String code80 = rawCode.length() > 80 ? rawCode.substring(0, 80) : rawCode;
        return storeLocationRepository.findByCodeIgnoreCaseAndIsDeletedFalse(code80)
                .map(StoreLocation::getId)
                .orElseGet(() -> {
                    StoreLocation newLoc = StoreLocation.builder()
                            .code(code80)
                            .name(rawCode)
                            .qrCode(code80)
                            .description("Tự động tạo từ kho biến tần")
                            .isFull(false)
                            .onlySinglePart(false)
                            .build();
                    newLoc.setCreatedBy(userId);
                    newLoc.setUpdatedBy(userId);
                    StoreLocation saved = storeLocationRepository.save(newLoc);
                    return saved.getId();
                });
    }

    private void saveInverterMovement(
            InverterItem item,
            StockMovementType movementType,
            UUID fromLocationId,
            UUID toLocationId,
            String refType,
            UUID refId,
            String note
    ) {
        stockMovementRepository.save(StockMovement.builder()
                .inverterItemId(item.getId())
                .storageLocationId(toLocationId != null ? toLocationId : fromLocationId)
                .movementType(movementType)
                .quantity(BigDecimal.ONE)
                .fromLocationId(fromLocationId)
                .toLocationId(toLocationId)
                .refType(refType)
                .refId(refId)
                .note(note)
                .build());
    }

    private InverterItem findInverterById(UUID id) {
        return inverterItemRepository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy biến tần: " + id));
    }

    private InverterItemResponse toResponse(InverterItem item) {
        StoreLocation loc = item.getCurrentLocationId() != null
                ? storeLocationRepository.findByIdAndIsDeletedFalse(item.getCurrentLocationId()).orElse(null)
                : null;
        return toResponse(item, loc);
    }

    private InverterItemResponse toResponse(InverterItem item, StoreLocation loc) {
        InverterItemResponse.ActiveCheckoutInfo activeInfo = null;
        if (item.isCheckedOut()) {
            activeInfo = inverterCheckoutRepository.findActiveByInverterItemId(item.getId())
                    .map(c -> {
                        UserEntity holder = userRepository.findByIdAndIsDeletedFalse(c.getTakenBy()).orElse(null);
                        return new InverterItemResponse.ActiveCheckoutInfo(
                                c.getId(),
                                c.getTakenBy(),
                                holder != null ? holder.getFullName() : "Không xác định",
                                holder != null ? holder.getEmployeeCode() : null,
                                c.getTakenAt(),
                                c.getRepairOrderId(),
                                c.getPurpose(),
                                c.getCustomerOrProject(),
                                c.getNotes()
                        );
                    })
                    .orElse(null);
        }

        // Ánh xạ bổ sung từ đơn hàng nguồn nếu biến tần được chuyển từ đơn khách hàng
        String mappedOrderCode = item.getSourceOrderCode();
        UUID mappedCustomerId = item.getCustomerId();
        String mappedCustomerName = item.getCustomerName();
        String mappedCustomerPhone = item.getCustomerPhone();
        LocalDate mappedReceivedDate = item.getReceivedDate();

        if (item.getSourceRepairOrderId() != null && repairOrderRepository != null
                && (mappedOrderCode == null || mappedCustomerName == null || mappedReceivedDate == null)) {
            RepairOrder sourceOrder = repairOrderRepository
                    .findByIdAndIsDeletedFalse(item.getSourceRepairOrderId())
                    .orElse(null);
            if (sourceOrder != null) {
                if (mappedOrderCode == null) mappedOrderCode = sourceOrder.getOrderCode();
                if (mappedCustomerId == null) mappedCustomerId = sourceOrder.getCustomerId();
                if (mappedCustomerName == null) mappedCustomerName = sourceOrder.getCustomerName();
                if (mappedCustomerPhone == null) mappedCustomerPhone = sourceOrder.getCustomerPhone();
                if (mappedReceivedDate == null && sourceOrder.getCreatedAt() != null) {
                    mappedReceivedDate = sourceOrder.getCreatedAt().atZone(VN_ZONE).toLocalDate();
                }
            }
        }

        if (mappedCustomerId != null && customerRepository != null
                && (mappedCustomerName == null || mappedCustomerPhone == null)) {
            Customer linkedCustomer = customerRepository
                    .findByIdAndIsDeletedFalse(mappedCustomerId)
                    .orElse(null);
            if (linkedCustomer != null) {
                if (mappedCustomerName == null) mappedCustomerName = linkedCustomer.getCustomerName();
                if (mappedCustomerPhone == null) mappedCustomerPhone = linkedCustomer.getPhone();
            }
        }

        return new InverterItemResponse(
                item.getId(),
                item.getQrCode(),
                item.getName(),
                item.getBrand(),
                item.getModel(),
                item.getPowerRating(),
                item.getVoltageSpec(),
                item.getSerialNumber(),
                item.getConditionStatus() != null ? item.getConditionStatus().name() : InverterCondition.LIKENEW.name(),
                item.getStatus() != null ? item.getStatus().name() : InverterStatus.AVAILABLE.name(),
                loc != null ? loc.getCode() : item.getLocation(),
                item.getCurrentLocationId(),
                loc != null ? loc.getCode() : null,
                loc != null ? loc.getName() : null,
                item.getSourceRepairOrderId(),
                mappedOrderCode,
                mappedCustomerId,
                mappedCustomerName,
                mappedCustomerPhone,
                mappedReceivedDate,
                item.getDescription(),
                item.getNote(),
                item.getCreatedAt(),
                item.getUpdatedAt(),
                activeInfo
        );
    }

    private Customer resolveLinkedCustomer(UUID customerId, boolean failIfNotFound) {
        if (customerId == null || customerRepository == null) return null;
        Optional<Customer> found = customerRepository.findByIdAndIsDeletedFalse(customerId);
        if (found.isEmpty() && failIfNotFound) {
            throw new ResourceNotFoundException("Không tìm thấy khách hàng trong hệ thống: " + customerId);
        }
        return found.orElse(null);
    }

    private RepairOrder resolveLinkedOrder(UUID orderId, String orderCode) {
        if (repairOrderRepository == null) return null;
        if (orderId != null) {
            return repairOrderRepository.findByIdAndIsDeletedFalse(orderId).orElse(null);
        }
        if (StringUtils.hasText(orderCode)) {
            return repairOrderRepository.findByOrderCodeAndIsDeletedFalse(orderCode.trim()).orElse(null);
        }
        return null;
    }

    private String firstNonBlank(String... candidates) {
        for (String c : candidates) {
            if (StringUtils.hasText(c)) return c.trim();
        }
        return null;
    }

    private InverterCheckoutResponse toCheckoutResponse(InverterCheckout checkout, InverterItem item) {
        UserEntity taker = userRepository.findByIdAndIsDeletedFalse(checkout.getTakenBy()).orElse(null);
        return new InverterCheckoutResponse(
                checkout.getId(),
                item.getId(),
                item.getName(),
                item.getQrCode(),
                checkout.getTakenBy(),
                taker != null ? taker.getFullName() : "Không xác định",
                taker != null ? taker.getEmployeeCode() : null,
                checkout.getTakenAt(),
                checkout.getReturnedAt(),
                checkout.getRepairOrderId(),
                checkout.getPurpose(),
                checkout.getCustomerOrProject(),
                checkout.getNotes(),
                checkout.getCheckoutStatus() != null ? checkout.getCheckoutStatus().name() : CheckoutStatus.OPEN.name()
        );
    }

    private String trimToNull(String val) {
        return StringUtils.hasText(val) ? val.trim() : null;
    }
}
