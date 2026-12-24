package com.suachuabientan.system_internal.modules.customer.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.dto.UpdateAboutUsRequest;
import com.suachuabientan.system_internal.modules.customer.entity.PortalSupportConfig;
import com.suachuabientan.system_internal.modules.customer.repository.PortalSupportConfigRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.api.io.TempDir;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.core.io.Resource;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.util.ReflectionTestUtils;

import java.nio.file.Path;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PortalSupportConfigServiceAboutUsTest {

    private static final UUID CONFIG_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");

    @Mock
    private PortalSupportConfigRepository repository;

    @InjectMocks
    private PortalSupportConfigService service;

    @TempDir
    Path tempDir;

    private PortalSupportConfig existingConfig;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(service, "aboutUploadDir", tempDir.toString());
        existingConfig = PortalSupportConfig.builder()
                .id(CONFIG_ID)
                .hotlineNumber("0964 266 771")
                .hotlineLabel("Liên hệ kỹ thuật")
                .zaloUrl("https://zalo.me/0964266771")
                .zaloLabel("Chat Zalo")
                .workingHours("08:00 - 17:30 (Thứ 2 - Thứ 7)")
                .workshopAddress("243 Quốc Lộ 1A, TP. Hồ Chí Minh")
                .latitude(10.854611)
                .longitude(106.703212)
                .updatedAt(LocalDateTime.now())
                .build();
    }

    @Test
    void getSupportConfig_fillsDefaultAboutUsFieldsWhenBlank() {
        when(repository.findById(CONFIG_ID)).thenReturn(Optional.of(existingConfig));

        PortalSupportConfigResponse response = service.getSupportConfig();

        assertThat(response.getAboutSectionTitle()).isEqualTo(PortalSupportConfigService.DEFAULT_ABOUT_SECTION_TITLE);
        assertThat(response.getAboutCardTitle()).isEqualTo(PortalSupportConfigService.DEFAULT_ABOUT_CARD_TITLE);
        assertThat(response.getAboutSheetTitle()).isEqualTo(PortalSupportConfigService.DEFAULT_ABOUT_SHEET_TITLE);
        assertThat(response.getAboutDescription()).isEqualTo(PortalSupportConfigService.DEFAULT_ABOUT_DESCRIPTION);
        assertThat(response.getAboutWorkshopName()).isEqualTo(PortalSupportConfigService.DEFAULT_ABOUT_WORKSHOP_NAME);
        assertThat(response.getAboutVisible()).isTrue();
        assertThat(response.getAboutHighlights()).isEmpty();
    }

    @Test
    void updateAboutUs_updatesContentAndPreservesHotlineConfig() {
        when(repository.findById(CONFIG_ID)).thenReturn(Optional.of(existingConfig));
        when(repository.save(any(PortalSupportConfig.class))).thenAnswer(inv -> inv.getArgument(0));

        UpdateAboutUsRequest request = UpdateAboutUsRequest.builder()
                .aboutSectionTitle("Về Inverter Like New")
                .aboutCardTitle("LikeNew Solar Service")
                .aboutSheetTitle("Trung tâm biến tần LikeNew")
                .aboutDescription("Chuyên sửa chữa biến tần chuẩn hãng toàn quốc.")
                .aboutHighlights(List.of("Đo kiểm chuẩn hãng", "  ", "Bảo hành dài hạn"))
                .aboutWorkshopName("Xưởng Kỹ Thuật Thủ Đức")
                .aboutWebsiteUrl("https://inverterlikenew.vn")
                .aboutEmail("support@inverterlikenew.vn")
                .aboutVisible(false)
                .workshopAddress("123 Quốc Lộ 1A, TP. Thủ Đức")
                .workingHours("08:00 - 18:00")
                .build();

        PortalSupportConfigResponse updated = service.updateAboutUs(request, null, UUID.randomUUID());

        assertThat(updated.getHotlineNumber()).isEqualTo("0964 266 771");
        assertThat(updated.getZaloUrl()).isEqualTo("https://zalo.me/0964266771");
        assertThat(updated.getAboutSectionTitle()).isEqualTo("Về Inverter Like New");
        assertThat(updated.getAboutCardTitle()).isEqualTo("LikeNew Solar Service");
        assertThat(updated.getAboutSheetTitle()).isEqualTo("Trung tâm biến tần LikeNew");
        assertThat(updated.getAboutDescription()).isEqualTo("Chuyên sửa chữa biến tần chuẩn hãng toàn quốc.");
        assertThat(updated.getAboutHighlights()).containsExactly("Đo kiểm chuẩn hãng", "Bảo hành dài hạn");
        assertThat(updated.getAboutWorkshopName()).isEqualTo("Xưởng Kỹ Thuật Thủ Đức");
        assertThat(updated.getAboutWebsiteUrl()).isEqualTo("https://inverterlikenew.vn");
        assertThat(updated.getAboutEmail()).isEqualTo("support@inverterlikenew.vn");
        assertThat(updated.getAboutVisible()).isFalse();
        assertThat(updated.getWorkshopAddress()).isEqualTo("123 Quốc Lộ 1A, TP. Thủ Đức");
        assertThat(updated.getWorkingHours()).isEqualTo("08:00 - 18:00");
    }

    @Test
    void updateAboutUs_uploadsCoverImageAndServesItSafely() {
        when(repository.findById(CONFIG_ID)).thenReturn(Optional.of(existingConfig));
        when(repository.save(any(PortalSupportConfig.class))).thenAnswer(inv -> inv.getArgument(0));

        MockMultipartFile imageFile = new MockMultipartFile(
                "image",
                "headquarters.png",
                "image/png",
                new byte[]{1, 2, 3, 4}
        );

        PortalSupportConfigResponse updated = service.updateAboutUs(
                UpdateAboutUsRequest.builder().aboutCardTitle("LikeNew HQ").build(),
                imageFile,
                UUID.randomUUID()
        );

        assertThat(updated.getAboutImageUrl()).startsWith("/api/v1/portal/about-images/about_").endsWith(".png");
        String filename = updated.getAboutImageUrl().substring("/api/v1/portal/about-images/".length());
        Resource resource = service.getAboutImageResource(filename);
        assertThat(resource.exists()).isTrue();

        PortalSupportConfigResponse cleared = service.updateAboutUs(
                UpdateAboutUsRequest.builder().clearImage(true).build(),
                null,
                UUID.randomUUID()
        );
        assertThat(cleared.getAboutImageUrl()).isEmpty();
    }

    @Test
    void updateAboutUs_rejectsUnsupportedImageExtensionAndPathTraversal() {
        when(repository.findById(CONFIG_ID)).thenReturn(Optional.of(existingConfig));

        MockMultipartFile badFile = new MockMultipartFile(
                "image",
                "script.exe",
                "application/octet-stream",
                new byte[]{9, 9}
        );

        assertThatThrownBy(() -> service.updateAboutUs(new UpdateAboutUsRequest(), badFile, UUID.randomUUID()))
                .isInstanceOf(BusinessException.class);

        assertThatThrownBy(() -> service.getAboutImageResource("../secret.txt"))
                .isInstanceOf(BusinessException.class);
    }
}
