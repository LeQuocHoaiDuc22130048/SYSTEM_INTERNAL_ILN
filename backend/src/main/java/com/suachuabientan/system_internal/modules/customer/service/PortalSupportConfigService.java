package com.suachuabientan.system_internal.modules.customer.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.common.exception.ResourceNotFoundException;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpdateAboutUsRequest;
import com.suachuabientan.system_internal.modules.customer.dto.UpdatePortalSupportConfigRequest;
import com.suachuabientan.system_internal.modules.customer.entity.PortalSupportConfig;
import com.suachuabientan.system_internal.modules.customer.repository.PortalSupportConfigRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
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
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class PortalSupportConfigService {

    private static final UUID DEFAULT_CONFIG_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");
    private static final Set<String> ALLOWED_IMAGE_EXTENSIONS = Set.of("png", "jpg", "jpeg", "webp", "svg");

    public static final String DEFAULT_ABOUT_SECTION_TITLE = "Giới thiệu về chúng tôi";
    public static final String DEFAULT_ABOUT_CARD_TITLE = "Inverter Like New";
    public static final String DEFAULT_ABOUT_SHEET_TITLE = "Giới thiệu về Inverter Like New";
    public static final String DEFAULT_ABOUT_DESCRIPTION =
            "Đơn vị chuyên sâu trong sửa chữa, bảo trì và bảo hành biến tần năng lượng mặt trời & công nghiệp tại Việt Nam với quy trình minh bạch, thiết bị đo kiểm chuẩn hãng và đội ngũ kỹ sư giàu kinh nghiệm.";
    public static final String DEFAULT_ABOUT_WORKSHOP_NAME = "Trung tâm kỹ thuật LikeNew";

    private final PortalSupportConfigRepository repository;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @Value("${app.about-us.upload-dir:./uploads/about}")
    private String aboutUploadDir;

    @Transactional(readOnly = true)
    public PortalSupportConfigResponse getSupportConfig() {
        PortalSupportConfig config = repository.findById(DEFAULT_CONFIG_ID)
                .orElseGet(this::buildDefaultConfig);
        return mapToResponse(config);
    }

    @Transactional
    public PortalSupportConfigResponse updateSupportConfig(UpdatePortalSupportConfigRequest request, UUID adminUserId) {
        PortalSupportConfig config = repository.findById(DEFAULT_CONFIG_ID)
                .orElseGet(this::createDefaultConfig);

        config.setHotlineNumber(request.getHotlineNumber().trim());
        config.setHotlineLabel(request.getHotlineLabel() != null && !request.getHotlineLabel().isBlank()
                ? request.getHotlineLabel().trim() : "Liên hệ kỹ thuật");
        config.setZaloUrl(request.getZaloUrl() != null ? request.getZaloUrl().trim() : "");
        config.setZaloLabel(request.getZaloLabel() != null && !request.getZaloLabel().isBlank()
                ? request.getZaloLabel().trim() : "");
        if (request.getWorkingHours() != null) {
            config.setWorkingHours(request.getWorkingHours().trim());
        }
        if (request.getWorkshopAddress() != null) {
            config.setWorkshopAddress(request.getWorkshopAddress().trim());
        }
        if (request.getMapUrl() != null) {
            config.setMapUrl(request.getMapUrl().trim());
        }
        if (request.getLatitude() != null) {
            config.setLatitude(request.getLatitude());
        }
        if (request.getLongitude() != null) {
            config.setLongitude(request.getLongitude());
        }
        if (request.getMapImageUrl() != null) {
            config.setMapImageUrl(request.getMapImageUrl().trim());
        }
        config.setBankName(request.getBankName() != null ? request.getBankName().trim() : "");
        config.setBankBin(request.getBankBin() != null ? request.getBankBin().trim() : "");
        config.setBankAccountNumber(request.getBankAccountNumber() != null ? request.getBankAccountNumber().trim() : "");
        config.setBankAccountHolder(request.getBankAccountHolder() != null ? request.getBankAccountHolder().trim() : "");
        if (request.getWarrantyPolicy() != null) {
            config.setWarrantyPolicy(request.getWarrantyPolicy().trim());
        }
        if (request.getAboutSectionTitle() != null) {
            config.setAboutSectionTitle(request.getAboutSectionTitle().trim());
        }
        if (request.getAboutCardTitle() != null) {
            config.setAboutCardTitle(request.getAboutCardTitle().trim());
        }
        if (request.getAboutSheetTitle() != null) {
            config.setAboutSheetTitle(request.getAboutSheetTitle().trim());
        }
        if (request.getAboutDescription() != null) {
            config.setAboutDescription(request.getAboutDescription().trim());
        }
        if (request.getAboutHighlights() != null) {
            config.setAboutHighlightsJson(serializeHighlights(request.getAboutHighlights()));
        }
        if (request.getAboutImageUrl() != null) {
            config.setAboutImageUrl(request.getAboutImageUrl().trim());
        }
        if (request.getAboutWorkshopName() != null) {
            config.setAboutWorkshopName(request.getAboutWorkshopName().trim());
        }
        if (request.getAboutWebsiteUrl() != null) {
            config.setAboutWebsiteUrl(request.getAboutWebsiteUrl().trim());
        }
        if (request.getAboutEmail() != null) {
            config.setAboutEmail(request.getAboutEmail().trim());
        }
        if (request.getAboutVisible() != null) {
            config.setAboutVisible(request.getAboutVisible());
        }
        config.setUpdatedAt(LocalDateTime.now());
        config.setUpdatedBy(adminUserId);

        PortalSupportConfig saved = repository.save(config);
        log.info("Cập nhật kênh hỗ trợ khách hàng thành công bởi admin: {}", adminUserId);
        return mapToResponse(saved);
    }

    @Transactional
    public PortalSupportConfigResponse updateAboutUs(
            UpdateAboutUsRequest request,
            MultipartFile imageFile,
            UUID adminUserId) {
        PortalSupportConfig config = repository.findById(DEFAULT_CONFIG_ID)
                .orElseGet(this::createDefaultConfig);

        if (request.getAboutSectionTitle() != null) {
            String val = request.getAboutSectionTitle().trim();
            config.setAboutSectionTitle(val.isEmpty() ? DEFAULT_ABOUT_SECTION_TITLE : val);
        }
        if (request.getAboutCardTitle() != null) {
            String val = request.getAboutCardTitle().trim();
            config.setAboutCardTitle(val.isEmpty() ? DEFAULT_ABOUT_CARD_TITLE : val);
        }
        if (request.getAboutSheetTitle() != null) {
            String val = request.getAboutSheetTitle().trim();
            config.setAboutSheetTitle(val.isEmpty() ? DEFAULT_ABOUT_SHEET_TITLE : val);
        }
        if (request.getAboutDescription() != null) {
            String val = request.getAboutDescription().trim();
            config.setAboutDescription(val.isEmpty() ? DEFAULT_ABOUT_DESCRIPTION : val);
        }
        if (request.getAboutHighlights() != null) {
            config.setAboutHighlightsJson(serializeHighlights(request.getAboutHighlights()));
        }
        if (imageFile != null && !imageFile.isEmpty()) {
            config.setAboutImageUrl(saveAboutImageFile(imageFile));
        } else if (Boolean.TRUE.equals(request.getClearImage())) {
            config.setAboutImageUrl("");
        } else if (request.getAboutImageUrl() != null) {
            config.setAboutImageUrl(request.getAboutImageUrl().trim());
        }
        if (request.getAboutWorkshopName() != null) {
            String val = request.getAboutWorkshopName().trim();
            config.setAboutWorkshopName(val.isEmpty() ? DEFAULT_ABOUT_WORKSHOP_NAME : val);
        }
        if (request.getAboutWebsiteUrl() != null) {
            config.setAboutWebsiteUrl(request.getAboutWebsiteUrl().trim());
        }
        if (request.getAboutEmail() != null) {
            config.setAboutEmail(request.getAboutEmail().trim());
        }
        if (request.getAboutVisible() != null) {
            config.setAboutVisible(request.getAboutVisible());
        }
        if (request.getWorkshopAddress() != null && !request.getWorkshopAddress().trim().isEmpty()) {
            config.setWorkshopAddress(request.getWorkshopAddress().trim());
        }
        if (request.getWorkingHours() != null && !request.getWorkingHours().trim().isEmpty()) {
            config.setWorkingHours(request.getWorkingHours().trim());
        }

        config.setUpdatedAt(LocalDateTime.now());
        config.setUpdatedBy(adminUserId);

        PortalSupportConfig saved = repository.save(config);
        log.info("Cập nhật thông tin Giới thiệu về chúng tôi thành công bởi admin: {}", adminUserId);
        return mapToResponse(saved);
    }

    public Resource getAboutImageResource(String filename) {
        if (!StringUtils.hasText(filename)
                || filename.contains("..")
                || filename.contains("/")
                || filename.contains("\\")) {
            throw new BusinessException("Tên tệp ảnh không hợp lệ");
        }
        try {
            Path root = Paths.get(aboutUploadDir != null ? aboutUploadDir : "./uploads/about")
                    .toAbsolutePath()
                    .normalize();
            Path target = root.resolve(filename).normalize();
            if (!target.startsWith(root) || !Files.exists(target)) {
                throw new ResourceNotFoundException("Không tìm thấy ảnh giới thiệu: " + filename);
            }
            return new UrlResource(target.toUri());
        } catch (MalformedURLException e) {
            throw new ResourceNotFoundException("Không thể đọc ảnh giới thiệu: " + filename);
        }
    }

    private String saveAboutImageFile(MultipartFile file) {
        String original = file.getOriginalFilename() != null ? file.getOriginalFilename() : "about.png";
        String ext = StringUtils.getFilenameExtension(original);
        String safeExt = ext != null ? ext.toLowerCase(Locale.ROOT) : "png";
        if (!ALLOWED_IMAGE_EXTENSIONS.contains(safeExt)) {
            throw new BusinessException("Chỉ hỗ trợ ảnh định dạng PNG, JPG, WEBP, SVG");
        }
        String storedName = "about_" + UUID.randomUUID() + "." + safeExt;
        try {
            Path root = Paths.get(aboutUploadDir != null ? aboutUploadDir : "./uploads/about")
                    .toAbsolutePath()
                    .normalize();
            Files.createDirectories(root);
            Path target = root.resolve(storedName).normalize();
            if (!target.startsWith(root)) {
                throw new BusinessException("Đường dẫn tệp ảnh không hợp lệ");
            }
            Files.copy(file.getInputStream(), target, StandardCopyOption.REPLACE_EXISTING);
            return "/api/v1/portal/about-images/" + storedName;
        } catch (IOException e) {
            throw new BusinessException("Không thể lưu ảnh giới thiệu: " + e.getMessage());
        }
    }

    private String serializeHighlights(List<String> highlights) {
        List<String> normalized = new ArrayList<>();
        if (highlights != null) {
            for (String item : highlights) {
                if (StringUtils.hasText(item)) {
                    normalized.add(item.trim());
                }
            }
        }
        try {
            return objectMapper.writeValueAsString(normalized);
        } catch (Exception e) {
            return "[]";
        }
    }

    private List<String> deserializeHighlights(String rawJson) {
        if (!StringUtils.hasText(rawJson)) {
            return Collections.emptyList();
        }
        try {
            List<String> parsed = objectMapper.readValue(rawJson, new TypeReference<List<String>>() {});
            List<String> cleaned = new ArrayList<>();
            for (String item : parsed) {
                if (StringUtils.hasText(item)) {
                    cleaned.add(item.trim());
                }
            }
            return cleaned;
        } catch (Exception e) {
            return Collections.emptyList();
        }
    }

    @Transactional
    public String updateWarrantyPolicy(String warrantyPolicy, UUID adminUserId) {
        PortalSupportConfig config = repository.findById(DEFAULT_CONFIG_ID)
                .orElseGet(this::createDefaultConfig);
        String cleaned = warrantyPolicy != null ? warrantyPolicy.trim() : "";
        config.setWarrantyPolicy(cleaned);
        config.setUpdatedAt(LocalDateTime.now());
        config.setUpdatedBy(adminUserId);
        repository.save(config);
        log.info("Cập nhật chính sách bảo hành thành công bởi admin: {}", adminUserId);
        return cleaned;
    }

    private PortalSupportConfig buildDefaultConfig() {
        return PortalSupportConfig.builder()
                .id(DEFAULT_CONFIG_ID)
                .hotlineNumber("0964 266 771")
                .hotlineLabel("Liên hệ kỹ thuật")
                .zaloUrl("")
                .zaloLabel("")
                .workingHours("08:00 - 17:30 (Thứ 2 - Thứ 7)")
                .workshopAddress("243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh, Việt Nam")
                .mapUrl("https://www.google.com/maps/search/?api=1&query=243+Quốc+Lộ+1A,+Tam+Bình,+TP+Hồ+Chí+Minh")
                .latitude(10.854611)
                .longitude(106.703212)
                .mapImageUrl("")
                .bankName("")
                .bankBin("")
                .bankAccountNumber("")
                .bankAccountHolder("")
                .aboutSectionTitle(DEFAULT_ABOUT_SECTION_TITLE)
                .aboutCardTitle(DEFAULT_ABOUT_CARD_TITLE)
                .aboutSheetTitle(DEFAULT_ABOUT_SHEET_TITLE)
                .aboutDescription(DEFAULT_ABOUT_DESCRIPTION)
                .aboutHighlightsJson("[]")
                .aboutImageUrl("")
                .aboutWorkshopName(DEFAULT_ABOUT_WORKSHOP_NAME)
                .aboutWebsiteUrl("")
                .aboutEmail("")
                .aboutVisible(Boolean.TRUE)
                .updatedAt(LocalDateTime.now())
                .build();
    }

    private PortalSupportConfig createDefaultConfig() {
        return repository.save(buildDefaultConfig());
    }

    private PortalSupportConfigResponse mapToResponse(PortalSupportConfig entity) {
        String phone = entity.getHotlineNumber();
        if (phone == null || phone.isBlank() || "0909000000".equals(phone.replaceAll("\\s+", ""))) {
            phone = "0964 266 771";
        }
        String label = entity.getHotlineLabel();
        if (label == null || label.isBlank() || "Hotline Kỹ Thuật".equalsIgnoreCase(label.trim())) {
            label = "Liên hệ kỹ thuật";
        }
        String address = entity.getWorkshopAddress();
        if (address == null || address.isBlank() || "Trung tâm kỹ thuật sửa chữa thiết bị công nghiệp".equalsIgnoreCase(address.trim())) {
            address = "243 Quốc Lộ 1A, Khu phố 4, Phường Tam Bình, TP. Hồ Chí Minh, Việt Nam";
        }
        String mapUrl = entity.getMapUrl();
        if (mapUrl == null || mapUrl.isBlank()) {
            mapUrl = "https://www.google.com/maps/search/?api=1&query=243+Quốc+Lộ+1A,+Tam+Bình,+TP+Hồ+Chí+Minh";
        }
        Double lat = entity.getLatitude() != null ? entity.getLatitude() : 10.854611;
        Double lng = entity.getLongitude() != null ? entity.getLongitude() : 106.703212;
        String bankName = entity.getBankName() != null ? entity.getBankName().trim() : "";
        String bankBin = entity.getBankBin() != null ? entity.getBankBin().trim() : "";
        String bankAccountNumber = entity.getBankAccountNumber() != null ? entity.getBankAccountNumber().trim() : "";
        String bankAccountHolder = entity.getBankAccountHolder() != null ? entity.getBankAccountHolder().trim() : "";

        String aboutSectionTitle = StringUtils.hasText(entity.getAboutSectionTitle())
                ? entity.getAboutSectionTitle().trim()
                : DEFAULT_ABOUT_SECTION_TITLE;
        String aboutCardTitle = StringUtils.hasText(entity.getAboutCardTitle())
                ? entity.getAboutCardTitle().trim()
                : DEFAULT_ABOUT_CARD_TITLE;
        String aboutSheetTitle = StringUtils.hasText(entity.getAboutSheetTitle())
                ? entity.getAboutSheetTitle().trim()
                : DEFAULT_ABOUT_SHEET_TITLE;
        String aboutDescription = StringUtils.hasText(entity.getAboutDescription())
                ? entity.getAboutDescription().trim()
                : DEFAULT_ABOUT_DESCRIPTION;
        String aboutWorkshopName = StringUtils.hasText(entity.getAboutWorkshopName())
                ? entity.getAboutWorkshopName().trim()
                : DEFAULT_ABOUT_WORKSHOP_NAME;
        String aboutImageUrl = entity.getAboutImageUrl() != null ? entity.getAboutImageUrl().trim() : "";
        String aboutWebsiteUrl = entity.getAboutWebsiteUrl() != null ? entity.getAboutWebsiteUrl().trim() : "";
        String aboutEmail = entity.getAboutEmail() != null ? entity.getAboutEmail().trim() : "";
        Boolean aboutVisible = entity.getAboutVisible() != null ? entity.getAboutVisible() : Boolean.TRUE;

        return PortalSupportConfigResponse.builder()
                .hotlineNumber(phone)
                .hotlineLabel(label)
                .zaloUrl(entity.getZaloUrl())
                .zaloLabel(entity.getZaloLabel())
                .workingHours(entity.getWorkingHours())
                .workshopAddress(address)
                .mapUrl(mapUrl)
                .latitude(lat)
                .longitude(lng)
                .mapImageUrl(entity.getMapImageUrl())
                .bankName(bankName)
                .bankBin(bankBin)
                .bankAccountNumber(bankAccountNumber)
                .bankAccountHolder(bankAccountHolder)
                .warrantyPolicy(entity.getWarrantyPolicy() != null ? entity.getWarrantyPolicy().trim() : "")
                .aboutSectionTitle(aboutSectionTitle)
                .aboutCardTitle(aboutCardTitle)
                .aboutSheetTitle(aboutSheetTitle)
                .aboutDescription(aboutDescription)
                .aboutHighlights(deserializeHighlights(entity.getAboutHighlightsJson()))
                .aboutImageUrl(aboutImageUrl)
                .aboutWorkshopName(aboutWorkshopName)
                .aboutWebsiteUrl(aboutWebsiteUrl)
                .aboutEmail(aboutEmail)
                .aboutVisible(aboutVisible)
                .updatedAt(entity.getUpdatedAt())
                .build();
    }
}
