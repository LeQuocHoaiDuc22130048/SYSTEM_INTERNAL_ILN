package com.suachuabientan.system_internal.modules.customer.enums;

public enum CustomerRepairRequestStatus {
    PENDING("Chờ duyệt"),
    APPROVED("Đã duyệt tạo đơn"),
    REJECTED("Đã từ chối"),
    CANCELLED("Khách đã hủy");

    private final String label;

    CustomerRepairRequestStatus(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
