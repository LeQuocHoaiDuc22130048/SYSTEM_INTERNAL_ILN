import { readdirSync } from 'node:fs';
import { join, relative } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = process.cwd();
const testFiles = [];

function collect(dir, suffix) {
  let entries;
  try {
    entries = readdirSync(dir, { withFileTypes: true });
  } catch {
    return;
  }
  for (const entry of entries) {
    const full = join(dir, entry.name);
    if (entry.isDirectory()) {
      collect(full, suffix);
    } else if (entry.name.endsWith(suffix)) {
      testFiles.push(relative(root, full));
    }
  }
}

collect(join(root, 'tests'), '.test.cjs');
collect(join(root, 'src'), '.test.mjs');
testFiles.sort();

if (testFiles.length === 0) {
  console.log('No frontend test files found.');
  process.exit(0);
}

console.log(`Running ${testFiles.length} frontend test files...`);
const result = spawnSync(process.execPath, ['--test', ...testFiles], {
  cwd: root,
  stdio: 'inherit',
});
process.exit(result.status ?? 1);
