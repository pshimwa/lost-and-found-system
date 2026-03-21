const { Readable } = require('stream');
const csvParser = require('csv-parser');
const db = require('../config/database');
const { requireFields, sanitizePagination, normalizeDocumentType } = require('../utils/validators');
const { queueFoundCaseMatch } = require('../services/matchingQueueService');
const { normalizeDocumentNumber, validateSensitiveDocumentNumber } = require('../utils/documentDetails');

function registryStillMatchesFoundCase(foundCase, documentNumber, documentType) {
  return (
    normalizeDocumentNumber(foundCase.document_number) ===
      normalizeDocumentNumber(documentNumber) &&
    normalizeDocumentType(foundCase.item_type) === normalizeDocumentType(documentType)
  );
}

async function listRegistry(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('people_registry').select('*');
    const search = String(req.query.q || '').trim();

    if (req.query.document_number) {
      query.where('document_number', 'like', `%${req.query.document_number}%`);
    }

    if (req.query.full_name) {
      query.where('full_name', 'like', `%${req.query.full_name}%`);
    }

    if (req.query.document_type) {
      query.where('document_type', normalizeDocumentType(req.query.document_type));
    }

    if (search) {
      query.andWhere((builder) => {
        builder
          .where('full_name', 'like', `%${search}%`)
          .orWhere('document_number', 'like', `%${search}%`)
          .orWhere('phone', 'like', `%${search}%`)
          .orWhere('email', 'like', `%${search}%`)
          .orWhere('source', 'like', `%${search}%`);
      });
    }

    const countQuery = query.clone().clearSelect().count({ count: '*' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('created_at', 'desc')
      .limit(pagination.pageSize)
      .offset(pagination.offset);

    const [countRow, rows] = await Promise.all([countQuery, rowsQuery]);

    return res.json({
      data: rows,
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
    const required = requireFields(req.body, ['document_number', 'document_type', 'full_name', 'phone']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const payload = {
      document_number: String(req.body.document_number).trim(),
      document_type: normalizeDocumentType(req.body.document_type),
      full_name: req.body.full_name,
      phone: req.body.phone,
      email: req.body.email || null,
      registered_by: req.user.id,
      source: req.body.source || 'MANUAL',
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    };

    const documentValidation = validateSensitiveDocumentNumber(
      payload.document_type,
      payload.document_number
    );
    if (!documentValidation.ok) {
      return res.status(400).json({ message: documentValidation.message });
    }

    const exists = await db('people_registry')
      .where({ document_number: payload.document_number, document_type: payload.document_type })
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

    return res.status(201).json(entry);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to create registry entry', error: error.message });
  }
}

async function updateRegistryEntry(req, res) {
  try {
    const entryId = Number(req.params.id);
    const existing = await db('people_registry').where({ id: entryId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'Registry entry not found' });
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

    const nextDocumentNumber = updatePayload.document_number ?? existing.document_number;
    const nextDocumentType = updatePayload.document_type ?? existing.document_type;
    const documentValidation = validateSensitiveDocumentNumber(
      nextDocumentType,
      nextDocumentNumber
    );
    if (!documentValidation.ok) {
      return res.status(400).json({ message: documentValidation.message });
    }
    const duplicate = await db('people_registry')
      .where({ document_number: nextDocumentNumber, document_type: nextDocumentType })
      .whereNot({ id: entryId })
      .first();

    if (duplicate) {
      return res.status(409).json({ message: 'Registry entry already exists', entry: duplicate });
    }

    const resetCaseIds = [];

    await db.transaction(async (trx) => {
      await trx('people_registry').where({ id: entryId }).update(updatePayload);

      const affectedCases = await trx('found_cases')
        .select('id', 'item_type', 'document_number')
        .where({ matched_person_id: entryId })
        .whereNull('deleted_at')
        .whereIn('status', ['MATCHED', 'NOTIFIED']);

      const staleMatches = affectedCases.filter(
        (foundCase) => !registryStillMatchesFoundCase(foundCase, nextDocumentNumber, nextDocumentType)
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
    const existing = await db('people_registry').where({ id: entryId }).first();

    if (!existing) {
      return res.status(404).json({ message: 'Registry entry not found' });
    }

    const isAdmin = String(req.user?.role || '').toUpperCase() === 'ADMIN';
    if (!isAdmin && String(existing.source || '').toUpperCase() !== 'MANUAL') {
      return res.status(400).json({
        message: 'Only admin can permanently delete imported registry entries'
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
        document_type: normalizeDocumentType(row.document_type),
        full_name: row.full_name,
        phone: row.phone,
        email: row.email || null,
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

      const exists = await db('people_registry')
        .where({
          document_number: payload.document_number,
          document_type: payload.document_type
        })
        .first();

      if (exists) {
        duplicates += 1;
        continue;
      }

      await db('people_registry').insert(payload);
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
