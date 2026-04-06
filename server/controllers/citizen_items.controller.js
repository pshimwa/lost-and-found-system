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
    handover_confirmation_requested_at: r.handover_confirmation_requested_at || null,
    handover_confirmation_requested_by_client_id: r.handover_confirmation_requested_by_client_id || null,
    handover_confirmed_at: r.handover_confirmed_at || null,
    handover_confirmed_by_client_id: r.handover_confirmed_by_client_id || null,
  };
}

function shouldPromoteCitizenChatStatus(row) {
  const status = String(row?.status || '').toUpperCase();
  if (!['UNMATCHED', 'MATCHED', 'NOTIFIED'].includes(status)) {
    return false;
  }
  return Boolean(
    String(row?.claimer_name || '').trim() ||
        String(row?.claimer_phone || '').trim()
  );
}

async function syncCitizenChatClaimStatuses(rows) {
  const idsToPromote = rows
    .filter(shouldPromoteCitizenChatStatus)
    .map((row) => Number(row.id))
    .filter((id) => Number.isFinite(id));

  if (!idsToPromote.length) {
    return rows;
  }

  const now = new Date().toISOString();
  await db('found_cases')
    .whereIn('id', idsToPromote)
    .update({
      status: 'CLAIM_SUBMITTED',
      updated_at: now
    });

  return rows.map((row) => {
    if (idsToPromote.includes(Number(row.id))) {
      return {
        ...row,
        status: 'CLAIM_SUBMITTED'
      };
    }
    return row;
  });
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
    const claimerNameSub = db.raw(
      `(SELECT cu.full_name FROM chat_messages cm
        JOIN client_users cu ON cu.id = cm.sender_client_id
        WHERE cm.case_id = fc.id AND cm.sender_type = 'CLIENT' AND cm.sender_client_id != ?
        ORDER BY cm.created_at ASC LIMIT 1) as claimer_name`,
      [clientId]
    );
    const claimerPhoneSub = db.raw(
      `(SELECT cu.phone FROM chat_messages cm
        JOIN client_users cu ON cu.id = cm.sender_client_id
        WHERE cm.case_id = fc.id AND cm.sender_type = 'CLIENT' AND cm.sender_client_id != ?
        ORDER BY cm.created_at ASC LIMIT 1) as claimer_phone`,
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
        claimerNameSub,
        claimerPhoneSub
      )
      .orderBy('fc.created_at', 'desc')
      .limit(50);

    const syncedRows = await syncCitizenChatClaimStatuses(rows);
    return res.json(syncedRows.map(shapeItemRow));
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
  listMyItems,
  updateMyItem,
  deleteMyItem,
  releaseItem,
  requestHandoverConfirmation,
  resolveItem
};
