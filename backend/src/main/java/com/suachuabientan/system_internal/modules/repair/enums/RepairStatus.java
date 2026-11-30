package com.suachuabientan.system_internal.modules.repair.enums;

public enum RepairStatus {
    PENDING("Chưa kiểm tra"),
    WAITING_FOR_CHECK("Chờ kiểm tra"),
    CHECKING("Đang kiểm tra"),
    CHECKED("Đã kiểm tra"),
    IN_PROGRESS("Đang sửa"),
    COMPLETED("Hoàn thành"),
    DELIVERED("Có thể hoàn thành"),
    CANCELLED("Đã hủy"),
    RETURNED("Đã trả hàng");

    private final String label;

    RepairStatus(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
