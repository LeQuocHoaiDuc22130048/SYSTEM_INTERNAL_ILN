import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import ts from 'typescript';

const utilsCode = ts.transpileModule(
  readFileSync(new URL('../utils/statusMediaUtils.ts', import.meta.url), 'utf8'),
  { compilerOptions: { module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 } },
).outputText;

const {
  MAX_STATUS_IMAGE_BYTES,
  MAX_STATUS_VIDEO_BYTES,
  validateStatusMediaFile,
  isVideoMediaItem,
} = await import(`data:text/javascript;base64,${Buffer.from(utilsCode).toString('base64')}`);

test('validateStatusMediaFile accepts valid images up to 10MB and videos up to 150MB', () => {
  assert.equal(MAX_STATUS_IMAGE_BYTES, 10 * 1024 * 1024);
  assert.equal(MAX_STATUS_VIDEO_BYTES, 150 * 1024 * 1024);

  const okImg = validateStatusMediaFile({
    name: 'board.jpg',
    type: 'image/jpeg',
    size: 2 * 1024 * 1024,
  });
  assert.deepEqual(okImg, { ok: true, mediaType: 'IMAGE' });

  const okVid = validateStatusMediaFile({
    name: 'run_test.mp4',
    type: 'video/mp4',
    size: 140 * 1024 * 1024,
  });
  assert.deepEqual(okVid, { ok: true, mediaType: 'VIDEO' });

  const okM4vByExt = validateStatusMediaFile({
    name: 'demo.M4V',
    type: '',
    size: 5 * 1024 * 1024,
  });
  assert.deepEqual(okM4vByExt, { ok: true, mediaType: 'VIDEO' });
});

test('validateStatusMediaFile rejects oversized images, oversized videos, and non-media files', () => {
  const bigImg = validateStatusMediaFile({
    name: 'huge.png',
    type: 'image/png',
    size: 11 * 1024 * 1024,
  });
  assert.equal(bigImg.ok, false);
  assert.match(bigImg.error, /10 MB/);

  const bigVid = validateStatusMediaFile({
    name: 'huge.mp4',
    type: 'video/mp4',
    size: 155 * 1024 * 1024,
  });
  assert.equal(bigVid.ok, false);
  assert.match(bigVid.error, /150 MB/);

  const pdf = validateStatusMediaFile({
    name: 'manual.pdf',
    type: 'application/pdf',
    size: 1024,
  });
  assert.equal(pdf.ok, false);
});

test('isVideoMediaItem recognizes VIDEO mediaType and video URL extensions', () => {
  assert.equal(isVideoMediaItem({ mediaType: 'VIDEO', imageUrl: '/api/v1/repair-media/abc' }), true);
  assert.equal(isVideoMediaItem({ mediaType: 'video/mp4', fileUrl: '/api/v1/repair-media/abc' }), true);
  assert.equal(isVideoMediaItem({ mediaType: 'IMAGE', imageUrl: '/api/v1/repair-media/clip.mov' }), true);
  assert.equal(isVideoMediaItem({ imageUrl: '/api/v1/repair-media/clip.m4v' }), true);
  assert.equal(isVideoMediaItem({ mediaType: 'IMAGE', imageUrl: '/api/v1/repair-media/photo.jpg' }), false);
});
