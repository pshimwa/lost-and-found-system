const db = require('../config/database');
const { requireFields } = require('../utils/validators');
const { buildReferenceCode } = require('../utils/referenceCode');
const { broadcastToCase } = require('../services/websocket');

const GENERAL_ITEM_TYPES = new Set([
  'WALLET', 'BAG', 'GLASSES', 'KEYS', 'PHONE', 'OTHER'
]);

function isAllowedForCitizen(itemType) {
  return GENERAL_ITEM_TYPES.has(String(itemType || '').toUpperCase());
}

function normalizeItemPayload(body) {
  return {
    itemType: String(body.item_type || '').toUpperCase(),
    district: String(body.district || '').trim(),
    sector: String(body.sector || '').trim(),
    foundDate: String(body.found_date || '').trim(),
    title: String(body.title || '').trim(),
    description: String(body.description || '').trim(),
    holderLocationText: String(body.holder_location_text || '').trim(),
  };
}

function shapeItemRow(r) {
  return {
    id: r.id,
    reference_code: r.reference_code,
    title: r.title,
    description: r.description || '',
    item_type: r.item_type,
    district: r.district,
    sector: r.sector,
    status: r.status,
    found_date: r.found_date,
    created_at: r.created_at,
    photo_path: r.photo_path,
    holder_location_text: r.holder_location_text || null,
    claimer_name: r.claimer_name || null,
    claimer_phone: r.claimer_phone || null,
    pending_claim_count: Number(r.pending_claim_count || 0),
    approved_claim_id: r.approved_claim_id ? Number(r.approved_claim_id) : null,
    handover_confirmation_requested_at: r.handover_confirmation_requested_at || null,
    handover_confirmation_requested_by_client_id: r.handover_confirmation_requested_by_client_id || null,
    handover_confirmed_at: r.handover_confirmed_at || null,
    handover_confirmed_by_client_id: r.handover_confirmed_by_client_id || null,
  };
}

function parseProofAnswers(value) {
  if (!value) return {};
  if (typeof value === 'object') return value;
  if (typeof value !== 'string') return {};
  try {
    const parsed = JSON.parse(value);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch (_) {
    return {};
  }
}

function normalizeCitizenClaimProof(proofAnswers) {
  return {
    item_appearance: String(proofAnswers.item_appearance || '').trim(),
    lost_location: String(proofAnswers.lost_location || '').trim(),
    item_colors: String(proofAnswers.item_colors || '').trim(),
    ownership_evidence: String(proofAnswers.ownership_evidence || '').trim(),
    extra_notes: String(proofAnswers.extra_notes || '').trim()
  };
}

function validateCitizenClaimProof(proofAnswers) {
  const missing = [];
  if (!proofAnswers.item_appearance) missing.push('item_appearance');
  if (!proofAnswers.lost_location) missing.push('lost_location');
  if (!proofAnswers.item_colors) missing.push('item_colors');
  if (!proofAnswers.ownership_evidence) missing.push('ownership_evidence');
  return missing;
}

function isFinalizedCaseStatus(status) {
  const normalized = String(status || '').toUpperCase();
  return normalized === 'RESOLVED' || normalized === 'ARCHIVED' || normalized === 'CLOSED';
}

async function getCaseOwnedByHost(caseId, hostClientId) {
  return db('found_cases')
    .where({ id: Number(caseId), posted_by_client_id: Number(hostClientId) })
    .whereNull('deleted_at')
    .first();
}

function ensureCitizenHostCase(row) {
  if (!row) return false;
  return String(row.category || '').toUpperCase() === 'GENERAL_ITEM' && Boolean(row.posted_by_client_id);
}

function formatClaimForHost(claimRow) {
  return {
    id: claimRow.id,
    case_id: claimRow.case_id,
    claimer_client_id: claimRow.claimer_client_id || null,
    claimer_name: claimRow.claimer_name,
    claimer_phone: claimRow.claimer_phone,
    status: claimRow.status,
    proof_answers: parseProofAnswers(claimRow.proof_answers),
    reviewed_by_client_id: claimRow.reviewed_by_client_id || null,
    reviewed_at: claimRow.reviewed_at || null,
    created_at: claimRow.created_at,
    updated_at: claimRow.updated_at
  };
}

async function computeCitizenCaseStatusAfterClaimReview(trx, caseId, currentStatus) {
  const approvedClaim = await trx('claims')
    .where({ case_id: caseId, status: 'APPROVED' })
    .whereNotNull('claimer_client_id')
    .orderBy('updated_at', 'desc')
    .first();
  if (approvedClaim) {
    return 'CLAIM_SUBMITTED';
  }

  if (String(currentStatus || '').toUpperCase() === 'READY_FOR_PICKUP') {
    return 'READY_FOR_PICKUP';
  }
  return 'UNMATCHED';
}

async function postFoundItem(req, res) {
  try {
    const required = requireFields(req.body, ['title', 'item_type', 'district', 'found_date']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const payload = normalizeItemPayload(req.body);
    if (!isAllowedForCitizen(payload.itemType)) {
      return res.status(400).json({
        message: 'Sensitive items (IDs, passports, bank cards, etc.) must be handed to a district office or police station. Only non-sensitive items can be posted here.'
      });
    }

    const photoPath = req.file ? req.file.path.replace(/\\/g, '/') : null;
    const now = new Date().toISOString();

    const [caseId] = await db('found_cases').insert({
      reference_code: 'PENDING',
      category: 'GENERAL_ITEM',
      item_type: payload.itemType,
      title: payload.title,
      description: payload.description,
      district: payload.district,
      sector: payload.sector || '',
      pickup_point_name: 'Citizen-held',
      found_date: payload.foundDate,
      status: 'UNMATCHED',
      posted_by_client_id: req.user.id,
      holder_location_text: payload.holderLocationText || null,
      photo_path: photoPath,
      created_at: now,
      updated_at: now
    });

    const referenceCode = buildReferenceCode(caseId);
    await db('found_cases').where({ id: caseId }).update({
      reference_code: referenceCode,
      updated_at: new Date().toISOString()
    });

    const createdCase = await db('found_cases').where({ id: caseId }).first();

    return res.status(201).json({
      message: 'Item posted successfully',
      case: {
        id: createdCase.id,
        reference_code: createdCase.reference_code,
        title: createdCase.title,
        item_type: createdCase.item_type,
        district: createdCase.district,
        sector: createdCase.sector,
        status: createdCase.status
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to post item', error: error.message });
  }
}

async function listMyItems(req, res) {
  try {
    const clientId = Number(req.user.id);
    const approvedClaimIdSub = db.raw(
      `(SELECT cl.id FROM claims cl
        WHERE cl.case_id = fc.id
          AND cl.status = 'APPROVED'
          AND cl.claimer_client_id IS NOT NULL
        ORDER BY cl.updated_at DESC LIMIT 1) as approved_claim_id`
    );
    const approvedClaimerNameSub = db.raw(
      `(SELECT cu.full_name FROM claims cl
        JOIN client_users cu ON cu.id = cl.claimer_client_id
        WHERE cl.case_id = fc.id
          AND cl.status = 'APPROVED'
          AND cl.claimer_client_id IS NOT NULL
        ORDER BY cl.updated_at DESC LIMIT 1) as approved_claimer_name`
    );
    const approvedClaimerPhoneSub = db.raw(
      `(SELECT cu.phone FROM claims cl
        JOIN client_users cu ON cu.id = cl.claimer_client_id
        WHERE cl.case_id = fc.id
          AND cl.status = 'APPROVED'
          AND cl.claimer_client_id IS NOT NULL
        ORDER BY cl.updated_at DESC LIMIT 1) as approved_claimer_phone`
    );
    const pendingClaimCountSub = db.raw(
      `(SELECT COUNT(1) FROM claims cl
        WHERE cl.case_id = fc.id
          AND cl.status = 'PENDING'
          AND cl.claimer_client_id IS NOT NULL) as pending_claim_count`
    );
    const chatClaimerNameSub = db.raw(
      `(SELECT cu.full_name FROM chat_messages cm
        JOIN client_users cu ON cu.id = cm.sender_client_id
        WHERE cm.case_id = fc.id AND cm.sender_type = 'CLIENT' AND cm.sender_client_id != ?
        ORDER BY cm.created_at ASC LIMIT 1) as chat_claimer_name`,
      [clientId]
    );
    const chatClaimerPhoneSub = db.raw(
      `(SELECT cu.phone FROM chat_messages cm
        JOIN client_users cu ON cu.id = cm.sender_client_id
        WHERE cm.case_id = fc.id AND cm.sender_type = 'CLIENT' AND cm.sender_client_id != ?
        ORDER BY cm.created_at ASC LIMIT 1) as chat_claimer_phone`,
      [clientId]
    );

    const rows = await db('found_cases as fc')
      .where('fc.posted_by_client_id', clientId)
      .whereNull('fc.deleted_at')
      .select(
        'fc.id',
        'fc.reference_code',
        'fc.title',
        'fc.description',
        'fc.item_type',
        'fc.district',
        'fc.sector',
        'fc.status',
        'fc.found_date',
        'fc.created_at',
        'fc.photo_path',
        'fc.holder_location_text',
        'fc.handover_confirmation_requested_at',
        'fc.handover_confirmation_requested_by_client_id',
        'fc.handover_confirmed_at',
        'fc.handover_confirmed_by_client_id',
        approvedClaimIdSub,
        pendingClaimCountSub,
        approvedClaimerNameSub,
        approvedClaimerPhoneSub,
        chatClaimerNameSub,
        chatClaimerPhoneSub
      )
      .orderBy('fc.created_at', 'desc')
      .limit(50);

    const shaped = rows.map((row) =>
      shapeItemRow({
        ...row,
        claimer_name: row.approved_claimer_name || row.chat_claimer_name || null,
        claimer_phone: row.approved_claimer_phone || row.chat_claimer_phone || null
      })
    );
    return res.json(shaped);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load your items', error: error.message });
  }
}

async function updateMyItem(req, res) {
  try {
    const caseId = Number(req.params.id);
    const row = await db('found_cases')
      .where({ id: caseId, posted_by_client_id: req.user.id })
      .whereNull('deleted_at')
      .first();

    if (!row) {
      return res.status(404).json({ message: 'Item not found or not yours' });
    }

    const payload = normalizeItemPayload(req.body);
    if (!payload.title || !payload.itemType || !payload.district || !payload.foundDate) {
      return res.status(400).json({ message: 'Title, item type, district, and found date are required' });
    }
    if (!isAllowedForCitizen(payload.itemType)) {
      return res.status(400).json({ message: 'Only non-sensitive citizen-held items can be edited here' });
    }

    await db('found_cases').where({ id: caseId }).update({
      title: payload.title,
      description: payload.description,
      item_type: payload.itemType,
      district: payload.district,
      sector: payload.sector || '',
      found_date: payload.foundDate,
      holder_location_text: payload.holderLocationText || null,
      updated_at: new Date().toISOString()
    });

    const updated = await db('found_cases').where({ id: caseId }).first();
    return res.json({
      message: 'Item updated successfully',
      item: shapeItemRow(updated)
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update item', error: error.message });
  }
}

async function deleteMyItem(req, res) {
  try {
    const caseId = Number(req.params.id);
    const row = await db('found_cases')
      .where({ id: caseId, posted_by_client_id: req.user.id })
      .whereNull('deleted_at')
      .first();

    if (!row) {
      return res.status(404).json({ message: 'Item not found or not yours' });
    }

    await db('found_cases').where({ id: caseId }).update({
      deleted_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    });

    return res.json({ message: 'Item removed' });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete item', error: error.message });
  }
}

async function submitCitizenClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    if (!Number.isFinite(caseId)) {
      return res.status(400).json({ message: 'Invalid case id' });
    }

    const caseRow = await db('found_cases')
      .where({ id: caseId })
      .whereNull('deleted_at')
      .first();

    if (!caseRow) {
      return res.status(404).json({ message: 'Item not found' });
    }
    if (!ensureCitizenHostCase(caseRow)) {
      return res.status(403).json({ message: 'This item does not use citizen-to-citizen claim review.' });
    }
    if (Number(caseRow.posted_by_client_id) === Number(req.user.id)) {
      return res.status(400).json({ message: 'You cannot claim your own posted item.' });
    }
    if (isFinalizedCaseStatus(caseRow.status)) {
      return res.status(400).json({ message: 'This item is no longer available for new claims.' });
    }

    const proofRaw = req.body?.proof_answers;
    if (!proofRaw || typeof proofRaw !== 'object') {
      return res.status(400).json({ message: 'proof_answers are required' });
    }

    const proofAnswers = normalizeCitizenClaimProof(proofRaw);
    const missingProof = validateCitizenClaimProof(proofAnswers);
    if (missingProof.length > 0) {
      return res.status(400).json({
        message: 'Missing required ownership details',
        missing: missingProof
      });
    }

    const existingActiveClaim = await db('claims')
      .where({
        case_id: caseId,
        claimer_client_id: req.user.id
      })
      .whereNot({ status: 'REJECTED' })
      .first();

    if (existingActiveClaim) {
      return res.status(409).json({
        message: 'You already have an active claim for this item.',
        claim_id: existingActiveClaim.id,
        claim_status: existingActiveClaim.status
      });
    }

    const now = new Date().toISOString();
    const claimerName =
      String(req.body?.claimer_name || '').trim() || String(req.user.full_name || '').trim();
    const claimerPhone =
      String(req.body?.claimer_phone || '').trim() || String(req.user.phone || '').trim();

    const [claimId] = await db('claims').insert({
      case_id: caseId,
      claimer_client_id: req.user.id,
      claimer_name: claimerName || 'Citizen',
      claimer_phone: claimerPhone || '',
      proof_answers: JSON.stringify(proofAnswers),
      otp_verified: false,
      status: 'PENDING',
      created_at: now,
      updated_at: now
    });

    await db('audit_log').insert({
      user_id: null,
      case_id: caseId,
      action: 'CITIZEN_CLAIM_SUBMITTED',
      details: JSON.stringify({
        claim_id: claimId,
        claimer_client_id: req.user.id
      }),
      ip_address: req.ip,
      timestamp: now
    });

    return res.status(201).json({
      claim_id: claimId,
      claim_status: 'PENDING',
      case_status: caseRow.status
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to submit claim', error: error.message });
  }
}

async function getMyCitizenClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    if (!Number.isFinite(caseId)) {
      return res.status(400).json({ message: 'Invalid case id' });
    }

    const caseRow = await db('found_cases')
      .where({ id: caseId })
      .whereNull('deleted_at')
      .first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Item not found' });
    }
    if (!ensureCitizenHostCase(caseRow)) {
      return res.status(403).json({ message: 'This item does not use citizen-to-citizen claim review.' });
    }

    const claim = await db('claims')
      .where({
        case_id: caseId,
        claimer_client_id: req.user.id
      })
      .orderBy('created_at', 'desc')
      .first();

    if (!claim) {
      return res.json({ claim: null });
    }

    return res.json({
      claim: {
        id: claim.id,
        status: claim.status,
        proof_answers: parseProofAnswers(claim.proof_answers),
        created_at: claim.created_at,
        updated_at: claim.updated_at
      },
      can_chat: String(claim.status || '').toUpperCase() === 'APPROVED'
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load claim status', error: error.message });
  }
}

async function listItemClaims(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await getCaseOwnedByHost(caseId, req.user.id);
    if (!caseRow) {
      return res.status(404).json({ message: 'Item not found or not yours' });
    }
    if (!ensureCitizenHostCase(caseRow)) {
      return res.status(403).json({ message: 'Claim review is only available for citizen-held items.' });
    }

    const rows = await db('claims as cl')
      .leftJoin('client_users as cu', 'cu.id', 'cl.claimer_client_id')
      .where('cl.case_id', caseId)
      .whereNotNull('cl.claimer_client_id')
      .select(
        'cl.id',
        'cl.case_id',
        'cl.claimer_client_id',
        'cl.claimer_name',
        'cl.claimer_phone',
        'cl.status',
        'cl.proof_answers',
        'cl.reviewed_by_client_id',
        'cl.reviewed_at',
        'cl.created_at',
        'cl.updated_at',
        'cu.full_name as claimer_account_name',
        'cu.phone as claimer_account_phone'
      )
      .orderByRaw(`
        CASE cl.status
          WHEN 'PENDING' THEN 0
          WHEN 'APPROVED' THEN 1
          ELSE 2
        END ASC
      `)
      .orderBy('cl.created_at', 'desc');

    return res.json(rows.map((row) => ({
      ...formatClaimForHost(row),
      claimer_name: row.claimer_name || row.claimer_account_name || 'Citizen',
      claimer_phone: row.claimer_phone || row.claimer_account_phone || ''
    })));
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load item claims', error: error.message });
  }
}

async function approveItemClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const claimId = Number(req.params.claimId);
    if (!Number.isFinite(caseId) || !Number.isFinite(claimId)) {
      return res.status(400).json({ message: 'Invalid case or claim id' });
    }

    const caseRow = await getCaseOwnedByHost(caseId, req.user.id);
    if (!caseRow) {
      return res.status(404).json({ message: 'Item not found or not yours' });
    }
    if (!ensureCitizenHostCase(caseRow)) {
      return res.status(403).json({ message: 'Claim review is only available for citizen-held items.' });
    }
    if (isFinalizedCaseStatus(caseRow.status)) {
      return res.status(400).json({ message: 'This item is already finalized.' });
    }

    const selectedClaim = await db('claims')
      .where({ id: claimId, case_id: caseId })
      .whereNotNull('claimer_client_id')
      .first();
    if (!selectedClaim) {
      return res.status(404).json({ message: 'Claim not found' });
    }
    if (String(selectedClaim.status || '').toUpperCase() === 'REJECTED') {
      return res.status(400).json({ message: 'Rejected claims cannot be approved for chat.' });
    }

    const now = new Date().toISOString();
    await db.transaction(async (trx) => {
      await trx('claims')
        .where({ case_id: caseId })
        .whereNot({ id: claimId })
        .whereIn('status', ['PENDING', 'APPROVED'])
        .whereNotNull('claimer_client_id')
        .update({
          status: 'REJECTED',
          reviewed_by_client_id: req.user.id,
          reviewed_at: now,
          updated_at: now
        });

      await trx('claims')
        .where({ id: claimId })
        .update({
          status: 'APPROVED',
          reviewed_by_client_id: req.user.id,
          reviewed_at: now,
          updated_at: now
        });

      await trx('found_cases')
        .where({ id: caseId })
        .update({
          status: 'CLAIM_SUBMITTED',
          handover_confirmation_requested_at: null,
          handover_confirmation_requested_by_client_id: null,
          handover_confirmed_at: null,
          handover_confirmed_by_client_id: null,
          updated_at: now
        });
    });

    broadcastToCase(caseId, { type: 'status_change', status: 'CLAIM_SUBMITTED' });

    return res.json({
      message: 'Claim approved. Chat is now unlocked for this claimant.',
      case_status: 'CLAIM_SUBMITTED',
      claim_id: claimId,
      claim_status: 'APPROVED'
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to approve claim', error: error.message });
  }
}

async function rejectItemClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const claimId = Number(req.params.claimId);
    if (!Number.isFinite(caseId) || !Number.isFinite(claimId)) {
      return res.status(400).json({ message: 'Invalid case or claim id' });
    }

    const caseRow = await getCaseOwnedByHost(caseId, req.user.id);
    if (!caseRow) {
      return res.status(404).json({ message: 'Item not found or not yours' });
    }
    if (!ensureCitizenHostCase(caseRow)) {
      return res.status(403).json({ message: 'Claim review is only available for citizen-held items.' });
    }
    if (isFinalizedCaseStatus(caseRow.status) || String(caseRow.status || '').toUpperCase() === 'READY_FOR_PICKUP') {
      return res.status(400).json({ message: 'Claims cannot be changed at this stage.' });
    }

    const claim = await db('claims')
      .where({ id: claimId, case_id: caseId })
      .whereNotNull('claimer_client_id')
      .first();
    if (!claim) {
      return res.status(404).json({ message: 'Claim not found' });
    }

    const now = new Date().toISOString();
    let nextStatus = 'UNMATCHED';
    await db.transaction(async (trx) => {
      await trx('claims')
        .where({ id: claimId })
        .update({
          status: 'REJECTED',
          reviewed_by_client_id: req.user.id,
          reviewed_at: now,
          updated_at: now
        });

      nextStatus = await computeCitizenCaseStatusAfterClaimReview(trx, caseId, caseRow.status);
      await trx('found_cases')
        .where({ id: caseId })
        .update({
          status: nextStatus,
          updated_at: now
        });
    });

    broadcastToCase(caseId, { type: 'status_change', status: nextStatus });

    return res.json({
      message: 'Claim rejected.',
      case_status: nextStatus,
      claim_id: claimId,
      claim_status: 'REJECTED'
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to reject claim', error: error.message });
  }
}

async function releaseItem(req, res) {
  try {
    const caseId = Number(req.params.id);
    const row = await db('found_cases')
      .where({ id: caseId, posted_by_client_id: req.user.id })
      .whereNull('deleted_at')
      .first();
    if (!row) return res.status(404).json({ message: 'Item not found or not yours' });
    if (String(row.status).toUpperCase() !== 'CLAIM_SUBMITTED') {
      return res.status(400).json({ message: 'Item must be in CLAIM_SUBMITTED status to release' });
    }
    if (ensureCitizenHostCase(row)) {
      const approvedClaim = await db('claims')
        .where({ case_id: caseId, status: 'APPROVED' })
        .whereNotNull('claimer_client_id')
        .first();
      if (!approvedClaim) {
        return res.status(400).json({ message: 'Approve a claimant for chat before releasing this item.' });
      }
    }
    await db('found_cases').where({ id: caseId }).update({
      status: 'READY_FOR_PICKUP',
      handover_confirmation_requested_at: null,
      handover_confirmation_requested_by_client_id: null,
      handover_confirmed_at: null,
      handover_confirmed_by_client_id: null,
      updated_at: new Date().toISOString()
    });
    broadcastToCase(caseId, { type: 'status_change', status: 'READY_FOR_PICKUP' });
    return res.json({ message: 'Item released for pickup', status: 'READY_FOR_PICKUP' });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to release item', error: error.message });
  }
}

async function requestHandoverConfirmation(req, res) {
  try {
    const caseId = Number(req.params.id);
    const row = await db('found_cases')
      .where({ id: caseId, posted_by_client_id: req.user.id })
      .whereNull('deleted_at')
      .first();
    if (!row) return res.status(404).json({ message: 'Item not found or not yours' });
    if (String(row.status).toUpperCase() !== 'READY_FOR_PICKUP') {
      return res.status(400).json({ message: 'Item must be in READY_FOR_PICKUP status before confirmation can be requested' });
    }

    if (ensureCitizenHostCase(row)) {
      const approvedClaim = await db('claims')
        .where({ case_id: caseId, status: 'APPROVED' })
        .whereNotNull('claimer_client_id')
        .first();
      if (!approvedClaim) {
        return res.status(400).json({ message: 'No approved claimant is linked to this item.' });
      }
    }

    const hasClaimer = await db('chat_messages')
      .where({ case_id: caseId, sender_type: 'CLIENT' })
      .whereNot({ sender_client_id: req.user.id })
      .first();
    if (!hasClaimer) {
      return res.status(400).json({ message: 'No claimer conversation was found for this item yet' });
    }

    const now = new Date().toISOString();
    await db('found_cases').where({ id: caseId }).update({
      handover_confirmation_requested_at: now,
      handover_confirmation_requested_by_client_id: req.user.id,
      updated_at: now
    });

    broadcastToCase(caseId, {
      type: 'handover_confirmation_requested',
      requested_at: now,
      requested_by_client_id: req.user.id
    });

    return res.json({
      message: 'Owner confirmation requested',
      handover_confirmation_requested_at: now,
      status: 'READY_FOR_PICKUP'
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to request handover confirmation', error: error.message });
  }
}

async function resolveItem(req, res) {
  try {
    const caseId = Number(req.params.id);
    const row = await db('found_cases')
      .where({ id: caseId })
      .whereNull('deleted_at')
      .first();
    if (!row) return res.status(404).json({ message: 'Item not found' });
    if (String(row.status).toUpperCase() !== 'READY_FOR_PICKUP') {
      return res.status(400).json({ message: 'Item must be in READY_FOR_PICKUP status to resolve' });
    }
    if (!row.handover_confirmation_requested_at) {
      return res.status(400).json({ message: 'The host must request handover confirmation first' });
    }
    if (Number(row.posted_by_client_id) === Number(req.user.id)) {
      return res.status(403).json({ message: 'The host cannot confirm receipt on behalf of the claimant' });
    }

    if (ensureCitizenHostCase(row)) {
      const approvedClaim = await db('claims')
        .where({ case_id: caseId, status: 'APPROVED' })
        .whereNotNull('claimer_client_id')
        .first();
      if (!approvedClaim || Number(approvedClaim.claimer_client_id) !== Number(req.user.id)) {
        return res.status(403).json({ message: 'Only the approved claimant can confirm handover for this item.' });
      }
    }

    const hasMsgs = await db('chat_messages')
      .where({ case_id: caseId, sender_client_id: req.user.id })
      .first();
    if (!hasMsgs) {
      return res.status(403).json({ message: 'You are not part of this item chat' });
    }

    const now = new Date().toISOString();
    await db('found_cases').where({ id: caseId }).update({
      status: 'RESOLVED',
      handover_confirmed_at: now,
      handover_confirmed_by_client_id: req.user.id,
      updated_at: now
    });

    broadcastToCase(caseId, {
      type: 'status_change',
      status: 'RESOLVED'
    });
    broadcastToCase(caseId, {
      type: 'handover_confirmed',
      confirmed_at: now,
      confirmed_by_client_id: req.user.id
    });

    return res.json({ message: 'Item marked as handed over', status: 'RESOLVED' });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to resolve item', error: error.message });
  }
}

module.exports = {
  postFoundItem,
  submitCitizenClaim,
  getMyCitizenClaim,
  listMyItems,
  listItemClaims,
  approveItemClaim,
  rejectItemClaim,
  updateMyItem,
  deleteMyItem,
  releaseItem,
  requestHandoverConfirmation,
  resolveItem
};
