package com.suachuabientan.system_internal.modules.servicecatalog.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.UpsertServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceCatalogItem;
import com.suachuabientan.system_internal.modules.servicecatalog.repository.ServiceCatalogRepository;
import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.net.MalformedURLException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.text.Normalizer;
import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class ServiceCatalogService {

    private static final Logger log = LoggerFactory.getLogger(ServiceCatalogService.class);
    private static final Set<String> ALLOWED_EXTENSIONS = Set.of("png", "jpg", "jpeg", "webp", "svg");

    private final ServiceCatalogRepository repository;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @Value("${app.service-catalog.upload-dir:./uploads/services}")
    private String uploadDir;

    @Transactional(readOnly = true)
    public List<ServiceCatalogItemDto> getActiveServices() {
        return repository.findAllActive().stream()
                .map(ServiceCatalogItemDto::fromEntity)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<ServiceCatalogItemDto> getAllServices() {
        return repository.findAllNonDeleted().stream()
                .map(ServiceCatalogItemDto::fromEntity)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public ServiceCatalogItemDto getServiceByIdOrCode(String idOrCode) {
        if (!StringUtils.hasText(idOrCode)) {
            throw new ResourceNotFoundException("Không tìm thấy dịch vụ");
        }
        String trimmed = idOrCode.trim();
        Optional<ServiceCatalogItem> found = Optional.empty();
        try {
            UUID uuid = UUID.fromString(trimmed);
            found = repository.findById(uuid).filter(s -> !Boolean.TRUE.equals(s.getIsDeleted()));
        } catch (IllegalArgumentException ignored) {
            // Fall through to code lookup
        }
        if (found.isEmpty()) {
            found = repository.findByCodeIgnoreCase(trimmed);
        }
        return found.map(ServiceCatalogItemDto::fromEntity)
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy dịch vụ: " + trimmed));
    }

    @Transactional
    public ServiceCatalogItemDto createService(
            UpsertServiceCatalogItemDto dto,
            MultipartFile imageFile,
            UUID currentUserId) {
        String title = dto.getTitle() != null ? dto.getTitle().trim() : "";
        if (title.isEmpty()) {
            throw new BusinessException("Tên dịch vụ không được để trống");
        }

        String code = normalizeCode(StringUtils.hasText(dto.getCode()) ? dto.getCode() : title);
        if (repository.findByCodeIgnoreCase(code).isPresent()) {
            throw new BusinessException("Mã dịch vụ đã tồn tại: " + code);
        }
        Optional<ServiceCatalogItem> existingByCode = repository.findAnyByCodeIgnoreCase(code);

        String finalImageUrl = StringUtils.hasText(dto.getImageUrl()) ? dto.getImageUrl().trim() : null;
        if (imageFile != null && !imageFile.isEmpty()) {
            finalImageUrl = saveImageFile(imageFile);
        }

        ServiceCatalogItem entity = existingByCode.orElseGet(ServiceCatalogItem::new);
        entity.setIsDeleted(false);
        entity.setDeletedAt(null);
        entity.setCode(code);
        entity.setTitle(title);
        entity.setSubtitle(trimOrNull(dto.getSubtitle()));
        entity.setDescription(trimOrNull(dto.getDescription()));
        entity.setHighlightsJson(serializeHighlights(dto.getHighlights(), dto.getHighlightsJson()));
        entity.setProcessingTime(StringUtils.hasText(dto.getProcessingTime())
                ? dto.getProcessingTime().trim()
                : "Trong 24 - 48 giờ");
        entity.setIconKey(StringUtils.hasText(dto.getIconKey()) ? dto.getIconKey().trim().toLowerCase(Locale.ROOT) : "wrench");
        entity.setImageUrl(finalImageUrl);
        entity.setPrimaryCtaLabel(StringUtils.hasText(dto.getPrimaryCtaLabel())
                ? dto.getPrimaryCtaLabel().trim()
                : "Đặt lịch ngay");
        entity.setSecondaryCtaLabel(StringUtils.hasText(dto.getSecondaryCtaLabel())
                ? dto.getSecondaryCtaLabel().trim()
                : "Liên hệ tư vấn");
        entity.setDisplayOrder(dto.getDisplayOrder() != null ? dto.getDisplayOrder() : 0);
        entity.setIsActive(dto.getIsActive() != null ? dto.getIsActive() : true);
        if (currentUserId != null) {
            if (entity.getCreatedBy() == null) {
                entity.setCreatedBy(currentUserId);
            }
            entity.setUpdatedBy(currentUserId);
        }

        ServiceCatalogItem saved = repository.save(entity);
        log.info("Đã tạo dịch vụ mới: {} (code={})", saved.getTitle(), saved.getCode());
        return ServiceCatalogItemDto.fromEntity(saved);
    }

    @Transactional
    public ServiceCatalogItemDto updateService(
            UUID id,
            UpsertServiceCatalogItemDto dto,
            MultipartFile imageFile,
            UUID currentUserId) {
        ServiceCatalogItem entity = repository.findById(id)
                .filter(s -> !Boolean.TRUE.equals(s.getIsDeleted()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy dịch vụ với ID: " + id));

        if (StringUtils.hasText(dto.getTitle())) {
            entity.setTitle(dto.getTitle().trim());
        }
        if (StringUtils.hasText(dto.getCode())) {
            String normalized = normalizeCode(dto.getCode());
            if (!normalized.equalsIgnoreCase(entity.getCode())) {
                repository.findByCodeIgnoreCase(normalized).ifPresent(existing -> {
                    if (!existing.getId().equals(id)) {
                        throw new BusinessException("Mã dịch vụ đã tồn tại: " + normalized);
                    }
                });
                entity.setCode(normalized);
            }
        }
        if (dto.getSubtitle() != null) {
            entity.setSubtitle(trimOrNull(dto.getSubtitle()));
        }
        if (dto.getDescription() != null) {
            entity.setDescription(trimOrNull(dto.getDescription()));
        }
        if (dto.getHighlights() != null || dto.getHighlightsJson() != null) {
            entity.setHighlightsJson(serializeHighlights(dto.getHighlights(), dto.getHighlightsJson()));
        }
        if (StringUtils.hasText(dto.getProcessingTime())) {
            entity.setProcessingTime(dto.getProcessingTime().trim());
        }
        if (StringUtils.hasText(dto.getIconKey())) {
            entity.setIconKey(dto.getIconKey().trim().toLowerCase(Locale.ROOT));
        }
        if (StringUtils.hasText(dto.getPrimaryCtaLabel())) {
            entity.setPrimaryCtaLabel(dto.getPrimaryCtaLabel().trim());
        }
        if (StringUtils.hasText(dto.getSecondaryCtaLabel())) {
            entity.setSecondaryCtaLabel(dto.getSecondaryCtaLabel().trim());
        }
        if (dto.getDisplayOrder() != null) {
            entity.setDisplayOrder(dto.getDisplayOrder());
        }
        if (dto.getIsActive() != null) {
            entity.setIsActive(dto.getIsActive());
        }

        if (imageFile != null && !imageFile.isEmpty()) {
            entity.setImageUrl(saveImageFile(imageFile));
        } else if (dto.getImageUrl() != null) {
            entity.setImageUrl(trimOrNull(dto.getImageUrl()));
        }

        if (currentUserId != null) {
            entity.setUpdatedBy(currentUserId);
        }

        ServiceCatalogItem saved = repository.save(entity);
        log.info("Đã cập nhật dịch vụ: {} (id={})", saved.getTitle(), saved.getId());
        return ServiceCatalogItemDto.fromEntity(saved);
    }

    @Transactional
    public ServiceCatalogItemDto toggleActive(UUID id, UUID currentUserId) {
        ServiceCatalogItem entity = repository.findById(id)
                .filter(s -> !Boolean.TRUE.equals(s.getIsDeleted()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy dịch vụ với ID: " + id));
        entity.setIsActive(!Boolean.TRUE.equals(entity.getIsActive()));
        if (currentUserId != null) {
            entity.setUpdatedBy(currentUserId);
        }
        return ServiceCatalogItemDto.fromEntity(repository.save(entity));
    }

    @Transactional
    public void deleteService(UUID id, UUID currentUserId) {
        ServiceCatalogItem entity = repository.findById(id)
                .filter(s -> !Boolean.TRUE.equals(s.getIsDeleted()))
                .orElseThrow(() -> new ResourceNotFoundException("Không tìm thấy dịch vụ với ID: " + id));
        entity.softDelete(currentUserId);
        repository.save(entity);
    }

    public Resource getImageResource(String filename) {
        if (!StringUtils.hasText(filename) || filename.contains("..") || filename.contains("/") || filename.contains("\\")) {
            throw new BusinessException("Tên tệp ảnh không hợp lệ");
        }
        try {
            Path root = Paths.get(uploadDir).toAbsolutePath().normalize();
            Path target = root.resolve(filename).normalize();
            if (!target.startsWith(root) || !Files.exists(target)) {
                throw new ResourceNotFoundException("Không tìm thấy ảnh dịch vụ: " + filename);
            }
            return new UrlResource(target.toUri());
        } catch (MalformedURLException e) {
            throw new ResourceNotFoundException("Không thể đọc ảnh dịch vụ: " + filename);
        }
    }

    private String saveImageFile(MultipartFile file) {
        String original = file.getOriginalFilename() != null ? file.getOriginalFilename() : "service.png";
        String ext = StringUtils.getFilenameExtension(original);
        String safeExt = ext != null ? ext.toLowerCase(Locale.ROOT) : "png";
        if (!ALLOWED_EXTENSIONS.contains(safeExt)) {
            throw new BusinessException("Chỉ hỗ trợ ảnh định dạng PNG, JPG, WEBP, SVG");
        }
        String storedName = "service_" + UUID.randomUUID() + "." + safeExt;
        try {
            Path root = Paths.get(uploadDir).toAbsolutePath().normalize();
            Files.createDirectories(root);
            Path target = root.resolve(storedName).normalize();
            Files.copy(file.getInputStream(), target, StandardCopyOption.REPLACE_EXISTING);
            return "/api/v1/portal/services/images/" + storedName;
        } catch (IOException e) {
            throw new BusinessException("Không thể lưu ảnh dịch vụ: " + e.getMessage());
        }
    }

    private String serializeHighlights(List<String> list, String rawJson) {
        List<String> normalized = new ArrayList<>();
        if (list != null) {
            for (String item : list) {
                if (StringUtils.hasText(item)) {
                    normalized.add(item.trim());
                }
            }
        } else if (StringUtils.hasText(rawJson)) {
            try {
                List<String> parsed = objectMapper.readValue(rawJson, new TypeReference<List<String>>() {});
                for (String item : parsed) {
                    if (StringUtils.hasText(item)) {
                        normalized.add(item.trim());
                    }
                }
            } catch (Exception e) {
                for (String line : rawJson.split("\\r?\\n")) {
                    if (StringUtils.hasText(line)) {
                        normalized.add(line.trim());
                    }
                }
            }
        }
        try {
            return objectMapper.writeValueAsString(normalized);
        } catch (Exception e) {
            return "[]";
        }
    }

    private String normalizeCode(String raw) {
        String ascii = Normalizer.normalize(raw, Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "")
                .replace('đ', 'd')
                .replace('Đ', 'd')
                .toLowerCase(Locale.ROOT)
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("(^-+|-+$)", "");
        if (ascii.isEmpty()) {
            return "service-" + UUID.randomUUID().toString().substring(0, 8);
        }
        return ascii.length() > 60 ? ascii.substring(0, 60) : ascii;
    }

    private String trimOrNull(String value) {
        if (value == null) return null;
        String t = value.trim();
        return t.isEmpty() ? null : t;
    }
}
