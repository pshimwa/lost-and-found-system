const db = require('../config/database');
const { sanitizePagination } = require('../utils/validators');

async function listMyClientNotifications(req, res) {
  try {
    const hasTable = await db.schema.hasTable('client_notifications');
    if (!hasTable) {
      return res.json({
        data: [],
        meta: {
          page: 1,
          pageSize: 20,
          total: 0
        }
      });
    }

    const pagination = sanitizePagination(req.query);
    const query = db('client_notifications as n')
      .leftJoin('users as u', 'u.id', 'n.sent_by_user_id')
      .where('n.recipient_client_id', req.user.id)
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
      );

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
    return res.status(500).json({ message: 'Failed to load notifications', error: error.message });
  }
}

async function markMyClientNotificationRead(req, res) {
  try {
    const notificationId = Number(req.params.id);
    if (!Number.isFinite(notificationId)) {
      return res.status(400).json({ message: 'Invalid notification id' });
    }

    const hasTable = await db.schema.hasTable('client_notifications');
    if (!hasTable) {
      return res.status(400).json({
        message: 'Client notifications table is missing. Run database migrations first.'
      });
    }

    const existing = await db('client_notifications')
      .where({ id: notificationId, recipient_client_id: req.user.id })
      .first();

    if (!existing) {
      return res.status(404).json({ message: 'Notification not found' });
    }

    if (existing.is_read === true || existing.is_read === 1) {
      return res.json({ updated: true, notification: existing });
    }

    const now = new Date().toISOString();
    await db('client_notifications')
      .where({ id: notificationId, recipient_client_id: req.user.id })
      .update({
        is_read: true,
        read_at: now,
        updated_at: now
      });

    const updated = await db('client_notifications')
      .where({ id: notificationId, recipient_client_id: req.user.id })
      .first();

    return res.json({ updated: true, notification: updated });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update notification', error: error.message });
  }
}

async function markAllMyClientNotificationsRead(req, res) {
  try {
    const hasTable = await db.schema.hasTable('client_notifications');
    if (!hasTable) {
      return res.status(400).json({
        message: 'Client notifications table is missing. Run database migrations first.'
      });
    }

    const now = new Date().toISOString();
    const updated = await db('client_notifications')
      .where({ recipient_client_id: req.user.id })
      .where((builder) => builder.where('is_read', false).orWhereNull('is_read'))
      .update({
        is_read: true,
        read_at: now,
        updated_at: now
      });

    return res.json({
      updated: true,
      updated_count: Number(updated || 0)
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to update notifications', error: error.message });
  }
}

module.exports = {
  listMyClientNotifications,
  markMyClientNotificationRead,
  markAllMyClientNotificationsRead
};
