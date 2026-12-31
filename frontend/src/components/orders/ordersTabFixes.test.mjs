import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';

const ordersTabSrc = readFileSync(new URL('../OrdersTab.tsx', import.meta.url), 'utf8');
const orderListPanelSrc = readFileSync(new URL('./OrderListPanel.tsx', import.meta.url), 'utf8');

test('OrdersTab loads DB-wide stats from /api/v1/repair-orders/stats and does not merge DELIVERED into Hoàn thành', () => {
  assert.ok(
    ordersTabSrc.includes("'/api/v1/repair-orders/stats'"),
    'OrdersTab must fetch DB-wide stats from /api/v1/repair-orders/stats',
  );
  assert.ok(
    ordersTabSrc.includes('orderStats.completedOrders'),
    'OrdersTab must display orderStats.completedOrders for Hoàn thành',
  );
  assert.ok(
    !ordersTabSrc.includes("o.status === 'COMPLETED' || o.status === 'DELIVERED'"),
    'OrdersTab must not merge DELIVERED into Hoàn thành stats',
  );
});

test('OrdersTab avoids fetchOrders/fetchWorkflowSteps loop and passes server pagination props', () => {
  assert.ok(
    !/useEffect\(\s*\(\)\s*=>\s*\{\s*fetchOrders\(\);\s*fetchWorkflowSteps\(\);/.test(ordersTabSrc),
    'fetchOrders and fetchWorkflowSteps must not share the same useEffect',
  );
  const buildQueryMatch = ordersTabSrc.match(/const buildOrdersQuery = useCallback\(([\s\S]*?)\n  \);/);
  assert.ok(buildQueryMatch, 'buildOrdersQuery useCallback must exist');
  assert.ok(
    !buildQueryMatch[1].includes('[debouncedSearch, statusFilter, workflowSteps]'),
    'buildOrdersQuery must not depend on raw workflowSteps array',
  );
  assert.ok(
    ordersTabSrc.includes('selectedStepMappedStatus'),
    'buildOrdersQuery must depend on memoized primitive selectedStepMappedStatus',
  );
  assert.ok(
    ordersTabSrc.includes('hasMoreServerPages={hasMoreServerPages}'),
    'OrdersTab must pass hasMoreServerPages to OrderListPanel',
  );
  assert.ok(
    ordersTabSrc.includes('loadingMore={loadingMore}'),
    'OrdersTab must pass loadingMore to OrderListPanel',
  );
  assert.ok(
    ordersTabSrc.includes('onLoadMore={loadMoreOrders}'),
    'OrdersTab must pass onLoadMore to OrderListPanel',
  );
  assert.ok(
    ordersTabSrc.includes('ordersRequestSeqRef'),
    'OrdersTab must guard fetchOrders/loadMoreOrders with request sequence counter',
  );
});

test('OrderListPanel checks hasMoreServerPages before showing end-of-list and renders load-more button', () => {
  assert.ok(
    orderListPanelSrc.includes('hasMoreClient || Boolean(hasMoreServerPages)'),
    'OrderListPanel footer must include hasMoreServerPages in hasMore check',
  );
  assert.ok(
    orderListPanelSrc.includes('btn-load-more-orders'),
    'OrderListPanel must render a load-more button when more orders are available',
  );
  assert.ok(
    orderListPanelSrc.includes('Đã hiển thị tất cả {filteredOrders.length} đơn hàng'),
    'OrderListPanel must keep the end-of-list text only for the exhausted branch',
  );
});
