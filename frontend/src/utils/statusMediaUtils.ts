export const MAX_STATUS_IMAGE_BYTES = 10 * 1024 * 1024; // 10 MB
export const MAX_STATUS_VIDEO_BYTES = 150 * 1024 * 1024; // 150 MB

export const STATUS_MEDIA_ACCEPT =
  'image/*,video/*,.jpg,.jpeg,.png,.gif,.webp,.heic,.heif,.mp4,.mov,.m4v,.webm,.avi,.mkv,.3gp';

const IMAGE_EXT_RE = /\.(jpg|jpeg|png|gif|webp|heic|heif)$/i;
const VIDEO_EXT_RE = /\.(mp4|mov|m4v|webm|avi|mkv|3gp)$/i;

export type StatusMediaValidationResult =
  | { ok: true; mediaType: 'IMAGE' | 'VIDEO' }
  | { ok: false; error: string };

export function validateStatusMediaFile(file: {
  name: string;
  type: string;
  size: number;
}): StatusMediaValidationResult {
  const mime = (file.type || '').toLowerCase();
  const isVideo = mime.startsWith('video/') || VIDEO_EXT_RE.test(file.name);
  const isImage = !isVideo && (mime.startsWith('image/') || IMAGE_EXT_RE.test(file.name));

  if (!isImage && !isVideo) {
    return {
      ok: false,
      error: `Bỏ qua "${file.name}": chỉ hỗ trợ tệp hình ảnh hoặc video`,
    };
  }

  if (isImage && file.size > MAX_STATUS_IMAGE_BYTES) {
    return {
      ok: false,
      error: `Ảnh "${file.name}" vượt quá dung lượng tối đa 10 MB`,
    };
  }

  if (isVideo && file.size > MAX_STATUS_VIDEO_BYTES) {
    return {
      ok: false,
      error: `Video "${file.name}" vượt quá dung lượng tối đa 150 MB`,
    };
  }

  return {
    ok: true,
    mediaType: isVideo ? 'VIDEO' : 'IMAGE',
  };
}

export function isVideoMediaItem(item?: {
  mediaType?: string | null;
  imageUrl?: string | null;
  fileUrl?: string | null;
  mediaUrl?: string | null;
} | null): boolean {
  if (!item) return false;
  const type = (item.mediaType || '').toLowerCase();
  if (type === 'video' || type.startsWith('video/')) {
    return true;
  }
  const url = item.imageUrl || item.fileUrl || item.mediaUrl || '';
  return VIDEO_EXT_RE.test(url.split('?')[0]);
}
