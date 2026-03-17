const fs = require('fs');
const path = require('path');
const sharp = require('sharp');

const serverRoot = path.resolve(__dirname, '..');
const uploadsRoot = path.resolve(serverRoot, process.env.UPLOADS_DIR || './uploads');

function normalizeStoredPath(storedPath) {
  return String(storedPath || '')
    .trim()
    .replace(/\\/g, '/')
    .replace(/^\/+/, '');
}

function resolveStoredPhotoPath(storedPath) {
  const normalized = normalizeStoredPath(storedPath);
  if (!normalized) {
    return null;
  }

  return path.resolve(serverRoot, normalized);
}

function buildBlurredPhotoPath(storedPath) {
  const normalized = normalizeStoredPath(storedPath);
  if (!normalized) {
    return null;
  }

  const parsed = path.posix.parse(normalized);
  const segments = parsed.dir.split('/').filter(Boolean);
  const uploadsIndex = segments.indexOf('uploads');
  const relativeSegments = uploadsIndex >= 0 ? segments.slice(uploadsIndex + 1) : segments;

  return path.posix.join(
    'uploads',
    'public-blur',
    ...relativeSegments,
    `${parsed.name}-public.webp`
  );
}

async function ensurePublicBlurPhoto(storedPath) {
  const sourcePath = resolveStoredPhotoPath(storedPath);
  const blurredStoredPath = buildBlurredPhotoPath(storedPath);

  if (!sourcePath || !blurredStoredPath || !fs.existsSync(sourcePath)) {
    return null;
  }

  const blurredAbsolutePath = path.resolve(serverRoot, blurredStoredPath);
  if (fs.existsSync(blurredAbsolutePath)) {
    return {
      absolutePath: blurredAbsolutePath,
      publicPath: `/${normalizeStoredPath(blurredStoredPath)}`
    };
  }

  fs.mkdirSync(path.dirname(blurredAbsolutePath), { recursive: true });

  await sharp(sourcePath)
    .rotate()
    .resize({ width: 1200, withoutEnlargement: true })
    .blur(28)
    .modulate({ brightness: 0.92, saturation: 0.85 })
    .webp({ quality: 58 })
    .toFile(blurredAbsolutePath);

  return {
    absolutePath: blurredAbsolutePath,
    publicPath: `/${normalizeStoredPath(blurredStoredPath)}`
  };
}

module.exports = {
  uploadsRoot,
  resolveStoredPhotoPath,
  ensurePublicBlurPhoto
};
