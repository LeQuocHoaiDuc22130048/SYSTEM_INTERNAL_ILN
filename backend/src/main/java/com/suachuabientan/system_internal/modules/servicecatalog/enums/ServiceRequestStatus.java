package com.suachuabientan.system_internal.modules.servicecatalog.enums;

public enum ServiceRequestStatus {
    PENDING("Chờ tiếp nhận"),
    CONFIRMED("Đã xác nhận lịch"),
    IN_PROGRESS("Đang triển khai"),
    COMPLETED("Hoàn thành"),
    REJECTED("Đã từ chối"),
    CANCELLED("Khách đã hủy");

    private final String label;

    ServiceRequestStatus(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
