const bcrypt = require('bcryptjs');
const db = require('../config/database');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const { decryptPayload } = require('../services/deletedCaseBackupService');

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
  listDeletedBackups,
  getDeletedBackup,
  restoreDeletedBackup,
  permanentlyDeleteDeletedBackup
};
