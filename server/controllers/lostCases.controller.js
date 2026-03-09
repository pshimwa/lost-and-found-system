const db = require('../config/database');
const { buildReferenceCode } = require('../utils/referenceCode');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const { queueLostCaseMatch } = require('../services/matchingQueueService');

async function getLostCaseByIdInternal(lostCaseId) {
  return db('lost_cases as lc')
    .leftJoin('found_cases as fc', 'fc.id', 'lc.matched_found_case_id')
    .leftJoin('users as creator', 'creator.id', 'lc.created_by')
    .select(
      'lc.*',
      'fc.reference_code as matched_found_reference',
      'fc.status as matched_found_status',
      'fc.title as matched_found_title',
      'creator.full_name as created_by_name'
    )
    .where('lc.id', lostCaseId)
    .first();
}

async function createLostCase(req, res) {
  try {
    const required = requireFields(req.body, [
      'category',
      'item_type',
      'title',
      'district',
      'sector',
      'reporter_name',
      'reporter_phone'
    ]);

    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const category = String(req.body.category).toUpperCase();
    const itemType = String(req.body.item_type).toUpperCase();
    const sensitive = isSensitiveItemType(itemType) || category === 'SENSITIVE_DOCUMENT';

    if (sensitive && !req.body.document_number) {
      return res.status(400).json({ message: 'document_number is required for sensitive lost-item reports' });
    }

    const insertResult = await db('lost_cases').insert({
      reference_code: 'PENDING',
      category,
      item_type: itemType,
      document_number: req.body.document_number || null,
      title: req.body.title,
      description: req.body.description || null,
      district: req.body.district,
      sector: req.body.sector,
      lost_date: req.body.lost_date || null,
      reporter_name: req.body.reporter_name,
      reporter_phone: req.body.reporter_phone,
      reporter_email: req.body.reporter_email || null,
      status: 'OPEN',
      created_by: req.user.id,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    });

    const lostCaseId = extractInsertId(insertResult);
    const referenceCode = buildReferenceCode(lostCaseId, new Date(), 'RWL');

    await db('lost_cases')
      .where({ id: lostCaseId })
      .update({
        reference_code: referenceCode,
        updated_at: new Date().toISOString()
      });

    if (req.audit) {
      await req.audit({
        action: 'LOST_CASE_CREATED',
        details: {
          lost_case_id: lostCaseId,
          reference_code: referenceCode,
          category,
          item_type: itemType
        }
      });
    }

    queueLostCaseMatch(lostCaseId);

    const lostCase = await getLostCaseByIdInternal(lostCaseId);
    return res.status(201).json({
      case: lostCase,
      matching_queued: true
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to create lost case', error: error.message });
  }
}

async function listLostCases(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('lost_cases as lc')
      .leftJoin('found_cases as fc', 'fc.id', 'lc.matched_found_case_id')
      .select(
        'lc.*',
        'fc.reference_code as matched_found_reference',
        'fc.status as matched_found_status'
      );

    if (req.query.status) {
      query.where('lc.status', req.query.status);
    }
    if (req.query.district) {
      query.where('lc.district', req.query.district);
    }
    if (req.query.sector) {
      query.where('lc.sector', req.query.sector);
    }
    if (req.query.item_type) {
      query.where('lc.item_type', req.query.item_type);
    }
    if (req.query.category) {
      query.where('lc.category', req.query.category);
    }

    if (req.user.role === 'STAFF' && req.user.district) {
      query.where('lc.district', req.user.district);
    }

    const filteredCountQuery = query.clone().clearSelect().count({ count: 'lc.id' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('lc.created_at', 'desc')
      .limit(pagination.pageSize)
      .offset(pagination.offset);

    const [countRow, rows] = await Promise.all([filteredCountQuery, rowsQuery]);
    return res.json({
      data: rows,
      meta: {
        page: pagination.page,
        pageSize: pagination.pageSize,
        total: Number(countRow?.count || 0)
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to list lost cases', error: error.message });
  }
}

async function getLostCaseById(req, res) {
  try {
    const lostCaseId = Number(req.params.id);
    const lostCase = await getLostCaseByIdInternal(lostCaseId);
    if (!lostCase) {
      return res.status(404).json({ message: 'Lost case not found' });
    }

    if (req.user.role === 'STAFF' && req.user.district && lostCase.district !== req.user.district) {
      return res.status(403).json({ message: 'Forbidden for this district' });
    }

    return res.json(lostCase);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to fetch lost case', error: error.message });
  }
}

async function uploadLostCasePhoto(req, res) {
  try {
    const lostCaseId = Number(req.params.id);
    const lostCase = await db('lost_cases').where({ id: lostCaseId }).first();
    if (!lostCase) {
      return res.status(404).json({ message: 'Lost case not found' });
    }

    if (!req.file) {
      return res.status(400).json({ message: 'No file uploaded. Expected field: photo' });
    }

    const relativePath = req.file.path.replace(/\\/g, '/');
    await db('lost_cases').where({ id: lostCaseId }).update({
      photo_path: relativePath,
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        action: 'LOST_CASE_PHOTO_UPLOADED',
        details: {
          lost_case_id: lostCaseId,
          path: relativePath
        }
      });
    }

    queueLostCaseMatch(lostCaseId);

    return res.status(201).json({
      lost_case_id: lostCaseId,
      photo_path: relativePath
    });
  } catch (error) {
    return res.status(500).json({ message: 'Lost case photo upload failed', error: error.message });
  }
}

module.exports = {
  createLostCase,
  listLostCases,
  getLostCaseById,
  uploadLostCasePhoto
};
