const db = require('../config/database');
const { logAudit } = require('./auditService');
const { findRegistryMatch } = require('./matchingService');
const { notifyCase, notifyLostCaseMatch } = require('./notificationService');
const { getLostFoundNameReview } = require('../utils/lostFoundNameReview');
const { isSensitiveItemType } = require('../utils/validators');
const { supportsCaseFreeze } = require('../utils/freezeSupport');
const { parseDocumentDetails } = require('../utils/documentDetails');

const pendingFoundCaseIds = new Set();
const pendingLostCaseIds = new Set();
const pendingNotificationJobs = new Set();

let sweepQueued = false;
let processing = false;
let started = false;

const SWEEP_INTERVAL_MS = Number(process.env.MATCH_SWEEP_MS || 60 * 1000);

function isFrozenCase(caseRow) {
  const value = caseRow?.is_frozen;
  if (value === undefined || value === null || value === '') {
    return false;
  }
  if (typeof value === 'boolean') {
    return value;
  }
  if (typeof value === 'number') {
    return value !== 0;
  }
  return ['true', '1', 'yes', 'on'].includes(String(value).trim().toLowerCase());
}

function scheduleProcessing() {
  setImmediate(() => {
    processQueue().catch((error) => {
      console.error('Matching queue failed:', error);
    });
  });
}

function scheduleNotificationJob(jobKey, job) {
  if (pendingNotificationJobs.has(jobKey)) {
    return;
  }
  pendingNotificationJobs.add(jobKey);
  setImmediate(() => {
    job()
      .catch((error) => {
        console.error('Background notification job failed:', error);
      })
      .finally(() => {
        pendingNotificationJobs.delete(jobKey);
      });
  });
}

function queueFoundCaseMatch(caseId) {
  const normalized = Number(caseId);
  if (!Number.isFinite(normalized) || normalized <= 0) {
    return;
  }
  pendingFoundCaseIds.add(normalized);
  scheduleProcessing();
}

function queueLostCaseMatch(caseId) {
  const normalized = Number(caseId);
  if (!Number.isFinite(normalized) || normalized <= 0) {
    return;
  }
  pendingLostCaseIds.add(normalized);
  scheduleProcessing();
}

function queueFullSweep() {
  sweepQueued = true;
  scheduleProcessing();
}

function normalizeText(value) {
  return String(value || '')
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, ' ')
    .split(/\s+/)
    .map((token) => token.trim())
    .filter((token) => token.length > 2);
}

function uniqueTokens(value) {
  return Array.from(new Set(normalizeText(value)));
}

function scoreGeneralMatch(foundCase, lostCase) {
  let score = 0;

  if (String(foundCase.item_type).toUpperCase() !== String(lostCase.item_type).toUpperCase()) {
    return 0;
  }

  score += 4;

  if (String(foundCase.district).toLowerCase() === String(lostCase.district).toLowerCase()) {
    score += 2;
  }

  if (String(foundCase.sector).toLowerCase() === String(lostCase.sector).toLowerCase()) {
    score += 1;
  }

  const foundTokens = uniqueTokens(`${foundCase.title} ${foundCase.description || ''}`);
  const lostTokens = uniqueTokens(`${lostCase.title} ${lostCase.description || ''}`);
  const overlap = foundTokens.filter((token) => lostTokens.includes(token));

  score += Math.min(overlap.length, 5) * 0.8;

  if (
    String(foundCase.title || '').toLowerCase().includes(String(lostCase.title || '').toLowerCase()) ||
    String(lostCase.title || '').toLowerCase().includes(String(foundCase.title || '').toLowerCase())
  ) {
    score += 1.5;
  }

  return score;
}

function foundCaseIsTerminal(status) {
  return ['RESOLVED', 'ARCHIVED'].includes(String(status || '').toUpperCase());
}

function lostCaseIsTerminal(status) {
  return ['RESOLVED', 'ARCHIVED'].includes(String(status || '').toUpperCase());
}

function foundCaseAlreadyProgressedPastNotify(status) {
  return ['NOTIFIED', 'CLAIM_SUBMITTED', 'VERIFIED', 'READY_FOR_PICKUP', 'RESOLVED', 'ARCHIVED'].includes(
    String(status || '').toUpperCase()
  );
}

function lostCaseAlreadyProgressedPastNotify(status) {
  return ['NOTIFIED', 'RESOLVED', 'ARCHIVED'].includes(String(status || '').toUpperCase());
}

async function getLostCaseWithRelation(lostCaseId) {
  return db('lost_cases as lc')
    .leftJoin('found_cases as fc', 'fc.id', 'lc.matched_found_case_id')
    .select(
      'lc.*',
      'fc.reference_code as matched_found_reference',
      'fc.status as matched_found_status',
      'fc.pickup_point_name as matched_found_pickup_point'
    )
    .where('lc.id', lostCaseId)
    .first();
}

async function findBestLostMatchForFoundCase(foundCase) {
  if (foundCase.matched_person_id || foundCase.matched_lost_case_id || foundCaseIsTerminal(foundCase.status)) {
    return null;
  }

  const baseQuery = db('lost_cases')
    .whereNotIn('status', ['RESOLVED', 'ARCHIVED'])
    .andWhere({ category: foundCase.category, item_type: foundCase.item_type });

  if (isSensitiveItemType(foundCase.item_type) && foundCase.document_number) {
    return baseQuery
      .clone()
      .andWhere({ document_number: foundCase.document_number })
      .orderBy('created_at', 'desc')
      .first();
  }

  const candidates = await baseQuery.clone().orderBy('created_at', 'desc').limit(50);
  let best = null;
  let bestScore = 0;

  for (const candidate of candidates) {
    const score = scoreGeneralMatch(foundCase, candidate);
    if (score > bestScore) {
      best = candidate;
      bestScore = score;
    }
  }

  if (best && bestScore >= 6) {
    return best;
  }

  return null;
}

async function findBestFoundMatchForLostCase(lostCase) {
  if (lostCase.matched_found_case_id || lostCaseIsTerminal(lostCase.status)) {
    return null;
  }

  const baseQuery = db('found_cases')
    .whereNull('matched_person_id')
    .whereNull('deleted_at')
    .whereNotIn('status', ['RESOLVED', 'ARCHIVED'])
    .andWhere({ category: lostCase.category, item_type: lostCase.item_type });

  if (await supportsCaseFreeze()) {
    baseQuery.where((builder) => builder.whereNull('is_frozen').orWhere('is_frozen', 0));
  }

  if (isSensitiveItemType(lostCase.item_type) && lostCase.document_number) {
    return baseQuery
      .clone()
      .andWhere({ document_number: lostCase.document_number })
      .orderBy('created_at', 'desc')
      .first();
  }

  const candidates = await baseQuery.clone().orderBy('created_at', 'desc').limit(50);
  let best = null;
  let bestScore = 0;

  for (const candidate of candidates) {
    const score = scoreGeneralMatch(candidate, lostCase);
    if (score > bestScore) {
      best = candidate;
      bestScore = score;
    }
  }

  if (best && bestScore >= 6) {
    return best;
  }

  return null;
}

async function linkFoundAndLostCases(foundCase, lostCase, matchSource) {
  await db.transaction(async (trx) => {
    await trx('found_cases')
      .where({ id: foundCase.id })
      .update({
        matched_lost_case_id: lostCase.id,
        status: foundCaseAlreadyProgressedPastNotify(foundCase.status) ? foundCase.status : 'MATCHED',
        updated_at: new Date().toISOString()
      });

    await trx('lost_cases')
      .where({ id: lostCase.id })
      .update({
        matched_found_case_id: foundCase.id,
        status: lostCaseAlreadyProgressedPastNotify(lostCase.status) ? lostCase.status : 'MATCHED',
        updated_at: new Date().toISOString()
      });
  });

  await logAudit({
    caseId: foundCase.id,
    action: 'LOST_FOUND_MATCHED',
    details: {
      lost_case_id: lostCase.id,
      lost_reference_code: lostCase.reference_code,
      source: matchSource
    }
  });
}

async function maybeNotifyRegistryMatch(foundCase, registryPerson) {
  if (!registryPerson) {
    return;
  }

  if (foundCaseAlreadyProgressedPastNotify(foundCase.status)) {
    return;
  }

  scheduleNotificationJob(`registry:${foundCase.id}:${registryPerson.id}`, async () => {
    const latestFoundCase = await db('found_cases').where({ id: foundCase.id }).first();
    if (!latestFoundCase || foundCaseIsTerminal(latestFoundCase.status) || isFrozenCase(latestFoundCase)) {
      return;
    }

    const latestRegistryPerson = await db('people_registry').where({ id: registryPerson.id }).first();
    if (!latestRegistryPerson) {
      return;
    }

    const results = await notifyCase(latestFoundCase, latestRegistryPerson);
    await logAudit({
      caseId: latestFoundCase.id,
      action: 'NOTIFICATION_SENT',
      details: {
        source: 'registry_match_queue',
        notifications: results
      }
    });
  });
}

async function maybeNotifyLostMatch(foundCase, lostCase) {
  if (foundCaseAlreadyProgressedPastNotify(foundCase.status) || lostCaseAlreadyProgressedPastNotify(lostCase.status)) {
    return;
  }

  const nameReview = getLostFoundNameReview(foundCase, lostCase);
  if (nameReview.required && !nameReview.matches) {
    return;
  }

  scheduleNotificationJob(`lost:${foundCase.id}:${lostCase.id}`, async () => {
    const latestFoundCase = await db('found_cases').where({ id: foundCase.id }).first();
    const latestLostCase = await getLostCaseWithRelation(lostCase.id);
    if (!latestFoundCase || !latestLostCase) {
      return;
    }
    if (
      foundCaseIsTerminal(latestFoundCase.status) ||
      lostCaseIsTerminal(latestLostCase.status) ||
      isFrozenCase(latestFoundCase)
    ) {
      return;
    }

    const latestNameReview = getLostFoundNameReview(latestFoundCase, latestLostCase);
    if (latestNameReview.required && !latestNameReview.matches) {
      return;
    }

    const results = await notifyLostCaseMatch(latestFoundCase, latestLostCase);
    await logAudit({
      caseId: latestFoundCase.id,
      action: 'NOTIFICATION_SENT',
      details: {
        source: 'lost_case_match_queue',
        lost_case_id: latestLostCase.id,
        notifications: results
      }
    });
  });
}

async function processFoundCase(foundCaseId) {
  let foundCase = await db('found_cases').where({ id: foundCaseId }).first();
  if (foundCase && foundCase.deleted_at) {
    return;
  }
  if (!foundCase || foundCaseIsTerminal(foundCase.status) || isFrozenCase(foundCase)) {
    return;
  }

  if (!foundCase.matched_person_id && isSensitiveItemType(foundCase.item_type) && foundCase.document_number) {
    const person = await findRegistryMatch(foundCase.document_number, foundCase.item_type, {
      collectionId: foundCase.collection_id,
      documentDetails: parseDocumentDetails(foundCase.document_details)
    });
    if (person) {
      await db('found_cases')
        .where({ id: foundCase.id })
        .update({
          matched_person_id: person.id,
          status: foundCaseAlreadyProgressedPastNotify(foundCase.status) ? foundCase.status : 'MATCHED',
          updated_at: new Date().toISOString()
        });

      await logAudit({
        caseId: foundCase.id,
        action: 'REGISTRY_MATCH',
        details: {
          registry_id: person.id,
          registry_collection_id: person.collection_id,
          source: 'queue'
        }
      });

      foundCase = await db('found_cases').where({ id: foundCase.id }).first();
      await maybeNotifyRegistryMatch(foundCase, person);
      return;
    }
  }

  if (!foundCase.matched_lost_case_id) {
    const lostMatch = await findBestLostMatchForFoundCase(foundCase);
    if (lostMatch) {
      await linkFoundAndLostCases(foundCase, lostMatch, 'found_case_processing');
      foundCase = await db('found_cases').where({ id: foundCase.id }).first();
      const refreshedLost = await getLostCaseWithRelation(lostMatch.id);
      await maybeNotifyLostMatch(foundCase, refreshedLost);
    }
  } else {
    const linkedLost = await getLostCaseWithRelation(foundCase.matched_lost_case_id);
    if (linkedLost) {
      await maybeNotifyLostMatch(foundCase, linkedLost);
    }
  }
}

async function processLostCase(lostCaseId) {
  const lostCase = await getLostCaseWithRelation(lostCaseId);
  if (!lostCase || lostCaseIsTerminal(lostCase.status)) {
    return;
  }

  if (!lostCase.matched_found_case_id) {
    const foundMatch = await findBestFoundMatchForLostCase(lostCase);
    if (foundMatch) {
      await linkFoundAndLostCases(foundMatch, lostCase, 'lost_case_processing');
     const refreshedFound = await db('found_cases').where({ id: foundMatch.id }).first();
      const refreshedLost = await getLostCaseWithRelation(lostCase.id);
      await maybeNotifyLostMatch(refreshedFound, refreshedLost);
    }
  } else {
    const foundCase = await db('found_cases').where({ id: lostCase.matched_found_case_id }).first();
    if (foundCase) {
      await maybeNotifyLostMatch(foundCase, lostCase);
    }
  }
}

async function runFoundCaseMatchNow(caseId) {
  const normalized = Number(caseId);
  if (!Number.isFinite(normalized) || normalized <= 0) {
    return;
  }
  await processFoundCase(normalized);
}

async function runLostCaseMatchNow(caseId) {
  const normalized = Number(caseId);
  if (!Number.isFinite(normalized) || normalized <= 0) {
    return;
  }
  await processLostCase(normalized);
}

async function enqueueSweepCandidates() {
  const foundQuery = db('found_cases')
    .select('id')
    .whereNull('deleted_at')
    .whereNotIn('status', ['RESOLVED', 'ARCHIVED']);

  if (await supportsCaseFreeze()) {
    foundQuery.where((builder) => builder.whereNull('is_frozen').orWhere('is_frozen', 0));
  }

  const [foundRows, lostRows] = await Promise.all([
    foundQuery,
    db('lost_cases')
      .select('id')
      .whereNotIn('status', ['RESOLVED', 'ARCHIVED'])
  ]);

  for (const row of foundRows) {
    pendingFoundCaseIds.add(row.id);
  }
  for (const row of lostRows) {
    pendingLostCaseIds.add(row.id);
  }
}

async function processQueue() {
  if (processing) {
    return;
  }

  processing = true;
  try {
    while (sweepQueued || pendingFoundCaseIds.size > 0 || pendingLostCaseIds.size > 0) {
      if (sweepQueued) {
        sweepQueued = false;
        await enqueueSweepCandidates();
      }

      const nextFoundId = pendingFoundCaseIds.values().next().value;
      if (nextFoundId) {
        pendingFoundCaseIds.delete(nextFoundId);
        await processFoundCase(nextFoundId);
        continue;
      }

      const nextLostId = pendingLostCaseIds.values().next().value;
      if (nextLostId) {
        pendingLostCaseIds.delete(nextLostId);
        await processLostCase(nextLostId);
      }
    }
  } finally {
    processing = false;
  }
}

function startMatchingQueue() {
  if (started) {
    return;
  }
  started = true;

  queueFullSweep();

  const timer = setInterval(() => {
    queueFullSweep();
  }, SWEEP_INTERVAL_MS);

  if (typeof timer.unref === 'function') {
    timer.unref();
  }
}

module.exports = {
  queueFoundCaseMatch,
  queueLostCaseMatch,
  runFoundCaseMatchNow,
  runLostCaseMatchNow,
  queueFullSweep,
  startMatchingQueue
};
