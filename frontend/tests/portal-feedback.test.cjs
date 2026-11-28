const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require('typescript');

function loadPortalApi() {
  const authMod = {
    exports: {
      getAuthHeaders: () => ({ Authorization: 'Bearer test-token' }),
      getJsonAuthHeaders: () => ({
        Authorization: 'Bearer test-token',
        'Content-Type': 'application/json',
      }),
    },
  };
  const source = fs.readFileSync(path.join(__dirname, '../src/utils/portalApi.ts'), 'utf8');
  const compiled = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS },
  }).outputText;
  const api = { exports: {} };
  new Function('require', 'exports', compiled)(
    (id) => (id === './auth' ? authMod.exports : {}),
    api.exports
  );
  return api.exports;
}

test('getMyPortalFeedbacks maps backend page response cleanly', async () => {
  const api = loadPortalApi();
  let calledUrl = '';
  global.fetch = async (url) => {
    calledUrl = String(url);
    return {
      ok: true,
      status: 200,
      json: async () => ({
        data: {
          content: [
            {
              id: 'fb-1',
              orderCode: 'RO-2026-001',
              customerName: 'Công ty ABC',
              rating: 5,
              type: 'WARRANTY_ISSUE',
              typeName: 'Khiếu nại / Bảo hành',
              tags: ['Thiết bị báo lỗi lại'],
              content: 'Báo lỗi quá dòng E002',
              images: ['/api/v1/repair-media/test.jpg'],
              status: 'IN_PROGRESS',
              statusName: 'Đang xử lý',
              createdAt: '2026-11-26T10:00:00Z',
              reply: 'Kỹ sư đang liên hệ hỗ trợ',
              repliedBy: 'tech01',
              urgent: true,
            },
          ],
          totalElements: 1,
        },
      }),
    };
  };

  const res = await api.getMyPortalFeedbacks({ page: 0, size: 20 });
  assert.equal(calledUrl, '/api/v1/customer/feedbacks?page=0&size=20');
  assert.equal(res.success, true);
  assert.equal(res.data.totalElements, 1);
  assert.equal(res.data.content[0].isUrgent, true);
  assert.equal(res.data.content[0].reply, 'Kỹ sư đang liên hệ hỗ trợ');
});

test('createPortalFeedback posts JSON payload to customer feedbacks endpoint', async () => {
  const api = loadPortalApi();
  let captured = null;
  global.fetch = async (url, init) => {
    captured = { url: String(url), method: init.method, body: JSON.parse(init.body) };
    return {
      ok: true,
      status: 201,
      json: async () => ({ data: { id: 'fb-new', ...JSON.parse(init.body) } }),
    };
  };

  const res = await api.createPortalFeedback({
    orderCode: 'RO-2026-002',
    rating: 5,
    type: 'SERVICE_QUALITY',
    content: 'Dịch vụ rất tốt',
    tags: ['Sửa chữa nhanh đúng hẹn'],
    images: ['/api/v1/repair-media/a.jpg'],
    isUrgent: false,
  });

  assert.equal(res.success, true);
  assert.equal(captured.url, '/api/v1/customer/feedbacks');
  assert.equal(captured.method, 'POST');
  assert.equal(captured.body.orderCode, 'RO-2026-002');
});
