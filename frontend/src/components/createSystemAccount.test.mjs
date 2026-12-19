import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import ts from 'typescript';

const utilsCode = ts.transpileModule(
  readFileSync(new URL('../utils/systemAccountUtils.ts', import.meta.url), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 } },
).outputText;

const {
  getCreatableSystemRoles,
  canCreateSystemAccount,
  generateStrongSystemPassword,
  validateCreateSystemAccountInput,
  formatSystemAccountCredentialsMessage,
} = await import(`data:text/javascript;base64,${Buffer.from(utilsCode).toString('base64')}`);

test('getCreatableSystemRoles enforces role hierarchy and excludes CUSTOMER', () => {
  const superAdminRoles = getCreatableSystemRoles('SUPER_ADMIN');
  assert.ok(superAdminRoles.includes('SUPER_ADMIN'));
  assert.ok(superAdminRoles.includes('ADMIN'));
  assert.ok(superAdminRoles.includes('MANAGER'));
  assert.ok(superAdminRoles.includes('TECHNICIAN'));
  assert.ok(superAdminRoles.includes('WAREHOUSE'));
  assert.ok(superAdminRoles.includes('EMPLOYEE'));
  assert.ok(superAdminRoles.includes('ATTENDANCE'));
  assert.ok(!superAdminRoles.includes('CUSTOMER'));

  const adminRoles = getCreatableSystemRoles('ADMIN');
  assert.ok(!adminRoles.includes('SUPER_ADMIN'));
  assert.ok(!adminRoles.includes('ADMIN'));
  assert.ok(!adminRoles.includes('CUSTOMER'));
  assert.deepEqual(adminRoles, ['MANAGER', 'TECHNICIAN', 'WAREHOUSE', 'EMPLOYEE', 'ATTENDANCE']);

  assert.deepEqual(getCreatableSystemRoles('MANAGER'), []);
  assert.deepEqual(getCreatableSystemRoles('EMPLOYEE'), []);
  assert.equal(canCreateSystemAccount('SUPER_ADMIN'), true);
  assert.equal(canCreateSystemAccount('ADMIN'), true);
  assert.equal(canCreateSystemAccount('MANAGER'), false);
});

test('generateStrongSystemPassword satisfies backend SEC-04 policy', () => {
  for (let i = 0; i < 20; i++) {
    const pwd = generateStrongSystemPassword();
    assert.ok(pwd.length >= 8, `Expected length >= 8, got ${pwd}`);
    assert.match(pwd, /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$/);
  }
});

test('validateCreateSystemAccountInput catches invalid fields and accepts valid input', () => {
  const invalid = validateCreateSystemAccountInput(
    {
      fullName: '',
      username: 'ab',
      role: 'ADMIN',
      password: 'weak',
      confirmPassword: 'other',
      phone: '123',
      employeeCode: 'A'.repeat(31),
    },
    'ADMIN',
  );
  assert.ok(invalid.fullName);
  assert.ok(invalid.username);
  assert.ok(invalid.role);
  assert.ok(invalid.password);
  assert.ok(invalid.confirmPassword);
  assert.ok(invalid.phone);
  assert.ok(invalid.employeeCode);

  const valid = validateCreateSystemAccountInput(
    {
      fullName: 'Nguyễn Văn B',
      username: 'nv.vanb',
      role: 'TECHNICIAN',
      password: 'Password123',
      confirmPassword: 'Password123',
      phone: '0912345678',
      employeeCode: '',
    },
    'ADMIN',
  );
  assert.deepEqual(valid, {});
});

test('formatSystemAccountCredentialsMessage includes key handover info', () => {
  const msg = formatSystemAccountCredentialsMessage(
    {
      fullName: 'Lê Văn Minh',
      username: 'tech.minh',
      employeeCode: 'KyThuat-2026-001',
      department: 'Kỹ Thuật',
    },
    'StrongPass1@',
    'Kỹ thuật viên',
  );
  assert.ok(msg.includes('Lê Văn Minh'));
  assert.ok(msg.includes('tech.minh'));
  assert.ok(msg.includes('KyThuat-2026-001'));
  assert.ok(msg.includes('StrongPass1@'));
  assert.ok(msg.includes('Kỹ thuật viên'));
});
