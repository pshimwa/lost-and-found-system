const fs = require('fs');
const path = require('path');
const multer = require('multer');
const { v4: uuidv4 } = require('uuid');

const uploadsDir = process.env.UPLOADS_DIR || './uploads';
const maxFileSizeMb = Number(process.env.MAX_FILE_SIZE_MB || 5);
const allowedTypes = new Set(['image/jpeg', 'image/png', 'image/webp']);

const storage = multer.diskStorage({
  destination(_req, _file, cb) {
    const now = new Date();
    const year = String(now.getUTCFullYear());
    const month = String(now.getUTCMonth() + 1).padStart(2, '0');
    const finalPath = path.join(uploadsDir, year, month);
    fs.mkdirSync(finalPath, { recursive: true });
    cb(null, finalPath);
  },
  filename(_req, file, cb) {
    const ext = path.extname(file.originalname).toLowerCase() || '.jpg';
    cb(null, `${uuidv4()}${ext}`);
  }
});

function fileFilter(_req, file, cb) {
  if (!allowedTypes.has(file.mimetype)) {
    cb(new Error('Unsupported file type. Use JPG, PNG or WEBP.'));
    return;
  }
  cb(null, true);
}

const upload = multer({
  storage,
  fileFilter,
  limits: {
    fileSize: maxFileSizeMb * 1024 * 1024
  }
});

module.exports = {
  upload,
  uploadsDir
};
