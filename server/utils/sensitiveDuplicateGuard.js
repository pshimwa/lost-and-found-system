const { isSensitiveItemType } = require('./validators');

function buildSensitiveDuplicateError(scopeLabel, duplicateRow) {
  const reference = duplicateRow?.reference_code || `record #${duplicateRow?.id ?? '-'}`;
  const error = new Error(
    `A sensitive item with this document number already exists in ${scopeLabel} as ${reference}. Edit the existing record instead.`
  );
  error.statusCode = 409;
  error.referenceCode = duplicateRow?.reference_code || null;
  error.duplicateId = duplicateRow?.id || null;
  return error;
}

async function findSensitiveDuplicate(
  querySource,
  tableName,
  { itemType, documentNumber, excludeId = null, enabled = null }
) {
  const shouldCheck = enabled ?? isSensitiveItemType(itemType);
  if (!shouldCheck || !documentNumber) {
    return null;
  }

  const query = querySource(tableName)
    .select('id', 'reference_code', 'status')
    .where({
      item_type: String(itemType || '').toUpperCase(),
      document_number: String(documentNumber || '')
        .trim()
        .toUpperCase()
        .replace(/\s+/g, '')
    });

  if (tableName === 'found_cases') {
    query.whereNull('deleted_at');
  }

  if (excludeId !== null && excludeId !== undefined) {
    query.whereNot('id', Number(excludeId));
  }

  return query.first();
}

module.exports = {
  buildSensitiveDuplicateError,
  findSensitiveDuplicate
};
