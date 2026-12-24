import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

test('NotificationBell obeys Rules of Hooks with no early return before hooks', () => {
  const src = readFileSync(new URL('./NotificationBell.tsx', import.meta.url), 'utf8');
  const firstEffectIdx = src.indexOf('useEffect(');
  const lastEffectIdx = src.lastIndexOf('useEffect(');
  const earlyReturnIdx = src.indexOf('if (isHiddenForCustomer) {\n    return null;');
  const earlyReturnIdxCrlf = src.indexOf('if (isHiddenForCustomer) {\r\n    return null;');
  const actualReturnIdx = Math.max(earlyReturnIdx, earlyReturnIdxCrlf);

  assert.ok(firstEffectIdx > 0);
  assert.ok(actualReturnIdx > lastEffectIdx, 'Customer early return must come after all hooks');
});

test('TerminalTab uses one-time SSE ticket, isPausedRef, and single-arg showToast', () => {
  const src = readFileSync(new URL('./TerminalTab.tsx', import.meta.url), 'utf8');
  assert.ok(src.includes('/api/v1/terminal/stream-ticket'), 'Must request one-time SSE ticket');
  assert.ok(src.includes('/api/v1/terminal/stream?ticket='), 'Must connect SSE via ?ticket=');
  assert.ok(!src.includes('/api/v1/terminal/stream?token='), 'Must not expose JWT in query string');
  assert.ok(src.includes('isPausedRef.current'), 'Must avoid stale isPaused closure');
  assert.ok(src.includes('showToast?: (message: string) => void;'));
});

test('auth.ts fetch interceptor is idempotent and uses rawFetchRef for token refresh', () => {
  const src = readFileSync(new URL('../utils/auth.ts', import.meta.url), 'utf8');
  assert.ok(src.includes('if (interceptorInstalled)'));
  assert.ok(src.includes('rawFetchRef'));
});

test('DeviceTab pauses background polling when document is hidden', () => {
  const src = readFileSync(new URL('./DeviceTab.tsx', import.meta.url), 'utf8');
  assert.ok(src.includes("document.visibilityState !== 'hidden'"));
});

test('pdf.ts does not leak QR payloads to external api.qrserver.com', () => {
  const src = readFileSync(new URL('../utils/pdf.ts', import.meta.url), 'utf8');
  assert.ok(!src.includes('api.qrserver.com'));
});

test('App.tsx uses React.lazy code splitting and DashboardTab uses lightweight summary endpoint', () => {
  const appSrc = readFileSync(new URL('../App.tsx', import.meta.url), 'utf8');
  const dashSrc = readFileSync(new URL('./DashboardTab.tsx', import.meta.url), 'utf8');
  assert.ok(appSrc.includes('lazy(() => import('));
  assert.ok(appSrc.includes('<Suspense'));
  assert.ok(dashSrc.includes('/api/v1/repair-orders/dashboard-summary'));
});
