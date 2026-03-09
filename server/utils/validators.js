const { SENSITIVE_ITEM_TYPES } = require('./constants');

function isSensitiveItemType(itemType) {
  return SENSITIVE_ITEM_TYPES.has((itemType || '').toUpperCase());
}

function sanitizePagination(query) {
  const page = Math.max(1, Number(query.page || 1));
  const pageSize = Math.min(100, Math.max(1, Number(query.pageSize || 20)));
  return { page, pageSize, offset: (page - 1) * pageSize };
}

function requireFields(payload, fields) {
  const missing = fields.filter((field) => payload[field] === undefined || payload[field] === null || payload[field] === '');
  return {
    ok: missing.length === 0,
    missing
  };
}

function normalizeDocumentType(itemType) {
  const normalized = (itemType || '').toUpperCase();
  if (normalized === 'DRIVING_LICENSE') {
    return 'DRIVING_LICENCE';
  }
  if (normalized === 'NID') {
    return 'NATIONAL_ID';
  }
  return normalized;
}

module.exports = {
  isSensitiveItemType,
  sanitizePagination,
  requireFields,
  normalizeDocumentType
};
