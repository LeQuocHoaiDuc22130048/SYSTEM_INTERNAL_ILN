export const SUPER_ADMIN_CREATABLE_ROLES = [
  'SUPER_ADMIN',
  'ADMIN',
  'MANAGER',
  'TECHNICIAN',
  'WAREHOUSE',
  'EMPLOYEE',
  'ATTENDANCE',
] as const;

export const ADMIN_CREATABLE_ROLES = [
  'MANAGER',
  'TECHNICIAN',
  'WAREHOUSE',
  'EMPLOYEE',
  'ATTENDANCE',
] as const;

export interface CreateSystemAccountFormInput {
  fullName: string;
  username: string;
  role: string;
  password: string;
  confirmPassword: string;
  department?: string;
  phone?: string;
  address?: string;
  employeeCode?: string;
}

export interface CreatedSystemAccountSummary {
  id?: string;
  fullName: string;
  username: string;
  employeeCode?: string;
  department?: string;
  role?: string;
}

export function getCreatableSystemRoles(actorRole?: string | null): string[] {
  const normalized = actorRole?.toUpperCase() ?? '';
  if (normalized === 'SUPER_ADMIN') {
    return [...SUPER_ADMIN_CREATABLE_ROLES];
  }
  if (normalized === 'ADMIN') {
    return [...ADMIN_CREATABLE_ROLES];
  }
  return [];
}

export function canCreateSystemAccount(actorRole?: string | null): boolean {
  return getCreatableSystemRoles(actorRole).length > 0;
}

function randomInt(max: number): number {
  if (typeof globalThis.crypto !== 'undefined' && typeof globalThis.crypto.getRandomValues === 'function') {
    const arr = new Uint32Array(1);
    globalThis.crypto.getRandomValues(arr);
    return arr[0] % max;
  }
  return Math.floor(Math.random() * max);
}

export function generateStrongSystemPassword(length = 10): string {
  const targetLength = Math.max(8, length);
  const uppers = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const lowers = 'abcdefghijkmnpqrstuvwxyz';
  const digits = '23456789';
  const symbols = '@#$';
  const all = uppers + lowers + digits;

  const chars: string[] = [
    uppers[randomInt(uppers.length)],
    lowers[randomInt(lowers.length)],
    digits[randomInt(digits.length)],
    symbols[randomInt(symbols.length)],
  ];

  while (chars.length < targetLength) {
    chars.push(all[randomInt(all.length)]);
  }

  for (let i = chars.length - 1; i > 0; i--) {
    const j = randomInt(i + 1);
    [chars[i], chars[j]] = [chars[j], chars[i]];
  }

  return chars.join('');
}

export function validateCreateSystemAccountInput(
  input: CreateSystemAccountFormInput,
  actorRole?: string | null,
): Record<string, string> {
  const errors: Record<string, string> = {};
  const allowedRoles = getCreatableSystemRoles(actorRole);

  const fullName = input.fullName.trim();
  if (!fullName) {
    errors.fullName = 'Họ và tên không được để trống';
  } else if (fullName.length > 100) {
    errors.fullName = 'Họ và tên tối đa 100 ký tự';
  }

  const username = input.username.trim();
  if (!username) {
    errors.username = 'Tên đăng nhập không được để trống';
  } else if (username.length < 4 || username.length > 50) {
    errors.username = 'Tên đăng nhập từ 4–50 ký tự';
  } else if (!/^[a-zA-Z0-9._-]+$/.test(username)) {
    errors.username = 'Tên đăng nhập chỉ chứa chữ cái, số, dấu chấm, gạch ngang và gạch dưới';
  }

  const role = input.role?.trim().toUpperCase();
  if (!role) {
    errors.role = 'Vui lòng chọn vai trò';
  } else if (!allowedRoles.includes(role)) {
    errors.role = 'Bạn không có quyền tạo tài khoản với vai trò này';
  }

  if (!input.password) {
    errors.password = 'Mật khẩu không được để trống';
  } else if (!/^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$/.test(input.password)) {
    errors.password = 'Mật khẩu tối thiểu 8 ký tự, gồm chữ hoa, chữ thường và số';
  }

  if (!input.confirmPassword) {
    errors.confirmPassword = 'Vui lòng xác nhận mật khẩu';
  } else if (input.password !== input.confirmPassword) {
    errors.confirmPassword = 'Mật khẩu xác nhận không khớp';
  }

  const phone = (input.phone ?? '').trim();
  if (phone && !/^[0-9]{10,11}$/.test(phone)) {
    errors.phone = 'Số điện thoại phải gồm 10–11 chữ số';
  }

  const employeeCode = (input.employeeCode ?? '').trim();
  if (employeeCode.length > 30) {
    errors.employeeCode = 'Mã nhân viên tối đa 30 ký tự';
  }

  return errors;
}

export function formatSystemAccountCredentialsMessage(
  account: CreatedSystemAccountSummary,
  plainPassword: string,
  roleLabel: string,
): string {
  const lines = [
    `Thông tin tài khoản hệ thống nội bộ — ${account.fullName}`,
    account.employeeCode ? `- Mã nhân viên: ${account.employeeCode}` : null,
    `- Vai trò: ${roleLabel}`,
    account.department ? `- Phòng ban: ${account.department}` : null,
    `- Tên đăng nhập: ${account.username}`,
    `- Mật khẩu ban đầu: ${plainPassword}`,
    'Vui lòng đổi mật khẩu sau khi đăng nhập lần đầu.',
  ].filter(Boolean);

  return lines.join('\n');
}
