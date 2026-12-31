const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const ts = require('typescript');
const compiled = ts.transpileModule(fs.readFileSync('src/utils/permissions.ts', 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS } }).outputText;
const mod = { exports: {} };
const actions = { exports: {} };
new Function('exports', ts.transpileModule(fs.readFileSync('src/utils/actionPermissions.ts', 'utf8'), { compilerOptions: { module: ts.ModuleKind.CommonJS } }).outputText)(actions.exports);
new Function('require', 'exports', compiled)(() => actions.exports, mod.exports);
test('an explicitly empty permission list denies all normal user actions', () => {
  assert.equal(mod.exports.hasPermission({ role: 'EMPLOYEE', permissions: [] }, 'REPAIR_VIEW'), false);
  assert.equal(mod.exports.hasPermission({ role: 'ADMIN', permissions: [] }, 'CUSTOMER_MANAGE'), false);
});
test('SUPER_ADMIN retains system access even without individual grants', () => {
  assert.equal(mod.exports.hasPermission({ role: 'SUPER_ADMIN', permissions: [] }, 'REPAIR_VIEW'), true);
});
test('explicit grants take precedence over a normal role default', () => {
  assert.equal(mod.exports.hasPermission({ role: 'EMPLOYEE', permissions: ['ACCOUNT_APPROVE'] }, 'ACCOUNT_APPROVE'), true);
  assert.equal(mod.exports.hasPermission({ role: 'EMPLOYEE', permissions: ['ACCOUNT_APPROVE'] }, 'REPAIR_VIEW'), false);
});
test('CUSTOMER has Vietnamese label and is excluded from internal assignable roles', () => {
  assert.equal(mod.exports.getRoleLabel('CUSTOMER'), 'Khách hàng');
  assert.equal(mod.exports.ROLE_LABELS.CUSTOMER, 'Khách hàng');
  assert.equal('CUSTOMER' in mod.exports.INTERNAL_ROLE_LABELS, false);
});

test('EMPLOYEE default permissions exclude customer list and management access', () => {
  const employeeDefaults = mod.exports.ROLE_DEFAULT_PERMISSIONS.EMPLOYEE;
  assert.equal(employeeDefaults.includes('CUSTOMER_VIEW'), false);
  assert.equal(employeeDefaults.includes('CUSTOMER_CREATE'), false);
  assert.equal(employeeDefaults.includes('CUSTOMER_UPDATE'), false);
});

test('customer-requests tab requires CUSTOMER_VIEW and is not leaked via REPAIR_VIEW', () => {
  const tabCompiled = ts.transpileModule(fs.readFileSync('src/utils/tabPermissions.ts', 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS },
  }).outputText;
  const tabMod = { exports: {} };
  new Function('require', 'exports', tabCompiled)(() => mod.exports, tabMod.exports);
  assert.equal(tabMod.exports.canAccessTab({ role: 'EMPLOYEE', permissions: ['REPAIR_VIEW'] }, 'customer-requests'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'EMPLOYEE', permissions: ['REPAIR_VIEW'] }, 'customers'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'EMPLOYEE', permissions: ['CUSTOMER_VIEW'] }, 'customer-requests'), true);
});

test('new feature tabs require their dedicated permissions', () => {
  const tabCompiled = ts.transpileModule(fs.readFileSync('src/utils/tabPermissions.ts', 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS },
  }).outputText;
  const tabMod = { exports: {} };
  new Function('require', 'exports', tabCompiled)(() => mod.exports, tabMod.exports);

  assert.equal(tabMod.exports.canAccessTab({ role: 'MANAGER', permissions: ['BANNER_VIEW'] }, 'services'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'MANAGER', permissions: ['SERVICE_CATALOG_VIEW'] }, 'services'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'EMPLOYEE', permissions: ['REPAIR_VIEW'] }, 'service-requests'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'MANAGER', permissions: ['BANNER_VIEW'] }, 'service-requests'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'MANAGER', permissions: ['SERVICE_CATALOG_VIEW'] }, 'service-requests'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'MANAGER', permissions: ['CUSTOMER_REQUEST_REVIEW'] }, 'service-requests'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['PERMISSION_VIEW'] }, 'media-cleanup'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['MEDIA_CLEANUP_MANAGE'] }, 'media-cleanup'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['PERMISSION_VIEW'] }, 'notifications'), false);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['NOTIFICATION_MANAGE'] }, 'notifications'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['SYSTEM_TERMINAL'] }, 'terminal'), true);
  assert.equal(tabMod.exports.canAccessTab({ role: 'ADMIN', permissions: ['ACCOUNT_CREATE'] }, 'accounts'), true);
});

test('new granular permissions are registered in PERMISSION_LABELS', () => {
  const requiredCodes = [
    'INVERTER_CREATE', 'INVERTER_UPDATE', 'INVERTER_DELETE', 'INVERTER_CHECKOUT', 'INVERTER_RETURN',
    'INVERTER_TRANSFER_REQUEST', 'INVERTER_TRANSFER_REVIEW',
    'SERVICE_CATALOG_VIEW', 'SERVICE_CATALOG_CREATE', 'SERVICE_CATALOG_UPDATE', 'SERVICE_CATALOG_DELETE',
    'REPAIR_QUOTATION_APPROVE', 'REPAIR_PRICING_MANAGE', 'REPAIR_WORKFLOW_MANAGE',
    'CUSTOMER_REQUEST_REVIEW', 'FIELD_WORK_REVIEW',
    'MEDIA_CLEANUP_MANAGE', 'SYSTEM_TERMINAL', 'ACCOUNT_CREATE',
  ];
  for (const code of requiredCodes) {
    assert.ok(mod.exports.PERMISSION_LABELS[code], `Missing label for ${code}`);
  }
});

test('buildBulkOverridePayload omits unchanged permissions and maps grant/deny/inherited accurately', () => {
  const source = fs.readFileSync('src/components/BulkPermissionModal.tsx', 'utf8');
  const bulkCompiled = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, jsx: ts.JsxEmit.ReactJSX, esModuleInterop: true },
  }).outputText;
  const bulkMod = { exports: {} };
  const iconProxy = new Proxy({}, { get: () => () => null });
  new Function('require', 'module', 'exports', bulkCompiled)(
    name => name.startsWith('@/') ? iconProxy : name.startsWith('.') ? {} : require(name),
    bulkMod,
    bulkMod.exports,
  );
  const payload = bulkMod.exports.buildBulkOverridePayload({
    INVERTER_CREATE: 'grant',
    REPAIR_DELETE: 'deny',
    WAREHOUSE_VIEW: 'inherited',
    DASHBOARD_VIEW: 'unchanged',
  });
  assert.deepEqual(payload, {
    INVERTER_CREATE: true,
    REPAIR_DELETE: false,
    WAREHOUSE_VIEW: null,
  });
});
