const { Readable } = require('stream');
const csvParser = require('csv-parser');
const db = require('../config/database');
const { requireFields, sanitizePagination, normalizeDocumentType } = require('../utils/validators');

async function listRegistry(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('people_registry').select('*');

    if (req.query.document_number) {
      query.where('document_number', 'like', `%${req.query.document_number}%`);
    }

    if (req.query.full_name) {
      query.where('full_name', 'like', `%${req.query.full_name}%`);
    }

    if (req.query.document_type) {
      query.where('document_type', normalizeDocumentType(req.query.document_type));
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

    await db('people_registry').where({ id: entryId }).update(updatePayload);

    if (req.audit) {
      await req.audit({
        action: 'REGISTRY_UPDATED',
        details: {
          registry_id: entryId,
          fields: Object.keys(updatePayload)
        }
      });
    }

    const updated = await db('people_registry').where({ id: entryId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update registry entry', error: error.message });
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
  importRegistry
};
