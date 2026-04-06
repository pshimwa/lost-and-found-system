const db = require('../config/database');
const path = require('path');

function messageSenderNameSql() {
  return `
    CASE
      WHEN cm.sender_type = 'CLIENT' THEN cu.full_name
      WHEN cm.sender_type IN ('STAFF', 'ADMIN', 'SUPERVISOR') THEN u.full_name
      ELSE cm.sender_type
    END
  `;
}

function shouldPromoteCitizenChatStatus(row) {
  const status = String(row?.status || '').toUpperCase();
  if (!['UNMATCHED', 'MATCHED', 'NOTIFIED'].includes(status)) {
    return false;
  }
  return Number(row?.is_my_item) === 1
    ? Boolean(String(row?.counterpart_name || '').trim() || String(row?.counterpart_phone || '').trim())
    : true;
}

async function syncCitizenChatClaimStatuses(rows) {
  const idsToPromote = rows
    .filter(shouldPromoteCitizenChatStatus)
    .map((row) => Number(row.case_id))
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
    if (idsToPromote.includes(Number(row.case_id))) {
      return {
        ...row,
        status: 'CLAIM_SUBMITTED'
      };
    }
    return row;
  });
}

async function loadChatMessages(caseId) {
  return db('chat_messages as cm')
    .leftJoin('client_users as cu', 'cu.id', 'cm.sender_client_id')
    .leftJoin('users as u', 'u.id', 'cm.sender_staff_id')
    .where('cm.case_id', caseId)
    .select(
      'cm.id',
      'cm.case_id',
      'cm.sender_client_id',
      'cm.sender_staff_id',
      'cm.sender_type',
      'cm.message_text',
      'cm.image_path',
      'cm.location_lat',
      'cm.location_lng',
      'cm.location_label',
      'cm.created_at',
      db.raw(`${messageSenderNameSql()} as sender_name`)
    )
    .orderBy('cm.created_at', 'asc')
    .limit(200);
}

async function getChatMessages(req, res) {
  try {
    const caseId = Number(req.params.caseId);

    const caseRow = await db('found_cases')
      .where({ id: caseId })
      .whereNull('deleted_at')
      .first();

    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    // Clients can only read chats for cases they are involved in
    if (req.user.role === 'CLIENT') {
      const isFinderOrClaimer = caseRow.posted_by_client_id === req.user.id;
      if (!isFinderOrClaimer) {
        // Check if they have started a chat on this case
        const hasMsgs = await db('chat_messages')
          .where({ case_id: caseId, sender_client_id: req.user.id })
          .first();
        if (!hasMsgs) {
          return res.status(403).json({ message: 'Not authorized to view this chat' });
        }
      }
    }

    const messages = await loadChatMessages(caseId);

    return res.json(messages);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load messages', error: error.message });
  }
}

async function uploadChatImage(req, res) {
  try {
    if (!req.file) {
      return res.status(400).json({ message: 'No image uploaded' });
    }

    const imageUrl = req.file.path.replace(/\\/g, '/');
    return res.json({ image_path: imageUrl });
  } catch (error) {
    return res.status(500).json({ message: 'Image upload failed', error: error.message });
  }
}

// Citizen: list all cases they posted that have at least one chat message
async function listMyChats(req, res) {
  try {
    const clientId = req.user.id;
    const clientIdNum = Number(clientId);

    const rows = await db('found_cases as fc')
      .join('chat_messages as cm', 'cm.case_id', 'fc.id')
      .leftJoin('client_users as poster', 'poster.id', 'fc.posted_by_client_id')
      .where((builder) => {
        builder
          .where('fc.posted_by_client_id', clientId)
          .orWhere((inner) => {
            inner
              .where('cm.sender_client_id', clientId)
              .whereNot('fc.posted_by_client_id', clientId);
          });
      })
      .whereNull('fc.deleted_at')
      .select(
        'fc.id as case_id',
        'fc.reference_code',
        'fc.title',
        'fc.status',
        'fc.district',
        'fc.holder_location_text',
        'fc.handover_confirmation_requested_at',
        'fc.handover_confirmation_requested_by_client_id',
        'fc.handover_confirmed_at',
        'fc.handover_confirmed_by_client_id',
        db.raw(`CASE WHEN fc.posted_by_client_id = ? THEN 1 ELSE 0 END as is_my_item`, [clientIdNum]),
        db.raw(`
          CASE
            WHEN fc.posted_by_client_id = ? THEN (
              SELECT cu.full_name
              FROM chat_messages cm2
              JOIN client_users cu ON cu.id = cm2.sender_client_id
              WHERE cm2.case_id = fc.id
                AND cm2.sender_type = 'CLIENT'
                AND cm2.sender_client_id IS NOT NULL
                AND cm2.sender_client_id != ?
              ORDER BY cm2.created_at ASC
              LIMIT 1
            )
            ELSE poster.full_name
          END as counterpart_name
        `, [clientIdNum, clientIdNum]),
        db.raw(`
          CASE
            WHEN fc.posted_by_client_id = ? THEN (
              SELECT cu.phone
              FROM chat_messages cm2
              JOIN client_users cu ON cu.id = cm2.sender_client_id
              WHERE cm2.case_id = fc.id
                AND cm2.sender_type = 'CLIENT'
                AND cm2.sender_client_id IS NOT NULL
                AND cm2.sender_client_id != ?
              ORDER BY cm2.created_at ASC
              LIMIT 1
            )
            ELSE poster.phone
          END as counterpart_phone
        `, [clientIdNum, clientIdNum]),
        db.raw(`
          CASE
            WHEN fc.posted_by_client_id = ? THEN 'CLAIMER'
            ELSE 'HOST'
          END as counterpart_role
        `, [clientIdNum]),
        db.raw('MAX(cm.created_at) as last_message_at'),
        db.raw('COUNT(cm.id) as message_count'),
        db.raw(
          `(SELECT cm2.message_text FROM chat_messages cm2 WHERE cm2.case_id = fc.id ORDER BY cm2.created_at DESC LIMIT 1) as last_message_text`
        ),
        db.raw(
          `(SELECT cm2.sender_type FROM chat_messages cm2 WHERE cm2.case_id = fc.id ORDER BY cm2.created_at DESC LIMIT 1) as last_sender_type`
        ),
        db.raw(
          `(SELECT COUNT(DISTINCT cm2.sender_client_id) FROM chat_messages cm2 WHERE cm2.case_id = fc.id AND cm2.sender_client_id IS NOT NULL AND cm2.sender_client_id != ${clientIdNum}) as unique_claimers`
        ),
        db.raw(
          `(SELECT cu.full_name FROM chat_messages cm2
            JOIN client_users cu ON cu.id = cm2.sender_client_id
            WHERE cm2.case_id = fc.id AND cm2.sender_type = 'CLIENT' AND cm2.sender_client_id != ${clientIdNum}
            ORDER BY cm2.created_at ASC LIMIT 1) as claimer_name`
        ),
        db.raw(
          `(SELECT cu.phone FROM chat_messages cm2
            JOIN client_users cu ON cu.id = cm2.sender_client_id
            WHERE cm2.case_id = fc.id AND cm2.sender_type = 'CLIENT' AND cm2.sender_client_id != ${clientIdNum}
            ORDER BY cm2.created_at ASC LIMIT 1) as claimer_phone`
        )
      )
      .groupBy('fc.id')
      .orderBy('last_message_at', 'desc');

    const syncedRows = await syncCitizenChatClaimStatuses(rows);
    return res.json(syncedRows);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load chats', error: error.message });
  }
}

// Admin: view all chats for a case (no client restriction)
async function adminGetChatMessages(req, res) {
  try {
    const caseId = Number(req.params.caseId);
    const messages = await loadChatMessages(caseId);
    return res.json(messages);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load messages', error: error.message });
  }
}

module.exports = { getChatMessages, uploadChatImage, adminGetChatMessages, listMyChats };
