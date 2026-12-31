package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.customer.dto.SupportChatFaqResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpsertSupportChatFaqRequest;
import com.suachuabientan.system_internal.modules.customer.entity.SupportChatFaq;
import com.suachuabientan.system_internal.modules.customer.repository.SupportChatFaqRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class SupportChatFaqService {

    private static final Set<String> ALLOWED_CATEGORIES = Set.of(
            "GENERAL",
            "WARRANTY",
            "ORDER",
            "BILLING",
            "TECHNICAL"
    );

    private final SupportChatFaqRepository repository;

    @Transactional(readOnly = true)
    public List<SupportChatFaqResponse> getActiveFaqs() {
        return repository.findByIsDeletedFalseAndIsActiveTrueOrderByDisplayOrderAscCreatedAtAsc()
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<SupportChatFaqResponse> getAllFaqs() {
        return repository.findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc()
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional
    public SupportChatFaqResponse createFaq(UpsertSupportChatFaqRequest request, UUID adminUserId) {
        SupportChatFaq entity = SupportChatFaq.builder()
                .question(request.getQuestion().trim())
                .shortLabel(normalizeShortLabel(request.getShortLabel()))
                .answer(request.getAnswer().trim())
                .category(normalizeCategory(request.getCategory()))
                .displayOrder(request.getDisplayOrder() != null ? request.getDisplayOrder() : 0)
                .showAsQuickChip(Boolean.TRUE.equals(request.getShowAsQuickChip()))
                .isActive(request.getIsActive() == null || Boolean.TRUE.equals(request.getIsActive()))
                .build();
        entity.setCreatedBy(adminUserId);
        entity.setUpdatedBy(adminUserId);

        SupportChatFaq saved = repository.save(entity);
        log.info("Created support chat FAQ id={} by user={}", saved.getId(), adminUserId);
        return toResponse(saved);
    }

    @Transactional
    public SupportChatFaqResponse updateFaq(UUID id, UpsertSupportChatFaqRequest request, UUID adminUserId) {
        SupportChatFaq entity = repository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy câu hỏi thường gặp: " + id));

        entity.setQuestion(request.getQuestion().trim());
        entity.setShortLabel(normalizeShortLabel(request.getShortLabel()));
        entity.setAnswer(request.getAnswer().trim());
        if (request.getCategory() != null) {
            entity.setCategory(normalizeCategory(request.getCategory()));
        }
        if (request.getDisplayOrder() != null) {
            entity.setDisplayOrder(request.getDisplayOrder());
        }
        if (request.getShowAsQuickChip() != null) {
            entity.setShowAsQuickChip(request.getShowAsQuickChip());
        }
        if (request.getIsActive() != null) {
            entity.setIsActive(request.getIsActive());
        }
        entity.setUpdatedBy(adminUserId);

        SupportChatFaq saved = repository.save(entity);
        log.info("Updated support chat FAQ id={} by user={}", saved.getId(), adminUserId);
        return toResponse(saved);
    }

    @Transactional
    public void deleteFaq(UUID id, UUID adminUserId) {
        SupportChatFaq entity = repository.findByIdAndIsDeletedFalse(id)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy câu hỏi thường gặp: " + id));
        entity.softDelete(adminUserId);
        repository.save(entity);
        log.info("Soft deleted support chat FAQ id={} by user={}", id, adminUserId);
    }

    public SupportChatFaqResponse toResponse(SupportChatFaq faq) {
        return new SupportChatFaqResponse(
                faq.getId(),
                faq.getQuestion(),
                faq.getShortLabel(),
                faq.getAnswer(),
                faq.getCategory(),
                faq.getDisplayOrder(),
                faq.getShowAsQuickChip(),
                faq.getIsActive(),
                faq.getCreatedAt(),
                faq.getUpdatedAt()
        );
    }

    private String normalizeShortLabel(String raw) {
        if (!StringUtils.hasText(raw)) {
            return null;
        }
        return raw.trim();
    }

    private String normalizeCategory(String raw) {
        if (!StringUtils.hasText(raw)) {
            return "GENERAL";
        }
        String normalized = raw.trim().toUpperCase(Locale.ROOT);
        return ALLOWED_CATEGORIES.contains(normalized) ? normalized : "GENERAL";
    }
}
