const db = require('../config/database');
const { requireFields } = require('../utils/validators');
const {
  canUserAccessRegistryCollection,
  getCollectionAccessUserIds,
  hasElevatedCollectionAccess,
  replaceCollectionAccess
} = require('../utils/registryCollectionAccess');
const {
  buildCollectionRuleUpdates,
  normalizeCollectionRules,
  validateCollectionRuleConfig
} = require('../utils/registryCollectionRules');

const ALLOWED_ITEM_TYPES = new Set([
  'NATIONAL_ID', 'PASSPORT', 'DRIVING_LICENCE', 'BANK_CARD', 'STUDENT_CARD'
]);

function isCollectionNameConstraintError(error) {
  const message = String(error?.message || '').toLowerCase();
  return message.includes('registry_collections.name') ||
    message.includes('unique constraint failed: registry_collections.name');
}

async function getCollectionById(id, trx = db) {
  return trx('registry_collections').where({ id }).first();
}

function canEditCollection(collection, user) {
  return Number(collection?.created_by) === Number(user?.id) || hasElevatedCollectionAccess(user);
}

function canDeleteCollection(collection, user) {
  return Number(collection?.created_by) === Number(user?.id) || hasElevatedCollectionAccess(user);
}

function normalizeAllowedUserIds(value) {
  if (!Array.isArray(value)) {
    return null;
  }
  return [...new Set(value.map(Number).filter(Number.isFinite))];
}

async function shapeCollections(rows, user) {
  const accessMap = await getCollectionAccessUserIds(rows.map((row) => row.id));
  return Promise.all(rows.map(async (row) => {
    const allowedUsers = accessMap.get(Number(row.id)) || [];
    const canAccessData = await canUserAccessRegistryCollection(row.id, user);
    const rules = normalizeCollectionRules(row);
    return {
      ...row,
      entry_count: Number(row.entry_count || 0),
      document_number_max_length: rules.document_number_max_length,
      document_number_charset: rules.document_number_charset,
      requires_passport_expiry: rules.requires_passport_expiry,
      requires_driving_categories: rules.requires_driving_categories,
      requires_bank_account_number: rules.requires_bank_account_number,
      bank_account_number_max_length: rules.bank_account_number_max_length,
      is_restricted: allowedUsers.length > 0,
      allowed_user_ids: allowedUsers.map((entry) => entry.id),
      allowed_user_names: allowedUsers.map((entry) => entry.name),
      can_access_data: canAccessData,
      can_edit: canEditCollection(row, user),
      can_delete: canDeleteCollection(row, user),
      can_manage_access: hasElevatedCollectionAccess(user)
    };
  }));
}

async function listCollections(req, res) {
  try {
    const rows = await db('registry_collections as rc')
      .leftJoin('people_registry as pr', 'pr.collection_id', 'rc.id')
      .leftJoin('users as creator', 'creator.id', 'rc.created_by')
      .select(
        'rc.id',
        'rc.name',
        'rc.item_type',
        'rc.description',
        'rc.document_number_max_length',
        'rc.document_number_charset',
        'rc.requires_passport_expiry',
        'rc.requires_driving_categories',
        'rc.requires_bank_account_number',
        'rc.bank_account_number_max_length',
        'rc.created_by',
        'rc.created_at',
        'creator.full_name as created_by_name',
        db.raw('COUNT(pr.id) as entry_count')
      )
      .groupBy('rc.id')
      .groupBy('rc.name')
      .groupBy('rc.item_type')
      .groupBy('rc.description')
      .groupBy('rc.document_number_max_length')
      .groupBy('rc.document_number_charset')
      .groupBy('rc.requires_passport_expiry')
      .groupBy('rc.requires_driving_categories')
      .groupBy('rc.requires_bank_account_number')
      .groupBy('rc.bank_account_number_max_length')
      .groupBy('rc.created_by')
      .groupBy('rc.created_at')
      .groupBy('creator.full_name')
      .orderBy('rc.item_type')
      .orderBy('rc.name');

    const shaped = await shapeCollections(rows, req.user);
    const visibleCollections = hasElevatedCollectionAccess(req.user)
      ? shaped
      : shaped.filter((row) => row.can_access_data !== false);

    return res.json(visibleCollections);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to list collections', error: error.message });
  }
}

async function createCollection(req, res) {
  try {
    const required = requireFields(req.body, ['name', 'item_type']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const itemType = String(req.body.item_type).toUpperCase();
    if (!ALLOWED_ITEM_TYPES.has(itemType)) {
      return res.status(400).json({
        message: `item_type must be one of: ${[...ALLOWED_ITEM_TYPES].join(', ')}`
      });
    }

    const name = String(req.body.name).trim();
    const collectionRuleUpdates = buildCollectionRuleUpdates(itemType, req.body);
    const configErrors = validateCollectionRuleConfig(collectionRuleUpdates);
    if (configErrors.length > 0) {
      return res.status(400).json({
        message: 'Invalid collection rules',
        errors: configErrors
      });
    }

    const existing = await db('registry_collections')
      .where({ name, created_by: req.user.id })
      .first();
    if (existing) {
      return res.status(409).json({ message: 'A collection with this name already exists' });
    }

    const now = new Date().toISOString();
    const [id] = await db('registry_collections').insert({
      name,
      item_type: itemType,
      description: req.body.description ? String(req.body.description).trim() : null,
      ...collectionRuleUpdates,
      created_by: req.user.id,
      created_at: now,
      updated_at: now
    });

    const [created] = await shapeCollections([
      await db('registry_collections as rc')
        .leftJoin('users as creator', 'creator.id', 'rc.created_by')
        .select(
          'rc.id',
          'rc.name',
          'rc.item_type',
          'rc.description',
          'rc.document_number_max_length',
          'rc.document_number_charset',
          'rc.requires_passport_expiry',
          'rc.requires_driving_categories',
          'rc.requires_bank_account_number',
          'rc.bank_account_number_max_length',
          'rc.created_by',
          'rc.created_at',
          'creator.full_name as created_by_name',
          db.raw('0 as entry_count')
        )
        .where('rc.id', id)
        .first()
    ], req.user);

    return res.status(201).json(created);
  } catch (error) {
    if (isCollectionNameConstraintError(error)) {
      return res.status(409).json({
        message: 'The database still enforces global collection names. Run migration 023_scope_registry_collection_names_to_owner and try again.'
      });
    }
    return res.status(500).json({ message: 'Failed to create collection', error: error.message });
  }
}

async function updateCollection(req, res) {
  try {
    const id = Number(req.params.id);
    const existing = await getCollectionById(id);
    if (!existing) {
      return res.status(404).json({ message: 'Collection not found' });
    }

    const allowedUserIds = normalizeAllowedUserIds(req.body.allowed_user_ids);
    const changingAccess = allowedUserIds !== null;
    if (!canEditCollection(existing, req.user) && !changingAccess) {
      return res.status(403).json({ message: 'You cannot edit this collection' });
    }
    if (changingAccess && !hasElevatedCollectionAccess(req.user)) {
      return res.status(403).json({ message: 'Only admin or supervisor can change collection access' });
    }

    const updates = { updated_at: new Date().toISOString() };
    const collectionRuleUpdates = buildCollectionRuleUpdates(existing.item_type, req.body, existing);
    const configErrors = validateCollectionRuleConfig(collectionRuleUpdates);
    if (configErrors.length > 0) {
      return res.status(400).json({
        message: 'Invalid collection rules',
        errors: configErrors
      });
    }

    if (req.body.name !== undefined) {
      updates.name = String(req.body.name).trim();
    }
    if (req.body.description !== undefined) {
      updates.description = String(req.body.description).trim() || null;
    }
    if (
      req.body.document_number_max_length !== undefined ||
      req.body.document_number_charset !== undefined ||
      req.body.requires_passport_expiry !== undefined ||
      req.body.requires_driving_categories !== undefined ||
      req.body.requires_bank_account_number !== undefined ||
      req.body.bank_account_number_max_length !== undefined
    ) {
      Object.assign(updates, collectionRuleUpdates);
    }

    if (updates.name) {
      const dup = await db('registry_collections')
        .where({ name: updates.name, created_by: existing.created_by })
        .whereNot({ id })
        .first();
      if (dup) {
        return res.status(409).json({ message: 'A collection with this name already exists' });
      }
    }

    await db.transaction(async (trx) => {
      if (Object.keys(updates).length > 1) {
        await trx('registry_collections').where({ id }).update(updates);
      }
      if (changingAccess) {
        await replaceCollectionAccess(id, allowedUserIds, req.user.id, trx);
      }
    });

    const rows = await db('registry_collections as rc')
      .leftJoin('people_registry as pr', 'pr.collection_id', 'rc.id')
      .leftJoin('users as creator', 'creator.id', 'rc.created_by')
      .select(
        'rc.id',
        'rc.name',
        'rc.item_type',
        'rc.description',
        'rc.document_number_max_length',
        'rc.document_number_charset',
        'rc.requires_passport_expiry',
        'rc.requires_driving_categories',
        'rc.requires_bank_account_number',
        'rc.bank_account_number_max_length',
        'rc.created_by',
        'rc.created_at',
        'creator.full_name as created_by_name',
        db.raw('COUNT(pr.id) as entry_count')
      )
      .where('rc.id', id)
      .groupBy('rc.id')
      .groupBy('rc.name')
      .groupBy('rc.item_type')
      .groupBy('rc.description')
      .groupBy('rc.document_number_max_length')
      .groupBy('rc.document_number_charset')
      .groupBy('rc.requires_passport_expiry')
      .groupBy('rc.requires_driving_categories')
      .groupBy('rc.requires_bank_account_number')
      .groupBy('rc.bank_account_number_max_length')
      .groupBy('rc.created_by')
      .groupBy('rc.created_at')
      .groupBy('creator.full_name');

    const [updated] = await shapeCollections(rows, req.user);
    return res.json(updated);
  } catch (error) {
    if (isCollectionNameConstraintError(error)) {
      return res.status(409).json({
        message: 'The database still enforces global collection names. Run migration 023_scope_registry_collection_names_to_owner and try again.'
      });
    }
    return res.status(500).json({ message: 'Failed to update collection', error: error.message });
  }
}

async function deleteCollection(req, res) {
  try {
    const id = Number(req.params.id);
    const existing = await getCollectionById(id);
    if (!existing) {
      return res.status(404).json({ message: 'Collection not found' });
    }
    if (!canDeleteCollection(existing, req.user)) {
      return res.status(403).json({ message: 'Only the collection creator, admin, or supervisor can delete this collection' });
    }

    const entryCount = await db('people_registry').where({ collection_id: id }).count('id as c').first();
    if (Number(entryCount.c) > 0) {
      return res.status(400).json({
        message: `Cannot delete: collection has ${entryCount.c} entries. Remove all entries first.`
      });
    }

    await db('registry_collections').where({ id }).del();
    return res.json({ deleted: true, id });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to delete collection', error: error.message });
  }
}

module.exports = { listCollections, createCollection, updateCollection, deleteCollection };
