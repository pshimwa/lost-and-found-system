const path = require('path');
const db = require('../config/database');
const { findRegistryMatch } = require('../services/matchingService');
const { notifyCase } = require('../services/notificationService');
const { recordMovement } = require('../services/inventoryService');
const { verifyOtp } = require('../services/otpService');
const { buildReferenceCode } = require('../utils/referenceCode');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const { STRICT_APPROVAL_ITEM_TYPES } = require('../utils/constants');
const { queueFoundCaseMatch } = require('../services/matchingQueueService');

function requiresSupervisorApproval(itemType) {
  return STRICT_APPROVAL_ITEM_TYPES.has((itemType || '').toUpperCase());
}

function applyCaseFilters(queryBuilder, filters) {
  if (filters.status) {
    queryBuilder.where('status', filters.status);
  }
  if (filters.district) {
    queryBuilder.where('district', filters.district);
  }
  if (filters.sector) {
    queryBuilder.where('sector', filters.sector);
  }
  if (filters.item_type) {
    queryBuilder.where('item_type', filters.item_type);
  }
  if (filters.category) {
    queryBuilder.where('category', filters.category);
  }
}

const VALID_CASE_STATUSES = new Set([
  'UNMATCHED',
  'MATCHED',
  'NOTIFIED',
  'CLAIM_SUBMITTED',
  'VERIFIED',
  'READY_FOR_PICKUP',
  'RESOLVED',
  'ESCALATED',
  'ARCHIVED'
]);

async function determinePreviousStatus(caseRow) {
  const [latestClaim, latestNotification] = await Promise.all([
    db('claims').where({ case_id: caseRow.id }).orderBy('created_at', 'desc').first(),
    db('notifications').where({ case_id: caseRow.id }).orderBy('sent_at', 'desc').first()
  ]);

  switch (caseRow.status) {
    case 'RESOLVED':
      return 'VERIFIED';
    case 'READY_FOR_PICKUP':
      return latestClaim ? 'VERIFIED' : (latestNotification ? 'NOTIFIED' : (caseRow.matched_person_id ? 'MATCHED' : 'UNMATCHED'));
    case 'VERIFIED':
      return latestClaim ? 'CLAIM_SUBMITTED' : (latestNotification ? 'NOTIFIED' : (caseRow.matched_person_id ? 'MATCHED' : 'UNMATCHED'));
    case 'ESCALATED':
      return latestClaim ? 'CLAIM_SUBMITTED' : (latestNotification ? 'NOTIFIED' : (caseRow.matched_person_id ? 'MATCHED' : 'UNMATCHED'));
    case 'CLAIM_SUBMITTED':
      return latestNotification ? 'NOTIFIED' : (caseRow.matched_person_id ? 'MATCHED' : 'UNMATCHED');
    case 'NOTIFIED':
      return caseRow.matched_person_id ? 'MATCHED' : 'UNMATCHED';
    case 'MATCHED':
      return 'UNMATCHED';
    default:
      break;
  }

  if (latestClaim) return 'CLAIM_SUBMITTED';
  if (latestNotification) return 'NOTIFIED';
  if (caseRow.matched_person_id) return 'MATCHED';
  return 'UNMATCHED';
}

async function getCaseWithRelations(caseId) {
  const caseRow = await db('found_cases as c')
    .leftJoin('people_registry as p', 'p.id', 'c.matched_person_id')
    .leftJoin('lost_cases as lc', 'lc.id', 'c.matched_lost_case_id')
    .leftJoin('users as creator', 'creator.id', 'c.created_by')
    .leftJoin('users as resolver', 'resolver.id', 'c.resolved_by')
    .select(
      'c.*',
      'p.full_name as matched_full_name',
      'p.phone as matched_phone',
      'p.email as matched_email',
      'lc.reference_code as matched_lost_reference',
      'lc.reporter_name as matched_lost_reporter_name',
      'lc.reporter_phone as matched_lost_reporter_phone',
      'creator.full_name as created_by_name',
      'resolver.full_name as resolved_by_name'
    )
    .where('c.id', caseId)
    .first();

  if (!caseRow) {
    return null;
  }

  const notifications = await db('notifications').where({ case_id: caseId }).orderBy('sent_at', 'desc');
  const claims = await db('claims').where({ case_id: caseId }).orderBy('created_at', 'desc');
  const inventory = await db('inventory_ledger').where({ case_id: caseId }).orderBy('timestamp', 'desc');

  return {
    ...caseRow,
    notifications,
    claims,
    inventory
  };
}

async function createCase(req, res) {
  try {
    const required = requireFields(req.body, ['category', 'item_type', 'title', 'district', 'sector', 'pickup_point_name']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const category = String(req.body.category).toUpperCase();
    const itemType = String(req.body.item_type).toUpperCase();
    const sensitive = isSensitiveItemType(itemType) || category === 'SENSITIVE_DOCUMENT';

    if (sensitive && !req.body.document_number) {
      return res.status(400).json({ message: 'document_number is required for sensitive documents' });
    }

    const result = await db.transaction(async (trx) => {
      const insertResult = await trx('found_cases').insert({
        reference_code: 'PENDING',
        category,
        item_type: itemType,
        document_number: req.body.document_number || null,
        title: req.body.title,
        description: req.body.description || null,
        district: req.body.district,
        sector: req.body.sector,
        pickup_point_name: req.body.pickup_point_name,
        found_date: req.body.found_date || null,
        status: 'UNMATCHED',
        created_by: req.user.id,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      });

      const caseId = extractInsertId(insertResult);
      const referenceCode = buildReferenceCode(caseId);

      await trx('found_cases').where({ id: caseId }).update({
        reference_code: referenceCode,
        updated_at: new Date().toISOString()
      });

      if (sensitive) {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'IN',
          handled_by: req.user.id,
          notes: 'Auto IN on sensitive case creation',
          timestamp: new Date().toISOString()
        });
      }

      return {
        caseId,
        referenceCode,
        sensitive
      };
    });

    if (req.audit) {
      await req.audit({
        caseId: result.caseId,
        action: 'CASE_CREATED',
        details: {
          category,
          item_type: itemType,
          reference_code: result.referenceCode
        }
      });
    }

    queueFoundCaseMatch(result.caseId);

    const fullCase = await getCaseWithRelations(result.caseId);

    return res.status(201).json({
      case: fullCase,
      auto_match: false,
      matching_queued: true
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to create case', error: error.message });
  }
}

async function listCases(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const filters = req.query;

    const baseQuery = db('found_cases').select('*');
    applyCaseFilters(baseQuery, filters);

    if (req.user.role === 'STAFF' && req.user.district) {
      baseQuery.where('district', req.user.district);
    }

    const countQuery = baseQuery.clone().clearSelect().count({ count: '*' }).first();
    const rowsQuery = baseQuery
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
    return res.status(500).json({ message: 'Failed to list cases', error: error.message });
  }
}

async function getCaseById(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseData = await getCaseWithRelations(caseId);
    if (!caseData) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (req.user.role === 'STAFF' && req.user.district && caseData.district !== req.user.district) {
      return res.status(403).json({ message: 'Forbidden for this district' });
    }

    return res.json(caseData);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to fetch case', error: error.message });
  }
}

async function updateCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const existing = await db('found_cases').where({ id: caseId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const allowedFields = new Set([
      'title',
      'description',
      'pickup_point_name',
      'district',
      'sector',
      'found_date',
      'document_number'
    ]);

    const updatePayload = {};
    for (const key of Object.keys(req.body)) {
      if (allowedFields.has(key)) {
        updatePayload[key] = req.body[key];
      }
    }

    updatePayload.updated_at = new Date().toISOString();

    await db('found_cases').where({ id: caseId }).update(updatePayload);

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_UPDATED',
        details: { fields: Object.keys(updatePayload) }
      });
    }

    queueFoundCaseMatch(caseId);

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update case', error: error.message });
  }
}

async function triggerNotification(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (!caseRow.matched_person_id) {
      return res.status(400).json({ message: 'Case has no matched person' });
    }

    const person = await db('people_registry').where({ id: caseRow.matched_person_id }).first();
    if (!person) {
      return res.status(404).json({ message: 'Matched person not found' });
    }

    const results = await notifyCase(caseRow, person);

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'NOTIFICATION_SENT',
        details: results
      });
    }

    return res.json({ case_id: caseId, notifications: results });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to trigger notifications', error: error.message });
  }
}

async function verifyCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const validStatuses = new Set(['MATCHED', 'NOTIFIED', 'CLAIM_SUBMITTED']);
    if (!validStatuses.has(caseRow.status)) {
      return res.status(400).json({ message: `Cannot verify case from status ${caseRow.status}` });
    }

    const method = (req.body.method || 'MANUAL').toUpperCase();
    let otpResult = null;

    if (method === 'OTP') {
      const phone = req.body.phone;
      const code = req.body.code;
      if (!phone || !code) {
        return res.status(400).json({ message: 'phone and code are required for OTP verification' });
      }

      otpResult = await verifyOtp({ phone, code });
      if (!otpResult.approved) {
        return res.status(400).json({ message: 'OTP verification failed', otp: otpResult });
      }
    }

    const nextStatus = requiresSupervisorApproval(caseRow.item_type) ? 'VERIFIED' : 'READY_FOR_PICKUP';

    await db('found_cases').where({ id: caseId }).update({
      status: nextStatus,
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_VERIFIED',
        details: {
          method,
          next_status: nextStatus,
          otp: otpResult
        }
      });
    }

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to verify case', error: error.message });
  }
}

async function resolveCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const validStatuses = new Set(['READY_FOR_PICKUP', 'VERIFIED', 'NOTIFIED']);
    if (!validStatuses.has(caseRow.status)) {
      return res.status(400).json({ message: `Cannot resolve case from status ${caseRow.status}` });
    }

    if (requiresSupervisorApproval(caseRow.item_type)) {
      const approvedClaim = await db('claims')
        .where({ case_id: caseId, status: 'APPROVED' })
        .orderBy('created_at', 'desc')
        .first();

      if (!approvedClaim) {
        return res.status(400).json({ message: 'Supervisor approval required before resolving this item' });
      }
    }

    await db.transaction(async (trx) => {
      await trx('found_cases').where({ id: caseId }).update({
        status: 'RESOLVED',
        resolved_by: req.user.id,
        resolved_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      });

      if (isSensitiveItemType(caseRow.item_type)) {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'OUT',
          handled_by: req.user.id,
          notes: req.body.notes || 'Resolved and handed over to owner',
          timestamp: new Date().toISOString()
        });
      }

      if (caseRow.matched_lost_case_id) {
        await trx('lost_cases').where({ id: caseRow.matched_lost_case_id }).update({
          status: 'RESOLVED',
          resolved_at: new Date().toISOString(),
          updated_at: new Date().toISOString()
        });
      }
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_RESOLVED',
        details: {
          resolved_by: req.user.id,
          notes: req.body.notes || null
        }
      });
    }

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to resolve case', error: error.message });
  }
}

async function escalateCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (caseRow.status === 'RESOLVED' || caseRow.status === 'ARCHIVED') {
      return res.status(400).json({ message: `Cannot escalate case from status ${caseRow.status}` });
    }

    await db('found_cases').where({ id: caseId }).update({
      status: 'ESCALATED',
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_ESCALATED',
        details: {
          reason: req.body.reason || 'Manual escalation'
        }
      });
    }

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to escalate case', error: error.message });
  }
}

async function archiveCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (caseRow.status === 'ARCHIVED') {
      return res.status(400).json({ message: 'Case is already archived' });
    }

    const createdAt = new Date(caseRow.created_at).getTime();
    const archiveThreshold = Date.now() - (1000 * 60 * 60 * 24 * 365 * 2);
    if (Number.isNaN(createdAt) || createdAt > archiveThreshold) {
      return res.status(400).json({
        message: 'Only cases older than 2 years can be archived'
      });
    }

    await db('found_cases').where({ id: caseId }).update({
      status: 'ARCHIVED',
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_ARCHIVED',
        details: {
          archived_by: req.user.id,
          previous_status: caseRow.status,
          reason: req.body.reason || 'Archived after long inactivity'
        }
      });
    }

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to archive case', error: error.message });
  }
}

async function revertCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (caseRow.status === 'UNMATCHED') {
      return res.status(400).json({ message: 'Case is already at the earliest workflow state' });
    }

    if (caseRow.status === 'ARCHIVED') {
      return res.status(400).json({ message: `Cannot revert case from status ${caseRow.status}` });
    }

    const previousStatus = await determinePreviousStatus(caseRow);
    if (previousStatus === caseRow.status) {
      return res.status(400).json({ message: 'No earlier workflow state is available for this case' });
    }

    await db.transaction(async (trx) => {
      const updatePayload = {
        status: previousStatus,
        updated_at: new Date().toISOString()
      };

      if (caseRow.status === 'RESOLVED') {
        updatePayload.resolved_by = null;
        updatePayload.resolved_at = null;
      }

      await trx('found_cases').where({ id: caseId }).update(updatePayload);

      if (caseRow.status === 'RESOLVED' && isSensitiveItemType(caseRow.item_type)) {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'IN',
          handled_by: req.user.id,
          notes: req.body.reason || 'Reverted resolved case back into storage',
          timestamp: new Date().toISOString()
        });
      }

      if (caseRow.status === 'RESOLVED' && caseRow.matched_lost_case_id) {
        await trx('lost_cases').where({ id: caseRow.matched_lost_case_id }).update({
          status: 'NOTIFIED',
          resolved_at: null,
          updated_at: new Date().toISOString()
        });
      }
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_REVERTED',
        details: {
          previous_status: caseRow.status,
          reverted_to: previousStatus,
          reason: req.body.reason || 'Manual revert'
        }
      });
    }

    queueFoundCaseMatch(caseId);

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to revert case', error: error.message });
  }
}

async function setCaseStatus(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const nextStatus = String(req.body.status || '').toUpperCase();
    if (!VALID_CASE_STATUSES.has(nextStatus)) {
      return res.status(400).json({ message: 'Invalid status value' });
    }

    const nextMatchedPersonId = req.body.matched_person_id ? Number(req.body.matched_person_id) : null;
    let matchedPerson = null;

    if (nextStatus === 'MATCHED' || nextStatus === 'NOTIFIED') {
      if (!nextMatchedPersonId) {
        return res.status(400).json({ message: 'matched_person_id is required for this status' });
      }

      matchedPerson = await db('people_registry').where({ id: nextMatchedPersonId }).first();
      if (!matchedPerson) {
        return res.status(404).json({ message: 'Matched registry person not found' });
      }
    }

    if (nextStatus === 'NOTIFIED' && !matchedPerson?.phone && !matchedPerson?.email) {
      return res.status(400).json({ message: 'Matched registry person must have phone or email before notifying' });
    }

    const updatePayload = {
      status: nextStatus === 'NOTIFIED' ? 'MATCHED' : nextStatus,
      updated_at: new Date().toISOString()
    };

    if (nextStatus !== 'RESOLVED') {
      updatePayload.resolved_by = null;
      updatePayload.resolved_at = null;
    } else {
      updatePayload.resolved_by = req.user.id;
      updatePayload.resolved_at = new Date().toISOString();
    }

    if (nextStatus === 'UNMATCHED') {
      updatePayload.matched_person_id = null;
    }

    if (nextStatus === 'MATCHED' || nextStatus === 'NOTIFIED') {
      updatePayload.matched_person_id = nextMatchedPersonId;
    }

    await db('found_cases').where({ id: caseId }).update(updatePayload);

    if (nextStatus === 'NOTIFIED') {
      const refreshedCase = await db('found_cases').where({ id: caseId }).first();
      await notifyCase(refreshedCase, matchedPerson);
    }

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_STATUS_CHANGED',
        details: {
          previous_status: caseRow.status,
          next_status: nextStatus,
          matched_person_id: nextMatchedPersonId,
          changed_by: req.user.id,
          reason: req.body.reason || 'Admin status override'
        }
      });
    }

    queueFoundCaseMatch(caseId);

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update case status', error: error.message });
  }
}

async function uploadCasePhoto(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (!req.file) {
      return res.status(400).json({ message: 'No file uploaded. Expected field: photo' });
    }

    const relativePath = req.file.path.replace(/\\/g, '/');
    await db('found_cases').where({ id: caseId }).update({
      photo_path: relativePath,
      updated_at: new Date().toISOString()
    });

    queueFoundCaseMatch(caseId);

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'PHOTO_UPLOADED',
        details: { path: relativePath }
      });
    }

    return res.status(201).json({
      case_id: caseId,
      photo_path: relativePath
    });
  } catch (error) {
    return res.status(500).json({ message: 'Photo upload failed', error: error.message });
  }
}

async function getCaseAudit(req, res) {
  try {
    const caseId = Number(req.params.id);
    const rows = await db('audit_log').where({ case_id: caseId }).orderBy('timestamp', 'desc');
    return res.json(rows);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to fetch audit trail', error: error.message });
  }
}

module.exports = {
  createCase,
  listCases,
  getCaseById,
  updateCase,
  triggerNotification,
  verifyCase,
  resolveCase,
  escalateCase,
  archiveCase,
  revertCase,
  setCaseStatus,
  uploadCasePhoto,
  getCaseAudit
};
