const db = require('../config/database');
const { normalizeDocumentType } = require('../utils/validators');

async function findRegistryMatch(documentNumber, itemType) {
  if (!documentNumber || !itemType) {
    return null;
  }

  const documentType = normalizeDocumentType(itemType);

  return db('people_registry')
    .where({
      document_number: documentNumber,
      document_type: documentType
    })
    .first();
}

module.exports = {
  findRegistryMatch
};
