const path = require('path');
const db = require('../config/database');
const { findRegistryMatch } = require('../services/matchingService');
const { notifyCase, notifyCaseResolved } = require('../services/notificationService');
const { recordMovement } = require('../services/inventoryService');
const { verifyOtp } = require('../services/otpService');
const { buildReferenceCode } = require('../utils/referenceCode');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const { STRICT_APPROVAL_ITEM_TYPES } = require('../utils/constants');
const {
  queueFoundCaseMatch,
  queueLostCaseMatch,
  runFoundCaseMatchNow,
  runLostCaseMatchNow
} = require('../services/matchingQueueService');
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
  cleanString,
  parseDocumentDetails,
  normalizeSensitiveDocumentDetails,
  serializeDocumentDetails,
  validateRequiredSensitiveClaimFields,
  validateSensitiveDocumentNumber
} = require('../utils/documentDetails');
const { getLostFoundNameReview } = require('../utils/lostFoundNameReview');
const { backupDeletedCase } = require('../services/deletedCaseBackupService');
const { ensurePublicBlurPhoto } = require('../services/publicPhotoService');
const { supportsCaseFreeze } = require('../utils/freezeSupport');
const { supportsFoundCaseCollection } = require('../utils/foundCaseCollectionSupport');
const {
  buildSensitiveDuplicateError,
  findSensitiveDuplicate
} = require('../utils/sensitiveDuplicateGuard');
const {
  canUserAccessRegistryCollection
} = require('../utils/registryCollectionAccess');
const {
  validateDocumentNumberAgainstCollection
} = require('../utils/registryCollectionRules');

async function getAccessibleRegistryCollection(collectionId, user) {
  if (!collectionId) {
    return null;
  }

  const collection = await db('registry_collections').where({ id: collectionId }).first();
  if (!collection) {
    return null;
  }
  return (await canUserAccessRegistryCollection(collectionId, user)) ? collection : null;
}

function requiresSupervisorApproval(itemType) {
  return STRICT_APPROVAL_ITEM_TYPES.has((itemType || '').toUpperCase());
}

function isSensitiveCase(category, itemType) {
  return String(category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' || isSensitiveItemType(itemType);
}

function parseBooleanInput(value, fallback = false) {
  if (value === undefined || value === null || value === '') {
    return fallback;
  }
  if (typeof value === 'boolean') {
    return value;
  }
  if (typeof value === 'number') {
    return value !== 0;
  }
  const normalized = String(value).trim().toLowerCase();
  if (['true', '1', 'yes', 'on'].includes(normalized)) {
    return true;
  }
  if (['false', '0', 'no', 'off'].includes(normalized)) {
    return false;
  }
  return fallback;
}

function isFrozenCase(caseRow) {
  if (!caseRow) {
    return false;
  }
  return parseBooleanInput(caseRow.is_frozen, false);
}

function tracksInventory(caseRow) {
  if (caseRow?.inventory_tracking_enabled !== undefined && caseRow?.inventory_tracking_enabled !== null) {
    return parseBooleanInput(caseRow.inventory_tracking_enabled, false);
  }
  return isSensitiveCase(caseRow?.category, caseRow?.item_type);
}

function comparableValue(value) {
  if (value === undefined || value === null) {
    return null;
  }

  if (typeof value === 'string') {
    return value.trim();
  }

  if (Array.isArray(value)) {
    return value.map(comparableValue);
  }

  if (typeof value === 'object') {
    return Object.keys(value)
      .sort()
      .reduce((result, key) => {
        result[key] = comparableValue(value[key]);
        return result;
      }, {});
  }

  return value;
}

function sameComparableValue(left, right) {
  return JSON.stringify(comparableValue(left)) === JSON.stringify(comparableValue(right));
}

function applyCaseFilters(queryBuilder, filters) {
  if (filters.status) {
    queryBuilder.where('c.status', filters.status);
  }
  if (filters.district) {
    queryBuilder.where('c.district', filters.district);
  }
  if (filters.sector) {
    queryBuilder.where('c.sector', filters.sector);
  }
  if (filters.item_type) {
    queryBuilder.where('c.item_type', filters.item_type);
  }
  if (filters.category) {
    queryBuilder.where('c.category', filters.category);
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
  if (caseRow.posted_by_client_id) {
    const location = cleanString(caseRow.holder_location_text);
    const existingNote = cleanString(parseSnapshot(caseRow.finder_details)?.note);
    const note = [existingNote, location ? `Holding at ${location}` : null]
      .filter(Boolean)
      .join(' | ');
    return buildManualSnapshot(
      {
        name: caseRow.posted_by_client_name || 'Citizen Host',
        phone: caseRow.posted_by_client_phone,
        email: caseRow.posted_by_client_email,
        note: note || null
      },
      {
        source: 'CITIZEN_HOST',
        source_label: 'Citizen Host'
      }
    );
  }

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

function buildFinderDetails(caseRow) {
  const parsedFinder = parseSnapshot(caseRow.finder_details);
  if (caseRow.posted_by_client_id) {
    const location = cleanString(caseRow.holder_location_text);
    const note = [cleanString(parsedFinder?.note), location ? `Holding at ${location}` : null]
      .filter(Boolean)
      .join(' | ');
    return buildManualSnapshot(
      {
        name: caseRow.posted_by_client_name || parsedFinder?.name || 'Citizen Host',
        phone: caseRow.posted_by_client_phone || parsedFinder?.phone,
        email: caseRow.posted_by_client_email || parsedFinder?.email,
        note: note || null
      },
      {
        source: 'CITIZEN_HOST',
        source_label: 'Citizen Host'
      }
    );
  }
  return parsedFinder || buildFallbackFinderDetails(caseRow);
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
  const parsedLastNotified = parseSnapshot(caseRow.last_notified_details);
  const parsedResolution = parseSnapshot(caseRow.resolution_details);
  const latestClaim = claims.find((claim) => claim.status !== 'REJECTED') || claims[0] || null;
  const finderDetails = buildFinderDetails(caseRow);
  const lostMatchReview = caseRow.matched_lost_case_id
    ? getLostFoundNameReview(
        {
          item_type: caseRow.item_type,
          document_number: caseRow.document_number,
          document_details: caseRow.document_details,
          finder_details: finderDetails
        },
        {
          item_type: caseRow.matched_lost_item_type,
          document_number: caseRow.matched_lost_document_number,
          document_details: caseRow.matched_lost_document_details,
          reporter_name: caseRow.matched_lost_reporter_name
        }
      )
    : null;

  return {
    ...caseRow,
    document_details: parseDocumentDetails(caseRow.document_details),
    finder_details: finderDetails,
    last_notified_details: parsedLastNotified || buildFallbackLastNotifiedDetails(caseRow),
    resolution_details:
      parsedResolution || buildFallbackResolutionDetails(caseRow, claims),
    latest_claim_details: latestClaim
      ? buildClaimSnapshot(latestClaim)
      : null,
    matched_lost_name_aligned: lostMatchReview ? lostMatchReview.matches : null,
    matched_lost_name_warning: lostMatchReview?.warning || null,
    matched_lost_name_overlap_tokens: lostMatchReview?.overlapTokens || [],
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
  const [activeClaims, latestNotification] = await Promise.all([
    db('claims').where({ case_id: caseRow.id }).whereNot({ status: 'REJECTED' }).orderBy('created_at', 'desc'),
    db('notifications').where({ case_id: caseRow.id }).orderBy('sent_at', 'desc').first()
  ]);
  const latestClaim = activeClaims[0] || null;
  const stillMatched = Boolean(caseRow.matched_person_id || caseRow.matched_lost_case_id);
  const hasNotificationStep = Boolean(latestNotification && stillMatched);

  switch (caseRow.status) {
    case 'RESOLVED':
      if (latestClaim?.status === 'APPROVED') {
        return 'READY_FOR_PICKUP';
      }
      if (caseRow.resolution_details) {
        return 'VERIFIED';
      }
      if (hasNotificationStep) {
        return 'NOTIFIED';
      }
      if (stillMatched) {
        return 'MATCHED';
      }
      return 'UNMATCHED';
    case 'READY_FOR_PICKUP':
      return latestClaim ? 'VERIFIED' : (hasNotificationStep ? 'NOTIFIED' : (stillMatched ? 'MATCHED' : 'UNMATCHED'));
    case 'VERIFIED':
      return latestClaim ? 'CLAIM_SUBMITTED' : (hasNotificationStep ? 'NOTIFIED' : (stillMatched ? 'MATCHED' : 'UNMATCHED'));
    case 'ESCALATED':
      return latestClaim ? 'CLAIM_SUBMITTED' : (hasNotificationStep ? 'NOTIFIED' : (stillMatched ? 'MATCHED' : 'UNMATCHED'));
    case 'CLAIM_SUBMITTED':
      return hasNotificationStep ? 'NOTIFIED' : (stillMatched ? 'MATCHED' : 'UNMATCHED');
    case 'NOTIFIED':
      return stillMatched ? 'MATCHED' : 'UNMATCHED';
    case 'MATCHED':
      return 'UNMATCHED';
    default:
      break;
  }

  if (latestClaim) return 'CLAIM_SUBMITTED';
  if (hasNotificationStep) return 'NOTIFIED';
  if (stillMatched) return 'MATCHED';
  return 'UNMATCHED';
}

async function resetCaseToUnmatchedState(trx, caseRow, userId, reason) {
  await trx('claims')
    .where({ case_id: caseRow.id })
    .whereNot({ status: 'REJECTED' })
    .update({
      status: 'REJECTED',
      supervisor_approved_by: userId || null,
      updated_at: new Date().toISOString()
    });

  if (caseRow.matched_lost_case_id) {
    await trx('lost_cases')
      .where({ id: caseRow.matched_lost_case_id })
      .update({
        matched_found_case_id: null,
        status: 'OPEN',
        notified_at: null,
        updated_at: new Date().toISOString()
      });
  }
}

async function getCaseWithRelations(caseId) {
  const collectionSupported = await supportsFoundCaseCollection();
  const query = db('found_cases as c')
    .leftJoin('people_registry as p', 'p.id', 'c.matched_person_id')
    .leftJoin('registry_collections as rc', 'rc.id', 'p.collection_id')
    .leftJoin('lost_cases as lc', 'lc.id', 'c.matched_lost_case_id')
    .leftJoin('client_users as poster', 'poster.id', 'c.posted_by_client_id')
    .leftJoin('users as creator', 'creator.id', 'c.created_by')
    .leftJoin('users as resolver', 'resolver.id', 'c.resolved_by')
    .select(
      'c.*',
      'p.full_name as matched_full_name',
      'p.phone as matched_phone',
      'p.email as matched_email',
      'rc.name as matched_collection_name',
      'lc.reference_code as matched_lost_reference',
      'lc.item_type as matched_lost_item_type',
      'lc.document_number as matched_lost_document_number',
      'lc.document_details as matched_lost_document_details',
      'lc.reporter_name as matched_lost_reporter_name',
      'lc.reporter_phone as matched_lost_reporter_phone',
      'lc.reporter_email as matched_lost_reporter_email',
      'poster.full_name as posted_by_client_name',
      'poster.phone as posted_by_client_phone',
      'poster.email as posted_by_client_email',
      'creator.full_name as created_by_name',
      'resolver.full_name as resolved_by_name'
    )
    .whereNull('c.deleted_at')
    .where('c.id', caseId);

  if (collectionSupported) {
    query.leftJoin('registry_collections as cc', 'cc.id', 'c.collection_id');
    query.select('cc.name as collection_name');
  }

  const caseRow = await query.first();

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
    const recordInInventory = parseBooleanInput(req.body.record_in_inventory, sensitive);
    const finderDetails = buildFinderSnapshotFromRequest(req);
    const normalizedDocument = normalizeSensitiveDocumentDetails(itemType, req.body);

    const collectionSupported = await supportsFoundCaseCollection();
    const requestedCollectionId = req.body.collection_id ? Number(req.body.collection_id) : null;
    let collection = null;
    if (requestedCollectionId && !collectionSupported) {
      return res.status(400).json({
        message: 'Collection-aware found cases require the latest database migration.'
      });
    }
    if (requestedCollectionId) {
      collection = await getAccessibleRegistryCollection(requestedCollectionId, req.user);
      if (!collection) {
        return res.status(400).json({ message: 'Collection not found' });
      }
      if (collection.item_type !== itemType) {
        return res.status(400).json({
          message: `Collection type must match the case item type (${itemType})`
        });
      }
    }

    if (collectionSupported && sensitive && itemType === 'STUDENT_CARD' && !collection) {
      return res.status(400).json({
        message: 'Student card cases require a registry collection so matching stays within the correct school.'
      });
    }

    const missingDocumentFields = sensitive
      ? validateRequiredSensitiveClaimFields(itemType, {
          document_number: normalizedDocument.document_number,
          ...normalizedDocument.details
        }, {
          collectionRules: collection
        })
      : [];

    if (sensitive && !cleanString(normalizedDocument.details.document_names)) {
      missingDocumentFields.push('document_names');
    }

    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: 'Missing required sensitive-document fields',
        missing: missingDocumentFields
      });
    }

    if (sensitive) {
      const documentValidation = collection
        ? validateDocumentNumberAgainstCollection(normalizedDocument.document_number, collection)
        : validateSensitiveDocumentNumber(
            itemType,
            normalizedDocument.document_number
          );
      if (!documentValidation.ok) {
        return res.status(400).json({ message: documentValidation.message });
      }
    }

    const result = await db.transaction(async (trx) => {
      const duplicate = await findSensitiveDuplicate(trx, 'found_cases', {
        itemType,
        documentNumber: normalizedDocument.document_number,
        enabled: sensitive
      });
      if (duplicate) {
        throw buildSensitiveDuplicateError('found cases', duplicate);
      }

      const insertPayload = {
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
        inventory_tracking_enabled: recordInInventory,
        status: 'UNMATCHED',
        finder_details: serializeSnapshot(finderDetails),
        created_by: req.user.id,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      };

      if (await supportsCaseFreeze()) {
        insertPayload.is_frozen = false;
      }
      if (collectionSupported) {
        insertPayload.collection_id = collection?.id ?? null;
      }

      const insertResult = await trx('found_cases').insert(insertPayload);

      const caseId = extractInsertId(insertResult);
      const referenceCode = buildReferenceCode(caseId);

      await trx('found_cases').where({ id: caseId }).update({
        reference_code: referenceCode,
        updated_at: new Date().toISOString()
      });

      if (recordInInventory) {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'IN',
          handled_by: req.user.id,
          notes: 'Auto IN on case creation',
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
          collection_id: collection?.id ?? null,
          inventory_tracking_enabled: recordInInventory,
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
    if (error.statusCode) {
      return res.status(error.statusCode).json({
        message: error.message,
        duplicate_reference_code: error.referenceCode,
        duplicate_id: error.duplicateId
      });
    }
    return res.status(500).json({ message: 'Failed to create case', error: error.message });
  }
}

async function listCases(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const filters = req.query;
    const collectionSupported = await supportsFoundCaseCollection();

    const baseQuery = db('found_cases as c')
      .leftJoin('lost_cases as lc', 'lc.id', 'c.matched_lost_case_id')
      .leftJoin('client_users as poster', 'poster.id', 'c.posted_by_client_id')
      .leftJoin('users as creator', 'creator.id', 'c.created_by')
      .leftJoin('users as resolver', 'resolver.id', 'c.resolved_by')
      .select(
        'c.*',
        'lc.reference_code as matched_lost_reference',
        'lc.reporter_name as matched_lost_reporter_name',
        'lc.reporter_phone as matched_lost_reporter_phone',
        'lc.reporter_email as matched_lost_reporter_email',
        'lc.item_type as matched_lost_item_type',
        'lc.document_number as matched_lost_document_number',
        'lc.document_details as matched_lost_document_details',
        'poster.full_name as posted_by_client_name',
        'poster.phone as posted_by_client_phone',
        'poster.email as posted_by_client_email',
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
    if (collectionSupported) {
      baseQuery.leftJoin('registry_collections as cc', 'cc.id', 'c.collection_id');
      baseQuery.select('cc.name as collection_name');
    }
    applyCaseFilters(baseQuery, filters);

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
      const finderDetails = buildFinderDetails(row);
      const lostMatchReview = row.matched_lost_case_id
        ? getLostFoundNameReview(
            {
              item_type: row.item_type,
              document_number: row.document_number,
              document_details: row.document_details,
              finder_details: finderDetails
            },
            {
              item_type: row.matched_lost_item_type,
              document_number: row.matched_lost_document_number,
              document_details: row.matched_lost_document_details,
              reporter_name: row.matched_lost_reporter_name
            }
          )
        : null;

      return {
        ...row,
        document_details: parseDocumentDetails(row.document_details),
        finder_details: finderDetails,
        last_notified_details:
          parseSnapshot(row.last_notified_details) || null,
        resolution_details:
          parseSnapshot(row.resolution_details) ||
          (row.status === 'RESOLVED' ? latestClaimDetails : null),
        latest_claim_details: latestClaimDetails,
        matched_lost_name_aligned: lostMatchReview ? lostMatchReview.matches : null,
        matched_lost_name_warning: lostMatchReview?.warning || null,
        matched_lost_name_overlap_tokens: lostMatchReview?.overlapTokens || []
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

    if (['RESOLVED', 'ARCHIVED'].includes(String(existing.status || '').toUpperCase())) {
      return res.status(400).json({
        message: 'Resolved or archived cases cannot be edited. Revert them first if changes are needed.'
      });
    }

    const activeClaims = await db('claims')
      .where({ case_id: caseId })
      .whereNot({ status: 'REJECTED' });

    if (activeClaims.length > 0) {
      return res.status(400).json({
        message: 'Cases with active claims cannot be edited. Clear the claims first, then edit and resubmit.'
      });
    }

    const allowedFields = new Set([
      'category',
      'item_type',
      'title',
      'description',
      'pickup_point_name',
      'district',
      'sector',
      'found_date',
      'document_number',
      'collection_id'
    ]);
    const finderFields = ['finder_name', 'finder_phone', 'finder_email', 'finder_note', 'finder_notes'];

    const nextCategory = String(req.body.category || existing.category || '').toUpperCase();
    const nextItemType = String(req.body.item_type || existing.item_type || '').toUpperCase();
    const existingSensitive = isSensitiveCase(existing.category, existing.item_type);
    const nextSensitive = isSensitiveCase(nextCategory, nextItemType);

    if (existingSensitive !== nextSensitive) {
      return res.status(400).json({
        message: 'Editing between sensitive and general case types is not supported. Create a new case instead.'
      });
    }

    const normalizedDocument = nextSensitive
      ? normalizeSensitiveDocumentDetails(nextItemType, {
          document_number: req.body.document_number ?? existing.document_number,
          document_details: req.body.document_details ?? existing.document_details
        })
      : {
          document_number: req.body.document_number ?? existing.document_number ?? null,
          details: {}
        };

    const collectionSupported = await supportsFoundCaseCollection();
    const requestedCollectionId =
      req.body.collection_id !== undefined &&
      req.body.collection_id !== null &&
      req.body.collection_id !== ''
        ? Number(req.body.collection_id)
        : null;
    let nextCollection = null;
    if (requestedCollectionId && !collectionSupported) {
      return res.status(400).json({
        message: 'Collection-aware found cases require the latest database migration.'
      });
    }
    if (requestedCollectionId) {
      nextCollection = await getAccessibleRegistryCollection(requestedCollectionId, req.user);
      if (!nextCollection) {
        return res.status(400).json({ message: 'Collection not found' });
      }
      if (nextCollection.item_type !== nextItemType) {
        return res.status(400).json({
          message: `Collection type must match the case item type (${nextItemType})`
        });
      }
    } else if (collectionSupported && existing.collection_id && req.body.collection_id === undefined) {
      nextCollection = await db('registry_collections').where({ id: existing.collection_id }).first();
      if (nextCollection && nextCollection.item_type !== nextItemType) {
        nextCollection = null;
      }
    }

    if (collectionSupported && nextSensitive && nextItemType === 'STUDENT_CARD' && !nextCollection) {
      return res.status(400).json({
        message: 'Student card cases require a registry collection so matching stays within the correct school.'
      });
    }

    const missingDocumentFields = nextSensitive
      ? validateRequiredSensitiveClaimFields(nextItemType, {
          document_number: normalizedDocument.document_number,
          ...normalizedDocument.details
        }, {
          collectionRules: nextCollection
        })
      : [];

    if (nextSensitive && !cleanString(normalizedDocument.details.document_names)) {
      missingDocumentFields.push('document_names');
    }

    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: 'Missing required sensitive-document fields',
        missing: missingDocumentFields
      });
    }

    if (nextSensitive) {
      const documentValidation = nextCollection
        ? validateDocumentNumberAgainstCollection(normalizedDocument.document_number, nextCollection)
        : validateSensitiveDocumentNumber(
            nextItemType,
            normalizedDocument.document_number
          );
      if (!documentValidation.ok) {
        return res.status(400).json({ message: documentValidation.message });
      }
    }

    const updatePayload = {};
    for (const key of Object.keys(req.body)) {
      if (allowedFields.has(key)) {
        updatePayload[key] = req.body[key];
      }
    }

    updatePayload.category = nextCategory;
    updatePayload.item_type = nextItemType;

    if (finderFields.some((field) => Object.prototype.hasOwnProperty.call(req.body, field))) {
      const existingFinder = parseSnapshot(existing.finder_details);
      updatePayload.finder_details = serializeSnapshot(buildManualSnapshot({
        name: req.body.finder_name ?? existingFinder?.name ?? req.user.full_name,
        phone: req.body.finder_phone ?? existingFinder?.phone,
        email: req.body.finder_email ?? existingFinder?.email,
        note: req.body.finder_note ?? req.body.finder_notes ?? existingFinder?.note
      }, {
        source: existing.posted_by_client_id ? 'CITIZEN_HOST' : 'FINDER',
        source_label: existing.posted_by_client_id ? 'Citizen Host' : 'Finder / Brought By'
      }));
    }

    if (nextSensitive) {
      updatePayload.document_number = normalizedDocument.document_number;
      updatePayload.document_details = serializeDocumentDetails(normalizedDocument.details);
      if (collectionSupported) {
        updatePayload.collection_id = nextCollection?.id ?? null;
      }
    } else {
      updatePayload.document_number = updatePayload.document_number ?? existing.document_number ?? null;
      updatePayload.document_details = null;
      if (collectionSupported) {
        updatePayload.collection_id = null;
      }
    }

    updatePayload.updated_at = new Date().toISOString();

    const matchingChanged =
      !sameComparableValue(existing.category, updatePayload.category) ||
      !sameComparableValue(existing.item_type, updatePayload.item_type) ||
      !sameComparableValue(existing.document_number, updatePayload.document_number) ||
      (collectionSupported && !sameComparableValue(existing.collection_id, updatePayload.collection_id)) ||
      !sameComparableValue(parseDocumentDetails(existing.document_details), nextSensitive ? normalizedDocument.details : {}) ||
      !sameComparableValue(existing.title, updatePayload.title ?? existing.title) ||
      !sameComparableValue(existing.description, updatePayload.description ?? existing.description) ||
      !sameComparableValue(existing.district, updatePayload.district ?? existing.district) ||
      !sameComparableValue(existing.sector, updatePayload.sector ?? existing.sector) ||
      !sameComparableValue(existing.found_date, updatePayload.found_date ?? existing.found_date) ||
      !sameComparableValue(existing.pickup_point_name, updatePayload.pickup_point_name ?? existing.pickup_point_name);

    const resetMatching = matchingChanged &&
      ['UNMATCHED', 'MATCHED', 'NOTIFIED'].includes(String(existing.status || '').toUpperCase());

    await db.transaction(async (trx) => {
      const duplicate = await findSensitiveDuplicate(trx, 'found_cases', {
        itemType: nextItemType,
        documentNumber: normalizedDocument.document_number,
        excludeId: caseId,
        enabled: nextSensitive
      });
      if (duplicate) {
        throw buildSensitiveDuplicateError('found cases', duplicate);
      }

      if (resetMatching && existing.matched_lost_case_id) {
        await trx('lost_cases')
          .where({ id: existing.matched_lost_case_id })
          .update({
            matched_found_case_id: null,
            status: 'OPEN',
            notified_at: null,
            updated_at: new Date().toISOString()
          });
      }

      await trx('found_cases').where({ id: caseId }).update({
        ...updatePayload,
        ...(resetMatching
          ? {
              matched_person_id: null,
              matched_lost_case_id: null,
              last_notified_details: null,
              status: 'UNMATCHED'
            }
          : {}),
        updated_at: new Date().toISOString()
      });
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_UPDATED',
        details: {
          fields: Object.keys(updatePayload),
          matching_reset: resetMatching
        }
      });
    }

    const immediateMatchingRuns = [runFoundCaseMatchNow(caseId)];
    if (resetMatching && existing.matched_lost_case_id) {
      immediateMatchingRuns.push(runLostCaseMatchNow(existing.matched_lost_case_id));
    }
    const immediateMatchingResults = await Promise.allSettled(immediateMatchingRuns);

    queueFoundCaseMatch(caseId);
    if (resetMatching && existing.matched_lost_case_id) {
      queueLostCaseMatch(existing.matched_lost_case_id);
    }

    const immediateMatchingFailed = immediateMatchingResults.some(
      (result) => result.status === 'rejected'
    );
    if (immediateMatchingFailed) {
      for (const result of immediateMatchingResults) {
        if (result.status === 'rejected') {
          console.error('Immediate found-case rematch failed:', result.reason);
        }
      }
    }

    const updated = await getCaseWithRelations(caseId);
    return res.json({
      case: updated,
      matching_queued: true,
      matching_reset: resetMatching,
      matching_processed_immediately: !immediateMatchingFailed
    });
  } catch (error) {
    if (error.statusCode) {
      return res.status(error.statusCode).json({
        message: error.message,
        duplicate_reference_code: error.referenceCode,
        duplicate_id: error.duplicateId
      });
    }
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

    if (isFrozenCase(caseRow)) {
      return res.status(400).json({ message: 'Case is frozen. Unfreeze it before sending notifications.' });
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

      if (tracksInventory(caseRow)) {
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

    try {
      await notifyCaseResolved(updated);
    } catch (notificationError) {
      console.error('Resolve notifications failed:', notificationError.message);
    }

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
        if (!['VERIFIED', 'READY_FOR_PICKUP'].includes(previousStatus)) {
          updatePayload.resolution_details = null;
        }
      }

      if (caseRow.status === 'RESOLVED' && tracksInventory(caseRow)) {
        await trx('inventory_ledger').insert({
          case_id: caseId,
          movement_type: 'IN',
          handled_by: req.user.id,
          notes: req.body?.reason || 'Reverted resolved case back into storage',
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

      if (previousStatus === 'UNMATCHED') {
        updatePayload.matched_person_id = null;
        updatePayload.matched_lost_case_id = null;
        updatePayload.last_notified_details = null;
        await resetCaseToUnmatchedState(
          trx,
          caseRow,
          req.user?.id,
          req.body?.reason || 'Manual revert to unmatched'
        );
      }

      await trx('found_cases').where({ id: caseId }).update(updatePayload);
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CASE_REVERTED',
        details: {
          previous_status: caseRow.status,
          reverted_to: previousStatus,
          reason: req.body?.reason || 'Manual revert',
          cleared_claims: previousStatus === 'UNMATCHED',
          cleared_lost_match_id: previousStatus === 'UNMATCHED'
              ? caseRow.matched_lost_case_id || null
              : null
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
      if (!['VERIFIED', 'READY_FOR_PICKUP'].includes(nextStatus)) {
        updatePayload.resolution_details = null;
      }
    } else {
      const resolutionDetails = await resolveResolutionSnapshot(db, caseRow, req.body);
      updatePayload.resolved_by = req.user.id;
      updatePayload.resolved_at = new Date().toISOString();
      updatePayload.resolution_details = serializeSnapshot(resolutionDetails);
    }

    if (nextStatus === 'UNMATCHED') {
      updatePayload.matched_person_id = null;
      updatePayload.matched_lost_case_id = null;
      updatePayload.last_notified_details = null;
    }

    if (nextStatus === 'MATCHED' || nextStatus === 'NOTIFIED') {
      updatePayload.matched_person_id = nextMatchedPersonId;
    }

    await db.transaction(async (trx) => {
      if (nextStatus === 'UNMATCHED') {
        await resetCaseToUnmatchedState(
          trx,
          caseRow,
          req.user?.id,
          req.body?.reason || 'Admin status override to unmatched'
        );
      }

      await trx('found_cases').where({ id: caseId }).update(updatePayload);
    });

    if (nextStatus === 'NOTIFIED' && !isFrozenCase(caseRow)) {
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
          reason: req.body?.reason || 'Admin status override',
          cleared_claims: nextStatus === 'UNMATCHED',
          cleared_lost_match_id: nextStatus === 'UNMATCHED'
              ? caseRow.matched_lost_case_id || null
              : null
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

async function setCaseFrozen(req, res) {
  try {
    if (!(await supportsCaseFreeze())) {
      return res.status(400).json({ message: 'Freeze mode is not available until the latest migration is applied.' });
    }

    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const frozen = parseBooleanInput(req.body.frozen, true);
    const now = new Date().toISOString();

    await db('found_cases').where({ id: caseId }).update({
      is_frozen: frozen,
      frozen_by: frozen ? req.user.id : null,
      frozen_at: frozen ? now : null,
      freeze_reason: frozen ? (req.body.reason || 'Frozen by admin') : null,
      updated_at: now
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: frozen ? 'CASE_FROZEN' : 'CASE_UNFROZEN',
        details: {
          frozen,
          reason: req.body.reason || null,
          changed_by: req.user.id
        }
      });
    }

    if (!frozen) {
      queueFoundCaseMatch(caseId);
    }

    const updated = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update freeze state', error: error.message });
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

    if (isSensitiveItemType(caseRow.item_type) || String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT') {
      await ensurePublicBlurPhoto(relativePath);
    }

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

    if (req.user.role === 'STAFF' && Number(caseRow.created_by) !== Number(req.user.id)) {
      return res.status(403).json({
        message: 'Staff can only delete cases they created themselves'
      });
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

      if (tracksInventory(caseRow) && caseRow.status !== 'RESOLVED') {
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
          ...(tracksInventory(caseRow) && caseRow.status !== 'RESOLVED'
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
    const rawId = String(req.params.id || '').trim();
    let caseId = Number(rawId);

    if (!Number.isFinite(caseId) || caseId <= 0) {
      const foundCase = await db('found_cases')
        .select('id')
        .where({ reference_code: rawId })
        .whereNull('deleted_at')
        .first();

      if (!foundCase) {
        return res.status(404).json({ message: 'Case not found for audit trail' });
      }

      caseId = foundCase.id;
    }

    const caseRow = await db('found_cases')
      .select('id', 'reference_code', 'title', 'status')
      .where({ id: caseId })
      .first();

    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found for audit trail' });
    }

    const rows = await db('audit_log as a')
      .leftJoin('users as u', 'u.id', 'a.user_id')
      .select(
        'a.id',
        'a.user_id',
        'a.case_id',
        'a.action',
        'a.details',
        'a.ip_address',
        'a.timestamp',
        'u.full_name as user_name'
      )
      .where({ 'a.case_id': caseId })
      .orderBy('a.timestamp', 'desc');

    return res.json({
      case: caseRow,
      logs: rows.map((row) => ({
        ...row,
        details: parseAuditDetails(row.details)
      }))
    });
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
  setCaseFrozen,
  deleteCase,
  uploadCasePhoto,
  getCaseAudit
};
