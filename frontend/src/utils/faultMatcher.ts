import type { RepairServiceCatalogItem } from '../types/quotation';

export interface MatchedCatalogFault {
  catalogId: string | null;
  label: string;
  severity: string;
  quantity: number;
  unitPrice: number;
  adjustmentNote: string;
}

/**
 * Chuẩn hóa tiếng Việt không dấu, chữ thường, gộp khoảng trắng thừa
 * để bắt được lỗi gõ nhầm phổ biến của kỹ thuật viên (VD: "hổng relay", "phù tự", "cống suất sống").
 */
export function normalizeVietnameseText(input?: string | null): string {
  if (!input) return '';
  return input
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export function splitKeywordTags(csv?: string | null): string[] {
  if (!csv) return [];
  const seen = new Set<string>();
  const result: string[] = [];
  for (const part of csv.split(',')) {
    const trimmed = part.trim().replace(/\s+/g, ' ');
    if (!trimmed) continue;
    const key = trimmed.toLowerCase();
    if (!seen.has(key)) {
      seen.add(key);
      result.push(trimmed);
    }
  }
  return result;
}

export function joinKeywordTags(tags: string[]): string {
  return tags
    .map((t) => t.trim())
    .filter(Boolean)
    .join(', ');
}

export function formatCurrencyInput(value: number | string | null | undefined): string {
  if (value === null || value === undefined || value === '') return '';
  const numeric =
    typeof value === 'number'
      ? Math.max(0, Math.round(value))
      : Number(String(value).replace(/[^\d]/g, ''));
  if (!Number.isFinite(numeric)) return '';
  return new Intl.NumberFormat('vi-VN').format(numeric);
}

export function parseCurrencyInput(raw: string): number {
  const digitsOnly = raw.replace(/[^\d]/g, '');
  if (!digitsOnly) return 0;
  const parsed = Number(digitsOnly);
  return Number.isFinite(parsed) ? parsed : 0;
}

/**
 * Nhận diện dải công suất từ tên máy biến tần (VD: "KSTAR 5kw" -> LT_10KW,
 * "Sungrow SG33CX" -> 10_50KW, "Kaco 92kw" / "Huawei 110KTL-M0" -> GT_50KW).
 */
export function detectPowerTierFromDeviceName(
  deviceName?: string | null
): 'LT_10KW' | '10_50KW' | 'GT_50KW' | 'ALL' {
  if (!deviceName) return 'ALL';
  const lower = deviceName.toLowerCase();

  let kw: number | null = null;

  // 1. Dạng "92kw", "5.5 kw", "110ktl"
  const kwMatch = lower.match(/(\d+(?:[.,]\d+)?)\s*(?:kw|ktl)\b/);
  if (kwMatch) {
    kw = parseFloat(kwMatch[1].replace(',', '.'));
  } else {
    // 2. Dạng "5000tl", "6000w" (>= 1000W)
    const wattMatch = lower.match(/\b(\d{4,6})\s*(?:w|tl)\b/);
    if (wattMatch) {
      kw = parseFloat(wattMatch[1]) / 1000;
    } else {
      // 3. Dạng "SG110CX", "SG33CX", "SUN2000-50KTL"
      const modelMatch = lower.match(/(?:sg|sun2000[-\s]*)(\d{1,3})(?:cx|ktl|tl)?\b/);
      if (modelMatch) {
        kw = parseFloat(modelMatch[1]);
      }
    }
  }

  if (kw === null || !Number.isFinite(kw) || kw <= 0) return 'ALL';
  if (kw < 10) return 'LT_10KW';
  if (kw <= 50) return '10_50KW';
  return 'GT_50KW';
}

const BENIGN_STATUS_PATTERNS = [
  /^cong suat (vao va ra |vao ra )?song$/,
  /^kiem tra cong suat song$/,
  /^kich mem deu( ba pha| 3 pha)?$/,
  /^may hoat dong tot$/,
];

function isBenignClause(normalizedClause: string): boolean {
  if (!normalizedClause) return true;
  return BENIGN_STATUS_PATTERNS.some((rx) => rx.test(normalizedClause));
}

export function autoMatchFaultsFromInspectionText(
  rawText: string,
  deviceName: string | null | undefined,
  catalog: RepairServiceCatalogItem[]
): MatchedCatalogFault[] {
  const cleaned = (rawText || '').trim();
  if (!cleaned) return [];

  const detectedTier = detectPowerTierFromDeviceName(deviceName);
  const fullNormalized = normalizeVietnameseText(cleaned);

  const rawClauses = cleaned
    .split(/[,;.\n•|]+|\s+-\s+|^\s*-\s*/gm)
    .map((s) => s.trim())
    .filter((s) => s.length >= 3);

  const clauses = rawClauses.map((raw) => ({
    raw,
    norm: normalizeVietnameseText(raw),
  }));

  // Group matched catalog items by normalized name so specific powerTier overrides 'ALL'
  const matchedByNormName = new Map<
    string,
    { item: RepairServiceCatalogItem; specificity: number; matchedClauseIndices: Set<number> }
  >();
  const coveredClauseIndices = new Set<number>();

  for (const item of catalog) {
    if (!item.isActive || item.category === 'LABOR') continue;
    const itemTier = (item.powerTier || 'ALL').toUpperCase();
    if (itemTier !== 'ALL' && detectedTier !== 'ALL' && itemTier !== detectedTier) {
      continue;
    }
    if (itemTier !== 'ALL' && detectedTier === 'ALL') {
      // Nếu không xác định được công suất máy, chỉ lấy bảng giá chung 'ALL'
      continue;
    }

    const posKeywords = splitKeywordTags(item.keywords)
      .map((k) => normalizeVietnameseText(k))
      .filter(Boolean);
    const fallbackTerms =
      posKeywords.length > 0
        ? posKeywords
        : [item.name, ...(item.description ? item.description.split(/[,;.\n•|]+/) : [])]
            .map((k) => normalizeVietnameseText(k))
            .filter((k) => k.length >= 3);
    if (fallbackTerms.length === 0) continue;

    const negKeywords = splitKeywordTags(item.excludedKeywords)
      .map((k) => normalizeVietnameseText(k))
      .filter(Boolean);

    const hitClauseIndices = new Set<number>();

    if (clauses.length > 0) {
      clauses.forEach((cl, idx) => {
        if (!cl.norm) return;
        const hasNegInClause = negKeywords.some((nk) => cl.norm.includes(nk));
        if (hasNegInClause) return;
        const hasPosInClause = fallbackTerms.some((pk) => cl.norm.includes(pk));
        if (hasPosInClause) {
          hitClauseIndices.add(idx);
        }
      });
    } else {
      const hasNeg = negKeywords.some((nk) => fullNormalized.includes(nk));
      const hasPos = fallbackTerms.some((pk) => fullNormalized.includes(pk));
      if (hasPos && !hasNeg) {
        hitClauseIndices.add(0);
      }
    }

    if (hitClauseIndices.size > 0) {
      hitClauseIndices.forEach((i) => coveredClauseIndices.add(i));
      const specificity = itemTier !== 'ALL' ? 2 : 1;
      const nameKey = normalizeVietnameseText(item.name);
      const prev = matchedByNormName.get(nameKey);
      if (!prev || specificity > prev.specificity) {
        matchedByNormName.set(nameKey, {
          item,
          specificity,
          matchedClauseIndices: hitClauseIndices,
        });
      }
    }
  }

  const results: MatchedCatalogFault[] = [];
  for (const { item } of matchedByNormName.values()) {
    results.push({
      catalogId: item.id.startsWith('fallback-') ? null : item.id,
      label: item.name,
      severity: item.severity || 'MEDIUM',
      quantity: 1,
      unitPrice: Number(item.defaultPrice) || 0,
      adjustmentNote: item.description?.trim() || '',
    });
  }

  // Bổ sung các ý lỗi kỹ thuật chưa khớp từ khóa (bỏ qua các mệnh đề báo "sống / tốt")
  for (let i = 0; i < clauses.length && results.length < 8; i++) {
    if (coveredClauseIndices.has(i)) continue;
    const cl = clauses[i];
    if (isBenignClause(cl.norm)) continue;
    // Bỏ qua nếu mệnh đề này đã rơi vào từ khóa loại trừ (VD: "công suất sống")
    if (/\bsong\b|\btot\b|\bbinh thuong\b/.test(cl.norm) && !/\bchet\b|\bhong\b|\bloi\b|\bchay\b|\bno\b|\bphu\b|\bphong\b/.test(cl.norm)) {
      continue;
    }
    const label = cl.raw.charAt(0).toUpperCase() + cl.raw.slice(1);
    if (!results.some((r) => normalizeVietnameseText(r.label) === cl.norm)) {
      results.push({
        catalogId: null,
        label,
        severity: 'MEDIUM',
        quantity: 1,
        unitPrice: 0,
        adjustmentNote: '',
      });
    }
  }

  return results;
}
