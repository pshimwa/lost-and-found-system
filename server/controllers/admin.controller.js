const bcrypt = require('bcryptjs');
const db = require('../config/database');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const { decryptPayload } = require('../services/deletedCaseBackupService');
const { sendSms } = require('../services/twilioService');

const FOUND_CASE_FIELDS = [
  'reference_code',
  'category',
  'item_type',
  'document_number',
  'title',
  'description',
  'district',
  'sector',
  'pickup_point_name',
  'found_date',
  'status',
  'matched_person_id',
  'photo_path',
  'created_by',
  'resolved_by',
  'resolved_at',
  'created_at',
  'updated_at',
  'matched_lost_case_id',
  'finder_details',
  'last_notified_details',
  'resolution_details',
  'document_details',
  'inventory_tracking_enabled',
  'is_frozen',
  'frozen_by',
  'frozen_at',
  'freeze_reason'
];

const CLAIM_FIELDS = [
  'claimer_name',
  'claimer_phone',
  'proof_answers',
  'otp_verified',
  'status',
  'supervisor_approved_by',
  'created_at',
  'updated_at'
];

const NOTIFICATION_FIELDS = [
  'channel',
  'recipient',
  'message',
  'twilio_sid',
  'status',
  'sent_at',
  'created_at',
  'updated_at',
  'recipient_details'
];

const INVENTORY_FIELDS = [
  'movement_type',
  'handled_by',
  'notes',
  'timestamp'
];

function pickFields(source, allowedFields) {
  return allowedFields.reduce((acc, field) => {
    if (source[field] !== undefined) {
      acc[field] = source[field];
    }
    return acc;
  }, {});
}

function stringifyAuditDetails(details) {
  if (details === undefined || details === null) {
    return null;
  }
  return typeof details === 'string' ? details : JSON.stringify(details);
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

function parseJsonObject(value) {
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

async function listUsers(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('users').select('id', 'full_name', 'email', 'role', 'district', 'is_active', 'created_at');

    if (req.query.role) {
      query.where('role', req.query.role.toUpperCase());
    }

    if (req.query.district) {
      query.where('district', req.query.district);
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
    return res.status(500).json({ message: 'Failed to list users', error: error.message });
  }
}

async function createUser(req, res) {
  try {
    const required = requireFields(req.body, ['full_name', 'email', 'password', 'role']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const existing = await db('users').where({ email: req.body.email }).first();
    if (existing) {
      return res.status(409).json({ message: 'User with this email already exists' });
    }

    const passwordHash = await bcrypt.hash(req.body.password, 12);

    const insertResult = await db('users').insert({
      full_name: req.body.full_name,
      email: req.body.email,
      password_hash: passwordHash,
      role: req.body.role.toUpperCase(),
      district: req.body.district || null,
      is_active: true,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    });

    const userId = Array.isArray(insertResult) ? insertResult[0] : insertResult;
    const created = await db('users')
      .where({ id: userId })
      .select('id', 'full_name', 'email', 'role', 'district', 'is_active', 'created_at')
      .first();

    if (req.audit) {
      await req.audit({
        action: 'USER_CREATED',
        details: { user_id: userId, role: created.role }
      });
    }

    return res.status(201).json(created);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to create user', error: error.message });
  }
}

async function updateUser(req, res) {
  try {
    const userId = Number(req.params.id);
    const existing = await db('users').where({ id: userId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'User not found' });
    }

    const payload = {
      updated_at: new Date().toISOString()
    };

    const allowed = ['full_name', 'email', 'role', 'district', 'is_active'];
    for (const field of allowed) {
      if (req.body[field] !== undefined) {
        payload[field] = field === 'role' ? req.body[field].toUpperCase() : req.body[field];
      }
    }

    if (payload.email) {
      const duplicate = await db('users')
        .where({ email: payload.email })
        .whereNot({ id: userId })
        .first();
      if (duplicate) {
        return res.status(409).json({ message: 'User with this email already exists' });
      }
    }

    if (req.body.password) {
      payload.password_hash = await bcrypt.hash(req.body.password, 12);
    }

    const nextRole = payload.role ?? existing.role;
    const nextIsActive = payload.is_active ?? existing.is_active;
    const wouldRemoveLastActiveAdmin =
      String(existing.role || '').toUpperCase() === 'ADMIN' &&
      existing.is_active === true &&
      (String(nextRole || '').toUpperCase() !== 'ADMIN' || nextIsActive === false);

    if (wouldRemoveLastActiveAdmin) {
      const adminCountRow = await db('users')
        .where({ role: 'ADMIN', is_active: true })
        .count({ count: '*' })
        .first();
      if (Number(adminCountRow?.count || 0) <= 1) {
        return res.status(400).json({
          message: 'The last active admin user cannot be deactivated or changed to another role'
        });
      }
    }

    await db('users').where({ id: userId }).update(payload);

    if (req.audit) {
      await req.audit({
        action: 'USER_UPDATED',
        details: { user_id: userId, fields: Object.keys(payload) }
      });
    }

    const updated = await db('users')
      .where({ id: userId })
      .select('id', 'full_name', 'email', 'role', 'district', 'is_active', 'created_at')
      .first();

    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update user', error: error.message });
  }
}

async function deactivateUser(req, res) {
  try {
    const userId = Number(req.params.id);
    const existing = await db('users').where({ id: userId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'User not found' });
    }

    if (req.user?.id === userId) {
      return res.status(400).json({ message: 'You cannot delete your own user account' });
    }

    if (String(existing.role || '').toUpperCase() === 'ADMIN' && existing.is_active === true) {
      const adminCountRow = await db('users')
        .where({ role: 'ADMIN', is_active: true })
        .count({ count: '*' })
        .first();
      if (Number(adminCountRow?.count || 0) <= 1) {
        return res.status(400).json({ message: 'The last active admin user cannot be deleted' });
      }
    }

    await db('users').where({ id: userId }).del();

    if (req.audit) {
      await req.audit({
        action: 'USER_DELETED',
        details: { user_id: userId, email: existing.email, role: existing.role }
      });
    }

    return res.json({ message: 'User deleted', user_id: userId });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete user', error: error.message });
  }
}

async function listClientUsers(req, res) {
  try {
    const hasIsSuspended = await db.schema.hasColumn('client_users', 'is_suspended');
    const hasSuspendedAt = await db.schema.hasColumn('client_users', 'suspended_at');
    const hasSuspendedReason = await db.schema.hasColumn('client_users', 'suspended_reason');
    const hasSuspendedBy = await db.schema.hasColumn('client_users', 'suspended_by');
    const pagination = sanitizePagination(req.query);
    const query = db('client_users')
      .select(
        'id',
        'full_name',
        'phone',
        'email',
        ...(hasIsSuspended ? ['is_suspended'] : [db.raw('0 as is_suspended')]),
        ...(hasSuspendedAt ? ['suspended_at'] : [db.raw('NULL as suspended_at')]),
        ...(hasSuspendedReason ? ['suspended_reason'] : [db.raw('NULL as suspended_reason')]),
        ...(hasSuspendedBy ? ['suspended_by'] : [db.raw('NULL as suspended_by')]),
        'created_at'
      );

    const q = String(req.query.q || '').trim();
    if (q) {
      query.where((builder) => {
        builder
          .where('full_name', 'like', `%${q}%`)
          .orWhere('phone', 'like', `%${q}%`)
          .orWhere('email', 'like', `%${q}%`);
      });
    }

    if (hasIsSuspended && req.query.suspended !== undefined) {
      query.where('is_suspended', parseBooleanInput(req.query.suspended, false));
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
    return res.status(500).json({ message: 'Failed to list citizen accounts', error: error.message });
  }
}

async function setClientUserSuspension(req, res) {
  try {
    const hasIsSuspended = await db.schema.hasColumn('client_users', 'is_suspended');
    const hasSuspendedAt = await db.schema.hasColumn('client_users', 'suspended_at');
    const hasSuspendedReason = await db.schema.hasColumn('client_users', 'suspended_reason');
    const hasSuspendedBy = await db.schema.hasColumn('client_users', 'suspended_by');
    if (!hasIsSuspended || !hasSuspendedAt || !hasSuspendedBy || !hasSuspendedReason) {
      return res.status(400).json({
        message: 'Citizen suspension fields are missing. Run database migrations first.'
      });
    }

    const clientId = Number(req.params.id);
    const existing = await db('client_users').where({ id: clientId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'Citizen account not found' });
    }

    const suspend = parseBooleanInput(req.body?.suspended, false);
    const now = new Date().toISOString();
    const payload = {
      is_suspended: suspend,
      suspended_at: suspend ? now : null,
      suspended_by: suspend ? req.user.id : null,
      suspended_reason: suspend ? String(req.body?.reason || '').trim() || null : null,
      updated_at: now
    };

    await db('client_users').where({ id: clientId }).update(payload);

    if (req.audit) {
      await req.audit({
        action: suspend ? 'CITIZEN_ACCOUNT_SUSPENDED' : 'CITIZEN_ACCOUNT_UNSUSPENDED',
        details: {
          client_user_id: clientId,
          reason: payload.suspended_reason || null
        }
      });
    }

    const updated = await db('client_users')
      .where({ id: clientId })
      .select(
        'id',
        'full_name',
        'phone',
        'email',
        'is_suspended',
        'suspended_at',
        'suspended_reason',
        'suspended_by',
        'created_at'
      )
      .first();

    return res.json(updated);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update citizen suspension', error: error.message });
  }
}

async function deleteClientUser(req, res) {
  try {
    const clientId = Number(req.params.id);
    const existing = await db('client_users').where({ id: clientId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'Citizen account not found' });
    }

    await db('client_users').where({ id: clientId }).del();

    if (req.audit) {
      await req.audit({
        action: 'CITIZEN_ACCOUNT_DELETED',
        details: {
          client_user_id: clientId,
          phone: existing.phone,
          email: existing.email
        }
      });
    }

    return res.json({ message: 'Citizen account deleted', client_user_id: clientId });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete citizen account', error: error.message });
  }
}

async function getClientUserDetails(req, res) {
  try {
    const clientId = Number(req.params.id);
    if (!Number.isFinite(clientId)) {
      return res.status(400).json({ message: 'Invalid citizen id' });
    }

    const hasIsSuspended = await db.schema.hasColumn('client_users', 'is_suspended');
    const hasSuspendedAt = await db.schema.hasColumn('client_users', 'suspended_at');
    const hasSuspendedReason = await db.schema.hasColumn('client_users', 'suspended_reason');
    const hasSuspendedBy = await db.schema.hasColumn('client_users', 'suspended_by');
    const hasClaimClaimerClientId = await db.schema.hasColumn('claims', 'claimer_client_id');
    const hasChatMessages = await db.schema.hasTable('chat_messages');
    const hasClientNotifications = await db.schema.hasTable('client_notifications');

    const client = await db('client_users')
      .where({ id: clientId })
      .select(
        'id',
        'full_name',
        'phone',
        'email',
        ...(hasIsSuspended ? ['is_suspended'] : [db.raw('0 as is_suspended')]),
        ...(hasSuspendedAt ? ['suspended_at'] : [db.raw('NULL as suspended_at')]),
        ...(hasSuspendedReason ? ['suspended_reason'] : [db.raw('NULL as suspended_reason')]),
        ...(hasSuspendedBy ? ['suspended_by'] : [db.raw('NULL as suspended_by')]),
        'created_at'
      )
      .first();

    if (!client) {
      return res.status(404).json({ message: 'Citizen account not found' });
    }

    const latestLocationLabelSub = hasChatMessages
      ? db.raw(`
      (
        SELECT cm.location_label
        FROM chat_messages cm
        WHERE cm.case_id = fc.id
          AND (
            (cm.location_label IS NOT NULL AND cm.location_label != '')
            OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
          )
        ORDER BY cm.created_at DESC
        LIMIT 1
      ) as latest_meeting_label
    `)
      : db.raw('NULL as latest_meeting_label');
    const latestLocationLatSub = hasChatMessages
      ? db.raw(`
      (
        SELECT cm.location_lat
        FROM chat_messages cm
        WHERE cm.case_id = fc.id
          AND (
            (cm.location_label IS NOT NULL AND cm.location_label != '')
            OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
          )
        ORDER BY cm.created_at DESC
        LIMIT 1
      ) as latest_meeting_lat
    `)
      : db.raw('NULL as latest_meeting_lat');
    const latestLocationLngSub = hasChatMessages
      ? db.raw(`
      (
        SELECT cm.location_lng
        FROM chat_messages cm
        WHERE cm.case_id = fc.id
          AND (
            (cm.location_label IS NOT NULL AND cm.location_label != '')
            OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
          )
        ORDER BY cm.created_at DESC
        LIMIT 1
      ) as latest_meeting_lng
    `)
      : db.raw('NULL as latest_meeting_lng');
    const latestLocationAtSub = hasChatMessages
      ? db.raw(`
      (
        SELECT cm.created_at
        FROM chat_messages cm
        WHERE cm.case_id = fc.id
          AND (
            (cm.location_label IS NOT NULL AND cm.location_label != '')
            OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
          )
        ORDER BY cm.created_at DESC
        LIMIT 1
      ) as latest_meeting_at
    `)
      : db.raw('NULL as latest_meeting_at');

    const postedItems = await db('found_cases as fc')
      .where('fc.posted_by_client_id', clientId)
      .whereNull('fc.deleted_at')
      .select(
        'fc.id',
        'fc.reference_code',
        'fc.title',
        'fc.item_type',
        'fc.status',
        'fc.district',
        'fc.sector',
        'fc.holder_location_text',
        'fc.created_at',
        ...(hasClaimClaimerClientId
          ? [db.raw(`
          (
            SELECT cu.full_name
            FROM claims cl
            JOIN client_users cu ON cu.id = cl.claimer_client_id
            WHERE cl.case_id = fc.id
              AND cl.status = 'APPROVED'
              AND cl.claimer_client_id IS NOT NULL
            ORDER BY cl.updated_at DESC
            LIMIT 1
          ) as approved_claimer_name
        `)]
          : [db.raw('NULL as approved_claimer_name')]),
        ...(hasClaimClaimerClientId
          ? [db.raw(`
          (
            SELECT cu.phone
            FROM claims cl
            JOIN client_users cu ON cu.id = cl.claimer_client_id
            WHERE cl.case_id = fc.id
              AND cl.status = 'APPROVED'
              AND cl.claimer_client_id IS NOT NULL
            ORDER BY cl.updated_at DESC
            LIMIT 1
          ) as approved_claimer_phone
        `)]
          : [db.raw('NULL as approved_claimer_phone')]),
        latestLocationLabelSub,
        latestLocationLatSub,
        latestLocationLngSub,
        latestLocationAtSub
      )
      .orderBy('fc.created_at', 'desc')
      .limit(200);

    let claimedRows = [];
    if (hasClaimClaimerClientId) {
      claimedRows = await db('claims as cl')
        .join('found_cases as fc', 'fc.id', 'cl.case_id')
        .leftJoin('client_users as host', 'host.id', 'fc.posted_by_client_id')
        .where('cl.claimer_client_id', clientId)
        .whereNull('fc.deleted_at')
        .select(
          'cl.id as claim_id',
          'cl.status as claim_status',
          'cl.created_at as claim_created_at',
          'cl.updated_at as claim_updated_at',
          'cl.proof_answers',
          'fc.id as case_id',
          'fc.reference_code',
          'fc.title',
          'fc.item_type',
          'fc.status as case_status',
          'fc.district',
          'fc.sector',
          'fc.holder_location_text',
          'host.id as hosted_by_client_id',
          'host.full_name as hosted_by_name',
          'host.phone as hosted_by_phone',
          ...(hasChatMessages
            ? [db.raw(`
          (
            SELECT cm.location_label
            FROM chat_messages cm
            WHERE cm.case_id = fc.id
              AND (
                (cm.location_label IS NOT NULL AND cm.location_label != '')
                OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
              )
            ORDER BY cm.created_at DESC
            LIMIT 1
          ) as latest_meeting_label
        `)]
            : [db.raw('NULL as latest_meeting_label')]),
          ...(hasChatMessages
            ? [db.raw(`
          (
            SELECT cm.location_lat
            FROM chat_messages cm
            WHERE cm.case_id = fc.id
              AND (
                (cm.location_label IS NOT NULL AND cm.location_label != '')
                OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
              )
            ORDER BY cm.created_at DESC
            LIMIT 1
          ) as latest_meeting_lat
        `)]
            : [db.raw('NULL as latest_meeting_lat')]),
          ...(hasChatMessages
            ? [db.raw(`
          (
            SELECT cm.location_lng
            FROM chat_messages cm
            WHERE cm.case_id = fc.id
              AND (
                (cm.location_label IS NOT NULL AND cm.location_label != '')
                OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
              )
            ORDER BY cm.created_at DESC
            LIMIT 1
          ) as latest_meeting_lng
        `)]
            : [db.raw('NULL as latest_meeting_lng')]),
          ...(hasChatMessages
            ? [db.raw(`
          (
            SELECT cm.created_at
            FROM chat_messages cm
            WHERE cm.case_id = fc.id
              AND (
                (cm.location_label IS NOT NULL AND cm.location_label != '')
                OR (cm.location_lat IS NOT NULL AND cm.location_lng IS NOT NULL)
              )
            ORDER BY cm.created_at DESC
            LIMIT 1
          ) as latest_meeting_at
        `)]
            : [db.raw('NULL as latest_meeting_at')])
        )
        .orderBy('cl.created_at', 'desc')
        .limit(200);
    }

    let notifications = [];
    if (hasClientNotifications) {
      notifications = await db('client_notifications as n')
        .leftJoin('users as u', 'u.id', 'n.sent_by_user_id')
        .where('n.recipient_client_id', clientId)
        .select(
          'n.id',
          'n.title',
          'n.message',
          'n.sent_via_sms',
          'n.sms_status',
          'n.is_read',
          'n.read_at',
          'n.created_at',
          'u.full_name as sent_by_name'
        )
        .orderBy('n.created_at', 'desc')
        .limit(100);
    }

    return res.json({
      client,
      posted_items: postedItems,
      claimed_items: claimedRows.map((row) => ({
        ...row,
        proof_answers: parseJsonObject(row.proof_answers)
      })),
      notifications
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load citizen details', error: error.message });
  }
}

async function sendClientNotification(req, res) {
  try {
    const required = requireFields(req.body, ['message']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const message = String(req.body.message || '').trim();
    const title = String(req.body.title || '').trim() || 'Admin Notice';
    const toAll = parseBooleanInput(req.body.to_all, false);
    const sendSmsFlag = parseBooleanInput(req.body.send_sms, false);
    const recipientId = req.body.recipient_client_id
      ? Number(req.body.recipient_client_id)
      : null;

    if (!message) {
      return res.status(400).json({ message: 'Notification message cannot be empty' });
    }
    if (!toAll && !recipientId) {
      return res.status(400).json({
        message: 'Provide recipient_client_id or set to_all=true'
      });
    }

    let recipients = [];
    if (toAll) {
      recipients = await db('client_users').select('id', 'phone');
    } else {
      const recipient = await db('client_users')
        .where({ id: recipientId })
        .select('id', 'phone')
        .first();
      if (!recipient) {
        return res.status(404).json({ message: 'Recipient citizen account not found' });
      }
      recipients = [recipient];
    }

    if (!recipients.length) {
      return res.status(400).json({ message: 'No citizen recipients found' });
    }

    const now = new Date().toISOString();
    const rows = [];
    const smsResults = [];

    for (const recipient of recipients) {
      let smsSid = null;
      let smsStatus = null;
      let sentViaSms = false;

      if (sendSmsFlag && String(recipient.phone || '').trim()) {
        try {
          const smsBody = `${title}: ${message}`;
          const sms = await sendSms({
            to: recipient.phone,
            body: smsBody
          });
          sentViaSms = Boolean(sms.sent);
          smsSid = sms.sid || null;
          smsStatus = sms.sent ? 'SENT' : 'FAILED';
          smsResults.push({
            recipient_client_id: recipient.id,
            sent: Boolean(sms.sent),
            mock: Boolean(sms.mock),
            status: smsStatus
          });
        } catch (_) {
          sentViaSms = false;
          smsStatus = 'FAILED';
          smsResults.push({
            recipient_client_id: recipient.id,
            sent: false,
            mock: false,
            status: 'FAILED'
          });
        }
      }

      rows.push({
        recipient_client_id: recipient.id,
        sent_by_user_id: req.user.id,
        title,
        message,
        sent_via_sms: sentViaSms,
        sms_sid: smsSid,
        sms_status: smsStatus,
        is_read: false,
        read_at: null,
        created_at: now,
        updated_at: now
      });
    }

    await db('client_notifications').insert(rows);

    if (req.audit) {
      await req.audit({
        action: 'CLIENT_NOTIFICATION_SENT',
        details: {
          title,
          to_all: toAll,
          recipient_count: recipients.length,
          send_sms: sendSmsFlag
        }
      });
    }

    return res.json({
      sent: true,
      recipient_count: recipients.length,
      send_sms: sendSmsFlag,
      sms_results: smsResults
    });
  } catch (error) {
    if (String(error.message || '').includes('no such table: client_notifications')) {
      return res.status(400).json({
        message: 'Client notifications table is missing. Run database migrations first.'
      });
    }
    return res.status(500).json({ message: 'Failed to send client notification', error: error.message });
  }
}

async function listClientNotifications(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('client_notifications as n')
      .join('client_users as cu', 'cu.id', 'n.recipient_client_id')
      .leftJoin('users as u', 'u.id', 'n.sent_by_user_id')
      .select(
        'n.id',
        'n.recipient_client_id',
        'n.title',
        'n.message',
        'n.sent_via_sms',
        'n.sms_status',
        'n.is_read',
        'n.read_at',
        'n.created_at',
        'cu.full_name as recipient_name',
        'cu.phone as recipient_phone',
        'u.full_name as sent_by_name'
      );

    if (req.query.recipient_client_id) {
      query.where('n.recipient_client_id', Number(req.query.recipient_client_id));
    }

    const countQuery = query.clone().clearSelect().count({ count: '*' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('n.created_at', 'desc')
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
    if (String(error.message || '').includes('no such table: client_notifications')) {
      return res.status(400).json({
        message: 'Client notifications table is missing. Run database migrations first.'
      });
    }
    return res.status(500).json({ message: 'Failed to list client notifications', error: error.message });
  }
}

async function listDeletedBackups(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('deleted_case_backups as b')
      .leftJoin('users as u', 'u.id', 'b.deleted_by')
      .select(
        'b.id',
        'b.case_id',
        'b.reference_code',
        'b.delete_reason',
        'b.deleted_at',
        'u.full_name as deleted_by_name'
      );

    const countQuery = query.clone().clearSelect().count({ count: 'b.id' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('b.deleted_at', 'desc')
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
    return res.status(500).json({ message: 'Failed to list deleted backups', error: error.message });
  }
}

async function getDeletedBackup(req, res) {
  try {
    const backupId = Number(req.params.id);
    const row = await db('deleted_case_backups as b')
      .leftJoin('users as u', 'u.id', 'b.deleted_by')
      .select(
        'b.*',
        'u.full_name as deleted_by_name'
      )
      .where('b.id', backupId)
      .first();

    if (!row) {
      return res.status(404).json({ message: 'Deleted backup not found' });
    }

    const payload = decryptPayload(row);
    return res.json({
      id: row.id,
      case_id: row.case_id,
      reference_code: row.reference_code,
      delete_reason: row.delete_reason,
      deleted_at: row.deleted_at,
      deleted_by_name: row.deleted_by_name,
      payload
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to fetch deleted backup', error: error.message });
  }
}

async function restoreDeletedBackup(req, res) {
  try {
    const backupId = Number(req.params.id);
    const row = await db('deleted_case_backups').where({ id: backupId }).first();
    if (!row) {
      return res.status(404).json({ message: 'Deleted backup not found' });
    }

    const payload = decryptPayload(row);
    const caseData = payload.case || {};
    if (!caseData.reference_code) {
      return res.status(400).json({ message: 'Backup payload is missing case details' });
    }

    const now = new Date().toISOString();
    let restoredCaseId = null;

    await db.transaction(async (trx) => {
      const preferredCaseId = Number(row.case_id || caseData.id || 0) || null;
      let existingCase = preferredCaseId
        ? await trx('found_cases').where({ id: preferredCaseId }).first()
        : null;

      if (!existingCase) {
        existingCase = await trx('found_cases')
          .where({ reference_code: caseData.reference_code })
          .first();
      }

      if (existingCase) {
        restoredCaseId = existingCase.id;
        const updatePayload = pickFields(caseData, FOUND_CASE_FIELDS);
        updatePayload.deleted_at = null;
        updatePayload.deleted_by = null;
        updatePayload.delete_reason = null;
        updatePayload.updated_at = now;
        await trx('found_cases').where({ id: restoredCaseId }).update(updatePayload);
      } else {
        const insertPayload = pickFields(caseData, FOUND_CASE_FIELDS);
        insertPayload.deleted_at = null;
        insertPayload.deleted_by = null;
        insertPayload.delete_reason = null;
        insertPayload.created_at = insertPayload.created_at || now;
        insertPayload.updated_at = now;

        if (preferredCaseId) {
          insertPayload.id = preferredCaseId;
        }

        const insertResult = await trx('found_cases').insert(insertPayload);
        restoredCaseId = preferredCaseId || extractInsertId(insertResult);
      }

      if (caseData.matched_lost_case_id) {
        await trx('lost_cases')
          .where({ id: caseData.matched_lost_case_id })
          .update({
            matched_found_case_id: restoredCaseId,
            updated_at: now
          });
      }

      const existingClaims = await trx('claims')
        .where({ case_id: restoredCaseId })
        .count({ count: '*' })
        .first();
      if (Number(existingClaims?.count || 0) === 0) {
        for (const claim of payload.claims || []) {
          const claimPayload = pickFields(claim, CLAIM_FIELDS);
          claimPayload.case_id = restoredCaseId;
          claimPayload.created_at = claimPayload.created_at || now;
          claimPayload.updated_at = claimPayload.updated_at || now;
          await trx('claims').insert(claimPayload);
        }
      }

      const existingNotifications = await trx('notifications')
        .where({ case_id: restoredCaseId })
        .count({ count: '*' })
        .first();
      if (Number(existingNotifications?.count || 0) === 0) {
        for (const notification of payload.notifications || []) {
          const notificationPayload = pickFields(notification, NOTIFICATION_FIELDS);
          notificationPayload.case_id = restoredCaseId;
          notificationPayload.created_at = notificationPayload.created_at || now;
          notificationPayload.updated_at = notificationPayload.updated_at || now;
          notificationPayload.sent_at = notificationPayload.sent_at || now;
          await trx('notifications').insert(notificationPayload);
        }
      }

      const existingInventory = await trx('inventory_ledger')
        .where({ case_id: restoredCaseId })
        .count({ count: '*' })
        .first();
      if (Number(existingInventory?.count || 0) === 0) {
        for (const movement of payload.inventory || []) {
          const movementPayload = pickFields(movement, INVENTORY_FIELDS);
          movementPayload.case_id = restoredCaseId;
          movementPayload.timestamp = movementPayload.timestamp || now;
          await trx('inventory_ledger').insert(movementPayload);
        }
      }

      const tracksInventory = caseData.inventory_tracking_enabled === undefined ||
          caseData.inventory_tracking_enabled === null
        ? isSensitiveItemType(caseData.item_type)
        : parseBooleanInput(caseData.inventory_tracking_enabled, false);

      if (tracksInventory && String(caseData.status || '').toUpperCase() !== 'RESOLVED') {
        await trx('inventory_ledger').insert({
          case_id: restoredCaseId,
          movement_type: 'IN',
          handled_by: req.user.id,
          notes: 'Returned from deleted backup to active cases',
          timestamp: now
        });
      }

      await trx('audit_log').insert({
        user_id: req.user.id,
        case_id: restoredCaseId,
        action: 'CASE_RESTORED_FROM_BACKUP',
        details: stringifyAuditDetails({
          backup_id: backupId,
          restored_by: req.user.id,
          reference_code: caseData.reference_code
        }),
        ip_address: req.ip || null,
        timestamp: now
      });

      await trx('deleted_case_backups').where({ id: backupId }).del();
    });

    return res.json({
      restored: true,
      backup_id: backupId,
      case_id: restoredCaseId,
      reference_code: caseData.reference_code
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to restore deleted backup', error: error.message });
  }
}

async function permanentlyDeleteDeletedBackup(req, res) {
  try {
    const backupId = Number(req.params.id);
    const row = await db('deleted_case_backups').where({ id: backupId }).first();

    if (!row) {
      return res.status(404).json({ message: 'Deleted backup not found' });
    }

    await db('deleted_case_backups').where({ id: backupId }).del();

    if (req.audit) {
      await req.audit({
        action: 'DELETED_BACKUP_PURGED',
        caseId: row.case_id || null,
        details: {
          backup_id: backupId,
          reference_code: row.reference_code
        }
      });
    }

    return res.json({
      deleted: true,
      backup_id: backupId,
      reference_code: row.reference_code
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to permanently delete backup', error: error.message });
  }
}

module.exports = {
  listUsers,
  createUser,
  updateUser,
  deactivateUser,
  listClientUsers,
  setClientUserSuspension,
  deleteClientUser,
  getClientUserDetails,
  sendClientNotification,
  listClientNotifications,
  listDeletedBackups,
  getDeletedBackup,
  restoreDeletedBackup,
  permanentlyDeleteDeletedBackup
};
