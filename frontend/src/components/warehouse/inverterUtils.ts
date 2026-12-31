export const getInverterStatusMeta = (status: string) => {
  switch (status) {
    case 'AVAILABLE':
      return { label: 'Sẵn sàng', bg: '#dcfce7', color: '#15803d', border: '#86efac' };
    case 'CHECKED_OUT':
      return { label: 'Đang xuất / mượn', bg: '#ffedd5', color: '#c2410c', border: '#fdba74' };
    case 'MAINTENANCE':
      return { label: 'Bảo trì / Kiểm tra', bg: '#fef3c7', color: '#b45309', border: '#fcd34d' };
    case 'SOLD':
      return { label: 'Đã bán', bg: '#e0e7ff', color: '#4338ca', border: '#a5b4fc' };
    case 'SCRAPPED':
      return { label: 'Đã thanh lý', bg: '#f1f5f9', color: '#475569', border: '#cbd5e1' };
    default:
      return { label: status, bg: '#f1f5f9', color: '#475569', border: '#cbd5e1' };
  }
};

export const getInverterConditionLabel = (cond: string) => {
  switch (cond) {
    case 'NEW': return 'Mới 100%';
    case 'LIKENEW': return 'Likenew';
    case 'REPAIRED': return 'Đã sửa chữa';
    case 'USED': return 'Đã sử dụng';
    case 'FAULTY': return 'Đang lỗi';
    case 'SCRAP': return 'Xác máy';
    default: return cond;
  }
};
