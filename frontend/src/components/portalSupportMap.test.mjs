import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

test('PortalSupportConfigModal embeds WorkshopMapPicker and removes obsolete vector map image field', () => {
  const modalTsx = readFileSync(new URL('./PortalSupportConfigModal.tsx', import.meta.url), 'utf8');
  const pickerTsx = readFileSync(new URL('./WorkshopMapPicker.tsx', import.meta.url), 'utf8');
  const apiTs = readFileSync(new URL('../utils/portalConfigApi.ts', import.meta.url), 'utf8');

  assert.ok(modalTsx.includes('<WorkshopMapPicker'));
  assert.ok(!modalTsx.includes('bản đồ vector mặc định'));
  assert.ok(modalTsx.includes('Lấy tọa độ từ link'));
  assert.ok(pickerTsx.includes('draggable: true'));
  assert.ok(pickerTsx.includes('tile.openstreetmap.org'));
  assert.ok(apiTs.includes('extractCoordsFromGoogleMapsUrl'));
});
