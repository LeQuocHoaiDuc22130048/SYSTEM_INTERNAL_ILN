const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require('typescript');

function loadTsModule(filePath) {
  const source = fs.readFileSync(filePath, 'utf8');
  const transpiled = ts.transpileModule(source, {
    compilerOptions: {
      module: ts.ModuleKind.CommonJS,
      target: ts.ScriptTarget.ES2020,
    },
  }).outputText;
  const mod = { exports: {} };
  const fn = new Function('exports', 'require', 'module', transpiled);
  fn(mod.exports, require, mod);
  return mod.exports;
}

const matcher = loadTsModule(path.join(__dirname, '..', 'src', 'utils', 'faultMatcher.ts'));

const SAMPLE_CATALOG = [
  {
    id: 'cat-igbt-all',
    code: 'ERR-IGBT-POWER',
    name: 'Hỏng công suất IGBT',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'CRITICAL',
    defaultPrice: 2500000,
    unit: 'Bộ',
    keywords: 'chết công suất, hỏng công suất, nổ igbt',
    excludedKeywords: 'công suất sống, công suất vào và ra sống, igbt sống',
    isActive: true,
    sortOrder: 10,
  },
  {
    id: 'cat-igbt-gt50',
    code: 'ERR-IGBT-GT50',
    name: 'Hỏng công suất IGBT',
    category: 'TECHNICAL_FAULT',
    powerTier: 'GT_50KW',
    severity: 'CRITICAL',
    defaultPrice: 4800000,
    unit: 'Bộ',
    keywords: 'chết công suất, hỏng công suất, nổ igbt',
    excludedKeywords: 'công suất sống, công suất vào và ra sống',
    isActive: true,
    sortOrder: 11,
  },
  {
    id: 'cat-relay',
    code: 'ERR-RELAY',
    name: 'Hỏng relay đóng ngắt AC/DC',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'MEDIUM',
    defaultPrice: 750000,
    unit: 'Cụm',
    keywords: 'hỏng relay, cháy relay, hổng relay',
    excludedKeywords: 'relay sống',
    isActive: true,
    sortOrder: 20,
  },
  {
    id: 'cat-cap',
    code: 'ERR-CAP',
    name: 'Phồng / nổ tụ lọc nguồn DC Bus',
    category: 'TECHNICAL_FAULT',
    powerTier: 'ALL',
    severity: 'MEDIUM',
    defaultPrice: 850000,
    unit: 'Bộ',
    keywords: 'phồng tụ, phù tụ, nổ tụ',
    excludedKeywords: 'tụ tốt',
    isActive: true,
    sortOrder: 30,
  },
];

// 1. Negative keywords prevent false positive on "cống suất sống" while catching typos "phù tự", "hổng relay"
const res1 = matcher.autoMatchFaultsFromInspectionText(
  'cống suất sống, kiểm tra bị phù tự và hổng relay',
  'KSTAR 5kw',
  SAMPLE_CATALOG
);
assert.equal(res1.some((f) => f.label.includes('IGBT')), false, 'Must not falsely match IGBT when power stage is alive');
assert.equal(res1.some((f) => f.catalogId === 'cat-cap' && f.unitPrice === 850000), true, 'Must match "phù tự" via accent normalization to "phu tu"');
assert.equal(res1.some((f) => f.catalogId === 'cat-relay' && f.unitPrice === 750000), true, 'Must match "hổng relay" via accent normalization');

// 2. Power tier specificity: 92kW inverter selects GT_50KW price (4.800.000) instead of ALL (2.500.000)
assert.equal(matcher.detectPowerTierFromDeviceName('Kaco 92kw'), 'GT_50KW');
assert.equal(matcher.detectPowerTierFromDeviceName('Huawei 110KTL-M0'), 'GT_50KW');
assert.equal(matcher.detectPowerTierFromDeviceName('KSTAR 5kw'), 'LT_10KW');
assert.equal(matcher.detectPowerTierFromDeviceName('Sungrow SG33CX'), '10_50KW');

const res2 = matcher.autoMatchFaultsFromInspectionText(
  'kiểm tra chết công suất, hỏng relay',
  'Kaco 92kw',
  SAMPLE_CATALOG
);
const igbtMatch = res2.find((f) => f.label === 'Hỏng công suất IGBT');
assert.ok(igbtMatch, 'Must match IGBT fault');
assert.equal(igbtMatch.catalogId, 'cat-igbt-gt50');
assert.equal(igbtMatch.unitPrice, 4800000);

// 3. Currency formatting helpers
assert.equal(matcher.formatCurrencyInput(2500000), '2.500.000');
assert.equal(matcher.parseCurrencyInput('2.500.000 đ'), 2500000);

console.log('fault-matcher.test.cjs: ALL TESTS PASSED');
