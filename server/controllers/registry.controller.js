const { Readable } = require('stream');
const csvParser = require('csv-parser');
const db = require('../config/database');
const { requireFields, sanitizePagination, normalizeDocumentType } = require('../utils/validators');
const { queueFoundCaseMatch } = require('../services/matchingQueueService');
const {
  normalizeDocumentNumber,
  validateSensitiveDocumentNumber,
  parseDocumentDetails,
  serializeDocumentDetails
} = require('../utils/documentDetails');
const {
  applyRegistryCollectionDataScope,
  canUserAccessRegistryCollection,
  hasElevatedCollectionAccess
} = require('../utils/registryCollectionAccess');
const {
  normalizeCollectionRules,
  normalizeRegistryEntryDocumentDetails,
  registryDetailsMatch,
  validateCollectionRuleConfig,
  validateDocumentNumberAgainstCollection,
  validateRegistryEntryDocumentDetails
} = require('../utils/registryCollectionRules');

async function getAccessibleCollection(collectionId, user, trx = db) {
  const collection = await trx('registry_collections').where({ id: collectionId }).first();
  if (!collection) {
    return null;
  }
  return (await canUserAccessRegistryCollection(collectionId, user, trx)) ? collection : null;
}

function registryStillMatchesFoundCase(foundCase, entry, collection) {
  return (
    normalizeDocumentNumber(foundCase.document_number) ===
      normalizeDocumentNumber(entry.document_number) &&
    normalizeDocumentType(foundCase.item_type) === normalizeDocumentType(entry.document_type) &&
    registryDetailsMatch(
      foundCase.item_type,
      parseDocumentDetails(foundCase.document_details),
      parseDocumentDetails(entry.document_details),
      collection
    )
  );
}

function shouldUseCollectionSpecificValidation(collection) {
  return Boolean(collection);
}

function validateRegistryDocumentNumber(documentType, documentNumber, collection) {
  if (shouldUseCollectionSpecificValidation(collection)) {
    return validateDocumentNumberAgainstCollection(documentNumber, collection);
  }
  return validateSensitiveDocumentNumber(documentType, documentNumber);
}

function enrichRegistryRow(row) {
  if (!row) {
    return row;
  }
  return {
    ...row,
    document_details: parseDocumentDetails(row.document_details),
    collection_rules: normalizeCollectionRules(row, row.collection_item_type || row.document_type)
  };
}

async function listRegistry(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const search = String(req.query.q || '').trim();
    const elevatedAccess = hasElevatedCollectionAccess(req.user);

    const query = db('people_registry as pr')
      .leftJoin('registry_collections as rc', 'rc.id', 'pr.collection_id')
      .select(
        'pr.*',
        'rc.name as collection_name',
        'rc.item_type as collection_item_type',
        'rc.document_number_max_length',
        'rc.document_number_charset',
        'rc.requires_passport_expiry',
        'rc.requires_driving_categories',
        'rc.requires_bank_account_number',
        'rc.bank_account_number_max_length'
      );

    if (req.query.collection_id) {
      const collectionId = Number(req.query.collection_id);
      const collection = await getAccessibleCollection(collectionId, req.user);
      if (!collection) {
        return res.status(403).json({ message: 'You do not have access to this collection data' });
      }
      query.where('pr.collection_id', collectionId);
    } else if (!elevatedAccess) {
      await applyRegistryCollectionDataScope(query, req.user, { collectionAlias: 'rc' });
    }

    if (req.query.document_number) {
      query.where('pr.document_number', 'like', `%${req.query.document_number}%`);
    }

    if (req.query.full_name) {
      query.where('pr.full_name', 'like', `%${req.query.full_name}%`);
    }

    if (req.query.document_type) {
      query.where('pr.document_type', normalizeDocumentType(req.query.document_type));
    }

    if (search) {
      query.andWhere((builder) => {
        builder
          .where('pr.full_name', 'like', `%${search}%`)
          .orWhere('pr.document_number', 'like', `%${search}%`)
          .orWhere('pr.phone', 'like', `%${search}%`)
          .orWhere('pr.email', 'like', `%${search}%`)
          .orWhere('rc.name', 'like', `%${search}%`);
      });
    }

    const countQuery = query.clone().clearSelect().count({ count: '*' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('pr.created_at', 'desc')
      .limit(pagination.pageSize)
      .offset(pagination.offset);

    const [countRow, rows] = await Promise.all([countQuery, rowsQuery]);

    return res.json({
      data: rows.map(enrichRegistryRow),
      meta: {
        page: pagination.page,
        pageSize: pagination.pageSize,
        total: Number(countRow.count || 0)
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to list registry', error: error.message });
  }
}

async function createRegistryEntry(req, res) {
  try {
    const required = requireFields(req.body, ['document_number', 'document_type', 'full_name', 'phone', 'collection_id']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const collectionId = Number(req.body.collection_id);
    const collection = await getAccessibleCollection(collectionId, req.user);
    if (!collection) {
      return res.status(400).json({ message: 'Collection not found' });
    }

    const documentType = normalizeDocumentType(req.body.document_type || collection.item_type);
    if (documentType !== collection.item_type) {
      return res.status(400).json({
        message: `Document type must match the collection type (${collection.item_type})`
      });
    }
    const collectionRules = normalizeCollectionRules(collection);
    const configErrors = validateCollectionRuleConfig(collectionRules);
    if (configErrors.length > 0) {
      return res.status(400).json({
        message: 'This collection has invalid rule settings',
        errors: configErrors
      });
    }

    const normalizedDocumentDetails = normalizeRegistryEntryDocumentDetails(documentType, req.body);

    const payload = {
      document_number: String(req.body.document_number).trim(),
      document_type: documentType,
      full_name: req.body.full_name,
      phone: req.body.phone,
      email: req.body.email || null,
      document_details: serializeDocumentDetails(normalizedDocumentDetails),
      registered_by: req.user.id,
      collection_id: collectionId,
      source: req.body.source || 'MANUAL',
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    };

    const documentValidation = validateRegistryDocumentNumber(
      payload.document_type,
      payload.document_number,
      collection
    );
    if (!documentValidation.ok) {
      return res.status(400).json({ message: documentValidation.message });
    }

    const missingDocumentFields = validateRegistryEntryDocumentDetails(
      payload.document_type,
      normalizedDocumentDetails,
      collection
    );
    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: `Missing required registry entry fields: ${missingDocumentFields.join(', ')}`,
        missing: missingDocumentFields
      });
    }

    const exists = await db('people_registry')
      .where({
        collection_id: collectionId,
        document_number: payload.document_number,
        document_type: payload.document_type
      })
      .first();

    if (exists) {
      return res.status(409).json({ message: 'Registry entry already exists', entry: exists });
    }

    const insertResult = await db('people_registry').insert(payload);
    const entryId = Array.isArray(insertResult) ? insertResult[0] : insertResult;
    const entry = await db('people_registry').where({ id: entryId }).first();

    if (req.audit) {
      await req.audit({
        action: 'REGISTRY_ADDED',
        details: {
          registry_id: entryId,
          document_type: payload.document_type
        }
      });
    }

    return res.status(201).json(enrichRegistryRow(entry));
  } catch (error) {
    return res.status(500).json({ message: 'Failed to create registry entry', error: error.message });
  }
}

async function updateRegistryEntry(req, res) {
  try {
    const entryId = Number(req.params.id);
    const existing = await db('people_registry as pr')
      .leftJoin('registry_collections as rc', 'rc.id', 'pr.collection_id')
      .select(
        'pr.*',
        'rc.created_by as collection_created_by',
        'rc.item_type as collection_item_type',
        'rc.document_number_max_length',
        'rc.document_number_charset',
        'rc.requires_passport_expiry',
        'rc.requires_driving_categories',
        'rc.requires_bank_account_number',
        'rc.bank_account_number_max_length'
      )
      .where('pr.id', entryId)
      .first();
    if (!existing) {
      return res.status(404).json({ message: 'Registry entry not found' });
    }

    const canAccessCollection = await canUserAccessRegistryCollection(
      existing.collection_id,
      req.user
    );
    if (!canAccessCollection && !hasElevatedCollectionAccess(req.user)) {
      return res.status(403).json({ message: 'You do not have access to this collection data' });
    }

    const updatePayload = {
      updated_at: new Date().toISOString()
    };

    const allowed = ['document_number', 'document_type', 'full_name', 'phone', 'email'];
    for (const field of allowed) {
      if (req.body[field] !== undefined) {
        updatePayload[field] = field === 'document_type' ? normalizeDocumentType(req.body[field]) : req.body[field];
      }
    }

    const nextDocumentType = updatePayload.document_type ?? existing.document_type;
    const documentDetailPayload = {
      document_details: req.body.document_details ?? existing.document_details
    };
    if (req.body.expiry_date !== undefined) {
      documentDetailPayload.expiry_date = req.body.expiry_date;
    }
    if (req.body.categories !== undefined) {
      documentDetailPayload.categories = req.body.categories;
    }
    if (req.body.bank_account_number !== undefined) {
      documentDetailPayload.bank_account_number = req.body.bank_account_number;
    }
    if (req.body.institution_name !== undefined) {
      documentDetailPayload.institution_name = req.body.institution_name;
    }

    const nextDocumentDetails = normalizeRegistryEntryDocumentDetails(
      nextDocumentType,
      documentDetailPayload
    );
    updatePayload.document_details = serializeDocumentDetails(nextDocumentDetails);

    const nextDocumentNumber = updatePayload.document_number ?? existing.document_number;
    const documentValidation = validateRegistryDocumentNumber(
      nextDocumentType,
      nextDocumentNumber,
      existing
    );
    if (!documentValidation.ok) {
      return res.status(400).json({ message: documentValidation.message });
    }
    const missingDocumentFields = validateRegistryEntryDocumentDetails(
      nextDocumentType,
      nextDocumentDetails,
      existing
    );
    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: `Missing required registry entry fields: ${missingDocumentFields.join(', ')}`,
        missing: missingDocumentFields
      });
    }
    const duplicate = await db('people_registry')
      .where({
        collection_id: existing.collection_id,
        document_number: nextDocumentNumber,
        document_type: nextDocumentType
      })
      .whereNot({ id: entryId })
      .first();

    if (duplicate) {
      return res.status(409).json({ message: 'Registry entry already exists', entry: duplicate });
    }

    const resetCaseIds = [];

    await db.transaction(async (trx) => {
      await trx('people_registry').where({ id: entryId }).update(updatePayload);

      const affectedCases = await trx('found_cases')
        .select('id', 'item_type', 'document_number', 'document_details')
        .where({ matched_person_id: entryId })
        .whereNull('deleted_at')
        .whereIn('status', ['MATCHED', 'NOTIFIED']);

      const staleMatches = affectedCases.filter(
        (foundCase) => !registryStillMatchesFoundCase(
          foundCase,
          {
            document_number: nextDocumentNumber,
            document_type: nextDocumentType,
            document_details: updatePayload.document_details
          },
          existing
        )
      );

      if (staleMatches.length > 0) {
        resetCaseIds.push(...staleMatches.map((row) => row.id));

        await trx('found_cases')
          .whereIn(
            'id',
            staleMatches.map((row) => row.id)
          )
          .update({
            matched_person_id: null,
            status: 'UNMATCHED',
            last_notified_details: null,
            updated_at: new Date().toISOString()
          });

        for (const caseId of resetCaseIds) {
          await trx('audit_log').insert({
            user_id: req.user?.id ?? null,
            case_id: caseId,
            action: 'REGISTRY_MATCH_REMOVED',
            details: JSON.stringify({
              registry_id: entryId,
              reason: 'Registry entry updated and no longer matches'
            }),
            ip_address: req.ip || null,
            timestamp: new Date().toISOString()
          });
        }
      }
    });

    for (const caseId of resetCaseIds) {
      queueFoundCaseMatch(caseId);
    }

    if (req.audit) {
      await req.audit({
        action: 'REGISTRY_UPDATED',
        details: {
          registry_id: entryId,
          fields: Object.keys(updatePayload),
          stale_match_case_ids: resetCaseIds
        }
      });
    }

    const updated = await db('people_registry').where({ id: entryId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update registry entry', error: error.message });
  }
}

async function deleteRegistryEntry(req, res) {
  try {
    const entryId = Number(req.params.id);
    const existing = await db('people_registry as pr')
      .leftJoin('registry_collections as rc', 'rc.id', 'pr.collection_id')
      .select('pr.*', 'rc.created_by as collection_created_by')
      .where('pr.id', entryId)
      .first();

    if (!existing) {
      return res.status(404).json({ message: 'Registry entry not found' });
    }

    const isElevated = hasElevatedCollectionAccess(req.user);
    const canAccessCollection = await canUserAccessRegistryCollection(existing.collection_id, req.user);
    if (!isElevated && !canAccessCollection) {
      return res.status(403).json({ message: 'You do not have access to this collection data' });
    }
    if (!isElevated && String(existing.source || '').toUpperCase() !== 'MANUAL') {
      return res.status(400).json({
        message: 'Only admin or supervisor can permanently delete imported registry entries'
      });
    }

    const rematchCaseIds = [];

    await db.transaction(async (trx) => {
      const affectedCases = await trx('found_cases')
        .select('id')
        .where({ matched_person_id: entryId })
        .whereNull('deleted_at')
        .whereIn('status', ['MATCHED', 'NOTIFIED']);

      if (affectedCases.length > 0) {
        rematchCaseIds.push(...affectedCases.map((row) => row.id));
        await trx('found_cases')
          .whereIn(
            'id',
            affectedCases.map((row) => row.id)
          )
          .update({
            matched_person_id: null,
            status: 'UNMATCHED',
            last_notified_details: null,
            updated_at: new Date().toISOString()
          });

        for (const caseId of rematchCaseIds) {
          await trx('audit_log').insert({
            user_id: req.user?.id ?? null,
            case_id: caseId,
            action: 'REGISTRY_MATCH_REMOVED',
            details: JSON.stringify({
              registry_id: entryId,
              reason: 'Registry entry deleted'
            }),
            ip_address: req.ip || null,
            timestamp: new Date().toISOString()
          });
        }
      }

      await trx('people_registry').where({ id: entryId }).del();
    });

    for (const caseId of rematchCaseIds) {
      queueFoundCaseMatch(caseId);
    }

    if (req.audit) {
      await req.audit({
        action: 'REGISTRY_DELETED',
        details: {
          registry_id: entryId,
          document_type: existing.document_type,
          document_number: existing.document_number,
          source: existing.source,
          rematched_case_ids: rematchCaseIds
        }
      });
    }

    return res.json({
      deleted: true,
      id: entryId,
      full_name: existing.full_name
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete registry entry', error: error.message });
  }
}

function parseCsvBuffer(buffer) {
  return new Promise((resolve, reject) => {
    const rows = [];
    Readable.from(buffer)
      .pipe(csvParser())
      .on('data', (row) => rows.push(row))
      .on('end', () => resolve(rows))
      .on('error', (err) => reject(err));
  });
}

async function importRegistry(req, res) {
  try {
    const collectionId = Number(req.body.collection_id || req.query.collection_id);
    if (!collectionId) {
      return res.status(400).json({ message: 'collection_id is required for import' });
    }
    const collection = await getAccessibleCollection(collectionId, req.user);
    if (!collection) {
      return res.status(400).json({ message: 'Collection not found' });
    }

    let rows = [];

    if (req.file?.buffer) {
      rows = await parseCsvBuffer(req.file.buffer);
    } else if (Array.isArray(req.body.records)) {
      rows = req.body.records;
    } else {
      return res.status(400).json({ message: 'Provide CSV file in field "file" or JSON body.records' });
    }

    let added = 0;
    let duplicates = 0;
    const errors = [];

    for (let i = 0; i < rows.length; i += 1) {
      const row = rows[i];
      const payload = {
        document_number: row.document_number?.trim(),
        document_type: normalizeDocumentType(row.document_type || collection.item_type),
        full_name: row.full_name,
        phone: row.phone,
        email: row.email || null,
        collection_id: collectionId,
        source: 'BULK_IMPORT',
        registered_by: req.user.id,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      };

      const required = requireFields(payload, ['document_number', 'document_type', 'full_name', 'phone']);
      if (!required.ok) {
        errors.push({ row: i + 1, error: `Missing fields: ${required.missing.join(', ')}` });
        continue;
      }

      if (payload.document_type !== collection.item_type) {
        errors.push({
          row: i + 1,
          error: `document_type must match the collection type (${collection.item_type})`
        });
        continue;
      }

      const documentValidation = validateRegistryDocumentNumber(
        payload.document_type,
        payload.document_number,
        collection
      );
      if (!documentValidation.ok) {
        errors.push({
          row: i + 1,
          error: documentValidation.message
        });
        continue;
      }

      const normalizedDocumentDetails = normalizeRegistryEntryDocumentDetails(payload.document_type, row);
      const missingDocumentFields = validateRegistryEntryDocumentDetails(
        payload.document_type,
        normalizedDocumentDetails,
        collection
      );
      if (missingDocumentFields.length > 0) {
        errors.push({
          row: i + 1,
          error: `Missing fields: ${missingDocumentFields.join(', ')}`
        });
        continue;
      }

      const exists = await db('people_registry')
        .where({
          collection_id: collectionId,
          document_number: payload.document_number,
          document_type: payload.document_type
        })
        .first();

      if (exists) {
        duplicates += 1;
        continue;
      }

      await db('people_registry').insert({
        ...payload,
        document_details: serializeDocumentDetails(normalizedDocumentDetails)
      });
      added += 1;
    }

    if (req.audit) {
      await req.audit({
        action: 'REGISTRY_BULK_IMPORT',
        details: {
          total_rows: rows.length,
          added,
          duplicates,
          errors: errors.length
        }
      });
    }

    return res.json({
      total_rows: rows.length,
      added,
      duplicates,
      errors
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to import registry', error: error.message });
  }
}

module.exports = {
  listRegistry,
  createRegistryEntry,
  updateRegistryEntry,
  deleteRegistryEntry,
  importRegistry
};
