const bcrypt = require('bcryptjs');
const db = require('../config/database');
const { requireFields, sanitizePagination } = require('../utils/validators');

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

    if (req.body.password) {
      payload.password_hash = await bcrypt.hash(req.body.password, 12);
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

    await db('users').where({ id: userId }).update({
      is_active: false,
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        action: 'USER_DEACTIVATED',
        details: { user_id: userId }
      });
    }

    return res.json({ message: 'User deactivated', user_id: userId });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to deactivate user', error: error.message });
  }
}

module.exports = {
  listUsers,
  createUser,
  updateUser,
  deactivateUser
};
