const db = require('../config/database');
const { normalizeDocumentType } = require('../utils/validators');
const { parseDocumentDetails } = require('../utils/documentDetails');
const {
  registryDetailsMatch
} = require('../utils/registryCollectionRules');

async function findRegistryMatch(documentNumber, itemType, options = {}) {
  if (!documentNumber || !itemType) {
    return null;
  }

  const documentType = normalizeDocumentType(itemType);
  const collectionId = options.collectionId ? Number(options.collectionId) : null;

  const query = db('people_registry as pr')
    .leftJoin('registry_collections as rc', 'rc.id', 'pr.collection_id')
    .select(
      'pr.*',
      'rc.name as collection_name',
      'rc.id as collection_id',
      'rc.item_type as collection_item_type',
      'rc.document_number_max_length',
      'rc.document_number_charset',
      'rc.requires_passport_expiry',
      'rc.requires_driving_categories',
      'rc.requires_bank_account_number',
      'rc.bank_account_number_max_length'
    )
    .where({
      'pr.document_number': documentNumber,
      'pr.document_type': documentType
    });

  const expectedDetails = options.documentDetails
    ? parseDocumentDetails(options.documentDetails)
    : {};

  if (collectionId) {
    const entry = await query.andWhere('pr.collection_id', collectionId).first();
    if (!entry) {
      return null;
    }
    return registryDetailsMatch(
      documentType,
      expectedDetails,
      parseDocumentDetails(entry.document_details),
      entry
    )
      ? entry
      : null;
  }

  const matches = (await query.limit(10)).filter((entry) => {
    return registryDetailsMatch(
      documentType,
      expectedDetails,
      parseDocumentDetails(entry.document_details),
      entry
    );
  });

  if (matches.length !== 1) {
    return null;
  }

  return matches[0];
}

module.exports = {
  findRegistryMatch
};
