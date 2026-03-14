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
const {
  parseSnapshot,
  serializeSnapshot,
  buildRegistrySnapshot,
  buildClaimSnapshot,
  buildLostReportSnapshot,
  buildUserSnapshot,
  buildManualSnapshot
} = require('../utils/personSnapshots');
const {
  parseDocumentDetails,
  normalizeSensitiveDocumentDetails,
  serializeDocumentDetails,
  validateRequiredSensitiveClaimFields
} = require('../utils/documentDetails');
const { backupDeletedCase } = require('../services/deletedCaseBackupService');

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

function parseAuditDetails(details) {
  if (!details) {
    return {};
  }

  if (typeof details === 'object') {
    return details;
  }

  if (typeof details === 'string') {
    try {
      const parsed = JSON.parse(details);
      return parsed && typeof parsed === 'object' ? parsed : {};
    } catch (_) {
      return {};
    }
  }

  return {};
}

function buildFinderSnapshotFromRequest(req) {
  return buildManualSnapshot(
    {
      name: req.body.finder_name || req.user.full_name,
      phone: req.body.finder_phone,
      email: req.body.finder_email,
      note: req.body.finder_note || req.body.finder_notes
    },
    {
      source: 'FINDER',
      source_label: 'Finder / Brought By'
    }
  );
}

function buildFallbackFinderDetails(caseRow) {
  return buildUserSnapshot(
    {
      id: caseRow.created_by,
      full_name: caseRow.created_by_name
    },
    {
      source: 'STAFF_RECORD',
      source_label: 'Recorded By Staff'
    }
  );
}

function buildFallbackLastNotifiedDetails(caseRow) {
  if (caseRow.matched_lost_case_id) {
    return buildLostReportSnapshot(
      {
        id: caseRow.matched_lost_case_id,
        reference_code: caseRow.matched_lost_reference,
        reporter_name: caseRow.matched_lost_reporter_name,
        reporter_phone: caseRow.matched_lost_reporter_phone,
        reporter_email: caseRow.matched_lost_reporter_email
      }
    );
  }

  if (caseRow.matched_person_id) {
    return buildRegistrySnapshot(
      {
        id: caseRow.matched_person_id,
        full_name: caseRow.matched_full_name,
        phone: caseRow.matched_phone,
        email: caseRow.matched_email
      }
    );
  }

  return null;
}

function buildFallbackResolutionDetails(caseRow, claims) {
  if (caseRow.status !== 'RESOLVED') {
    return null;
  }

  const activeClaim = claims.find((claim) => claim.status !== 'REJECTED');
  if (activeClaim) {
    return buildClaimSnapshot(activeClaim);
  }

  const lastNotified = parseSnapshot(caseRow.last_notified_details);
  if (lastNotified) {
    return lastNotified;
  }

  return buildFallbackLastNotifiedDetails(caseRow);
}

function enrichNotificationRow(row) {
  return {
    ...row,
    recipient_details: parseSnapshot(row.recipient_details)
  };
}

function enrichCaseData(caseRow, notifications, claims, inventory) {
  const parsedFinder = parseSnapshot(caseRow.finder_details);
  const parsedLastNotified = parseSnapshot(caseRow.last_notified_details);
  const parsedResolution = parseSnapshot(caseRow.resolution_details);
  const latestClaim = claims.find((claim) => claim.status !== 'REJECTED') || claims[0] || null;

  return {
    ...caseRow,
    document_details: parseDocumentDetails(caseRow.document_details),
    finder_details: parsedFinder || buildFallbackFinderDetails(caseRow),
    last_notified_details: parsedLastNotified || buildFallbackLastNotifiedDetails(caseRow),
    resolution_details:
      parsedResolution || buildFallbackResolutionDetails(caseRow, claims),
    latest_claim_details: latestClaim
      ? buildClaimSnapshot(latestClaim)
      : null,
    notifications: notifications.map(enrichNotificationRow),
    claims,
    inventory
  };
}

function isSnapshotValidationError(error) {
  const message = error?.message || '';
  return [
    'resolution_recipient',
    'Selected claimant',
    'registry person',
    'lost report',
    'Recipient name is required',
    'Invalid resolution recipient source'
  ].some((fragment) => message.includes(fragment));
}

async function resolveResolutionSnapshot(trx, caseRow, payload) {
  const raw = payload?.resolution_recipient;
  if (!raw || typeof raw !== 'object') {
    throw new Error('resolution_recipient is required');
  }

  const source = String(raw.source || '').trim().toUpperCase();
  if (!source) {
    throw new Error('resolution_recipient.source is required');
  }

  switch (source) {
    case 'CLAIM': {
      const claimId = raw.claim_id ? Number(raw.claim_id) : null;
      const claimQuery = trx('claims')
        .where({ case_id: caseRow.id })
        .whereNot({ status: 'REJECTED' })
        .orderBy('created_at', 'desc');
      const claim = claimId
        ? await claimQuery.clone().where({ id: claimId }).first()
        : await claimQuery.first();

      if (!claim) {
        throw new Error('Selected claimant was not found for this case');
      }

      return buildClaimSnapshot(claim, {
        note: raw.note,
        source_label: 'Claimant'
      });
    }
    case 'REGISTRY': {
      const registryPersonId = raw.registry_person_id
        ? Number(raw.registry_person_id)
        : caseRow.matched_person_id;
      if (!registryPersonId) {
        throw new Error('A registry person is required for this option');
      }

      const person = await trx('people_registry').where({ id: registryPersonId }).first();
      if (!person) {
        throw new Error('Selected registry person was not found');
      }

      return buildRegistrySnapshot(person, {
        note: raw.note,
        source_label: 'Registry Match'
      });
    }
    case 'LOST_REPORT': {
      const lostCaseId = raw.lost_case_id
        ? Number(raw.lost_case_id)
        : caseRow.matched_lost_case_id;
      if (!lostCaseId) {
        throw new Error('A matched lost report is required for this option');
      }

      const lostCase = await trx('lost_cases').where({ id: lostCaseId }).first();
      if (!lostCase) {
        throw new Error('Selected lost report was not found');
      }

      return buildLostReportSnapshot(lostCase, {
        note: raw.note,
        source_label: 'Lost Report Owner'
      });
    }
    case 'MANUAL': {
      const snapshot = buildManualSnapshot(raw, {
        source: 'MANUAL',
        source_label: 'Manual Entry'
      });
      if (!snapshot?.name) {
        throw new Error('Recipient name is required for manual resolution');
      }
      return snapshot;
    }
    default:
      throw new Error('Invalid resolution recipient source');
  }
}

async function determineArchivedPreviousStatus(caseId) {
  const auditRows = await db('audit_log')
    .where({ case_id: caseId })
    .whereIn('action', ['CASE_ARCHIVED', 'CASE_STATUS_CHANGED'])
    .orderBy('timestamp', 'desc');

  for (const row of auditRows) {
    const details = parseAuditDetails(row.details);

    if (row.action === 'CASE_ARCHIVED' && details.previous_status) {
      return String(details.previous_status).toUpperCase();
    }

    if (
      row.action === 'CASE_STATUS_CHANGED' &&
      String(details.next_status || '').toUpperCase() === 'ARCHIVED' &&
      details.previous_status
    ) {
      return String(details.previous_status).toUpperCase();
    }
  }

  return null;
}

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
      'lc.reporter_email as matched_lost_reporter_email',
      'creator.full_name as created_by_name',
      'resolver.full_name as resolved_by_name'
    )
    .whereNull('c.deleted_at')
    .where('c.id', caseId)
    .first();

  if (!caseRow) {
    return null;
  }

  const notifications = await db('notifications').where({ case_id: caseId }).orderBy('sent_at', 'desc');
  const claims = await db('claims').where({ case_id: caseId }).orderBy('created_at', 'desc');
  const inventory = await db('inventory_ledger').where({ case_id: caseId }).orderBy('timestamp', 'desc');

  return enrichCaseData(caseRow, notifications, claims, inventory);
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
    const finderDetails = buildFinderSnapshotFromRequest(req);
    const normalizedDocument = normalizeSensitiveDocumentDetails(itemType, req.body);
    const missingDocumentFields = sensitive
      ? validateRequiredSensitiveClaimFields(itemType, {
          document_number: normalizedDocument.document_number,
          ...normalizedDocument.details
        })
      : [];

    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: 'Missing required sensitive-document fields',
        missing: missingDocumentFields
      });
    }

    const result = await db.transaction(async (trx) => {
      const insertResult = await trx('found_cases').insert({
        reference_code: 'PENDING',
        category,
        item_type: itemType,
        document_number: sensitive ? normalizedDocument.document_number : (req.body.document_number || null),
        document_details: sensitive ? serializeDocumentDetails(normalizedDocument.details) : null,
        title: req.body.title,
        description: req.body.description || null,
        district: req.body.district,
        sector: req.body.sector,
        pickup_point_name: req.body.pickup_point_name,
        found_date: req.body.found_date || null,
        status: 'UNMATCHED',
        finder_details: serializeSnapshot(finderDetails),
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
          reference_code: result.referenceCode,
          finder_details: finderDetails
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

    const baseQuery = db('found_cases as c')
      .leftJoin('users as creator', 'creator.id', 'c.created_by')
      .leftJoin('users as resolver', 'resolver.id', 'c.resolved_by')
      .select(
        'c.*',
        'creator.full_name as created_by_name',
        'resolver.full_name as resolved_by_name',
        db.raw(
          "(select claimer_name from claims where case_id = c.id and status != 'REJECTED' order by created_at desc limit 1) as latest_claimer_name"
        ),
        db.raw(
          "(select claimer_phone from claims where case_id = c.id and status != 'REJECTED' order by created_at desc limit 1) as latest_claimer_phone"
        ),
        db.raw(
          "(select status from claims where case_id = c.id and status != 'REJECTED' order by created_at desc limit 1) as latest_claim_status"
        )
      )
      .whereNull('c.deleted_at');
    applyCaseFilters(baseQuery, filters);

    if (req.user.role === 'STAFF' && req.user.district) {
      baseQuery.where('c.district', req.user.district);
    }

    const countQuery = baseQuery.clone().clearSelect().count({ count: 'c.id' }).first();
    const rowsQuery = baseQuery
      .clone()
      .orderBy('c.created_at', 'desc')
      .limit(pagination.pageSize)
      .offset(pagination.offset);

    const [countRow, rows] = await Promise.all([countQuery, rowsQuery]);

    const data = rows.map((row) => {
      const latestClaimDetails = row.latest_claimer_name
        ? buildClaimSnapshot({
            claimer_name: row.latest_claimer_name,
            claimer_phone: row.latest_claimer_phone
          }, {
            source_label: row.latest_claim_status || 'Claimant'
          })
        : null;

      return {
        ...row,
        document_details: parseDocumentDetails(row.document_details),
        finder_details: parseSnapshot(row.finder_details) || buildFallbackFinderDetails(row),
        last_notified_details:
          parseSnapshot(row.last_notified_details) || null,
        resolution_details:
          parseSnapshot(row.resolution_details) ||
          (row.status === 'RESOLVED' ? latestClaimDetails : null),
        latest_claim_details: latestClaimDetails
      };
    });

    return res.json({
      data,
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
    const existing = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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
    const finderFields = ['finder_name', 'finder_phone', 'finder_email', 'finder_note', 'finder_notes'];

    const updatePayload = {};
    for (const key of Object.keys(req.body)) {
      if (allowedFields.has(key)) {
        updatePayload[key] = req.body[key];
      }
    }

    if (finderFields.some((field) => Object.prototype.hasOwnProperty.call(req.body, field))) {
      const existingFinder = parseSnapshot(existing.finder_details);
      updatePayload.finder_details = serializeSnapshot(buildManualSnapshot({
        name: req.body.finder_name ?? existingFinder?.name ?? req.user.full_name,
        phone: req.body.finder_phone ?? existingFinder?.phone,
        email: req.body.finder_email ?? existingFinder?.email,
        note: req.body.finder_note ?? req.body.finder_notes ?? existingFinder?.note
      }, {
        source: 'FINDER',
        source_label: 'Finder / Brought By'
      }));
    }

    if (isSensitiveItemType(existing.item_type) || String(existing.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT') {
      const normalizedDocument = normalizeSensitiveDocumentDetails(existing.item_type, {
        document_number: req.body.document_number ?? existing.document_number,
        document_details: req.body.document_details ?? existing.document_details
      });
      updatePayload.document_number = normalizedDocument.document_number;
      updatePayload.document_details = serializeDocumentDetails(normalizedDocument.details);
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

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update case', error: error.message });
  }
}

async function triggerNotification(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to verify case', error: error.message });
  }
}

async function resolveCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const validStatuses = new Set([
      'READY_FOR_PICKUP',
      'VERIFIED',
      'NOTIFIED',
      'CLAIM_SUBMITTED',
      'ESCALATED'
    ]);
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

    let backupId = null;
    await db.transaction(async (trx) => {
      const resolutionDetails = await resolveResolutionSnapshot(trx, caseRow, req.body);

      await trx('found_cases').where({ id: caseId }).update({
        status: 'RESOLVED',
        resolved_by: req.user.id,
        resolved_at: new Date().toISOString(),
        resolution_details: serializeSnapshot(resolutionDetails),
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
          resolution_recipient: req.body.resolution_recipient || null,
          notes: req.body.notes || null
        }
      });
    }

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    if (isSnapshotValidationError(error)) {
      return res.status(400).json({ message: error.message });
    }
    return res.status(500).json({ message: 'Failed to resolve case', error: error.message });
  }
}

async function escalateCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to escalate case', error: error.message });
  }
}

async function archiveCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to archive case', error: error.message });
  }
}

async function revertCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    if (caseRow.status === 'UNMATCHED') {
      return res.status(400).json({ message: 'Case is already at the earliest workflow state' });
    }

    if (caseRow.status === 'ARCHIVED' && req.user.role === 'STAFF') {
      return res.status(403).json({ message: 'Only Admin/Supervisor can revert archived cases' });
    }

    const previousStatus = caseRow.status === 'ARCHIVED'
      ? (await determineArchivedPreviousStatus(caseId)) || 'UNMATCHED'
      : await determinePreviousStatus(caseRow);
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
        updatePayload.resolution_details = null;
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
      updatePayload.resolution_details = null;
    } else {
      const resolutionDetails = await resolveResolutionSnapshot(db, caseRow, req.body);
      updatePayload.resolved_by = req.user.id;
      updatePayload.resolved_at = new Date().toISOString();
      updatePayload.resolution_details = serializeSnapshot(resolutionDetails);
    }

    if (nextStatus === 'UNMATCHED') {
      updatePayload.matched_person_id = null;
    }

    if (nextStatus === 'MATCHED' || nextStatus === 'NOTIFIED') {
      updatePayload.matched_person_id = nextMatchedPersonId;
    }

    await db('found_cases').where({ id: caseId }).update(updatePayload);

    if (nextStatus === 'NOTIFIED') {
      const refreshedCase = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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
          resolution_recipient: req.body.resolution_recipient || null,
          changed_by: req.user.id,
          reason: req.body.reason || 'Admin status override'
        }
      });
    }

    queueFoundCaseMatch(caseId);

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    if (isSnapshotValidationError(error)) {
      return res.status(400).json({ message: error.message });
    }
    return res.status(500).json({ message: 'Failed to update case status', error: error.message });
  }
}

async function uploadCasePhoto(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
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

async function deleteCase(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const fullCase = await getCaseWithRelations(caseId);
    if (!fullCase) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const audits = await db('audit_log').where({ case_id: caseId }).orderBy('timestamp', 'desc');
    let backupId = null;

    await db.transaction(async (trx) => {
      if (fullCase.matched_lost_case_id) {
        await trx('lost_cases')
          .where({ id: fullCase.matched_lost_case_id })
          .update({
            matched_found_case_id: null,
            status: 'OPEN',
            updated_at: new Date().toISOString()
          });
      }

      if (isSensitiveItemType(caseRow.item_type) && caseRow.status !== 'RESOLVED') {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'OUT',
          handled_by: req.user.id,
          notes: req.body.reason || 'Case deleted and moved to encrypted backup',
          timestamp: new Date().toISOString()
        });
      }

      backupId = await backupDeletedCase({
        trx,
        caseRow: fullCase,
        claims: fullCase.claims || [],
        notifications: fullCase.notifications || [],
        inventory: [
          ...(fullCase.inventory || []),
          ...(isSensitiveItemType(caseRow.item_type) && caseRow.status !== 'RESOLVED'
            ? [{
                case_id: caseId,
                movement_type: 'OUT',
                handled_by: req.user.id,
                notes: req.body.reason || 'Case deleted and moved to encrypted backup',
                timestamp: new Date().toISOString()
              }]
            : [])
        ],
        audits,
        deletedBy: req.user.id,
        reason: req.body.reason || 'Deleted by admin'
      });

      await trx('found_cases').where({ id: caseId }).update({
        deleted_at: new Date().toISOString(),
        deleted_by: req.user.id,
        delete_reason: req.body.reason || 'Deleted by admin',
        updated_at: new Date().toISOString()
      });
    });

    if (req.audit) {
      await req.audit({
        action: 'CASE_DELETED',
        details: {
          case_id: caseId,
          deleted_by: req.user.id,
          reason: req.body.reason || 'Deleted by admin'
        }
      });
    }

    return res.json({ case_id: caseId, deleted: true, backup_id: backupId });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete case', error: error.message });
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
  deleteCase,
  uploadCasePhoto,
  getCaseAudit
};
