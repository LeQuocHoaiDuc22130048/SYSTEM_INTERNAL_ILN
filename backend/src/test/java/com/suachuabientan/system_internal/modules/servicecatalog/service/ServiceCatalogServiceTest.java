package com.suachuabientan.system_internal.modules.servicecatalog.service;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.ServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.dto.UpsertServiceCatalogItemDto;
import com.suachuabientan.system_internal.modules.servicecatalog.entity.ServiceCatalogItem;
import com.suachuabientan.system_internal.modules.servicecatalog.repository.ServiceCatalogRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ServiceCatalogServiceTest {

    @Mock
    private ServiceCatalogRepository repository;

    @InjectMocks
    private ServiceCatalogService service;

    private ServiceCatalogItem sampleEntity;

    @BeforeEach
    void setUp() {
        sampleEntity = ServiceCatalogItem.builder()
                .code("repair")
                .title("Sửa chữa biến tần")
                .subtitle("Giải pháp nhanh chóng, chuyên nghiệp")
                .highlightsJson("[\"Kiểm tra lỗi chính xác\",\"Thay thế linh kiện chính hãng\"]")
                .processingTime("Trong 24 - 48 giờ")
                .iconKey("wrench")
                .primaryCtaLabel("Đặt lịch ngay")
                .secondaryCtaLabel("Liên hệ tư vấn")
                .displayOrder(0)
                .isActive(true)
                .build();
        sampleEntity.setId(UUID.randomUUID());
    }

    @Test
    void getActiveServicesParsesHighlightsAndReturnsSortedDtos() {
        when(repository.findAllActive()).thenReturn(List.of(sampleEntity));

        List<ServiceCatalogItemDto> result = service.getActiveServices();

        assertEquals(1, result.size());
        assertEquals("repair", result.get(0).getCode());
        assertEquals(2, result.get(0).getHighlights().size());
        assertEquals("Trong 24 - 48 giờ", result.get(0).getProcessingTime());
    }

    @Test
    void createServiceNormalizesVietnameseCodeAndRejectsDuplicates() {
        when(repository.findByCodeIgnoreCase("sua-chua-bien-tan")).thenReturn(Optional.empty());
        when(repository.save(any(ServiceCatalogItem.class))).thenAnswer(inv -> {
            ServiceCatalogItem saved = inv.getArgument(0);
            saved.setId(UUID.randomUUID());
            return saved;
        });

        UpsertServiceCatalogItemDto dto = UpsertServiceCatalogItemDto.builder()
                .title("Sửa chữa biến tần")
                .subtitle("Nhanh chóng")
                .highlights(List.of("Kiểm tra lỗi chính xác", "Bảo hành sau sửa"))
                .processingTime("Trong 24 - 48 giờ")
                .build();

        ServiceCatalogItemDto created = service.createService(dto, null, UUID.randomUUID());
        assertEquals("sua-chua-bien-tan", created.getCode());
        assertEquals(2, created.getHighlights().size());

        when(repository.findByCodeIgnoreCase("sua-chua-bien-tan")).thenReturn(Optional.of(sampleEntity));
        assertThrows(BusinessException.class, () -> service.createService(dto, null, UUID.randomUUID()));
    }
}
