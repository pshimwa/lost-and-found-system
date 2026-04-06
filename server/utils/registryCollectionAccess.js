const db = require('../config/database');

const ELEVATED_ROLES = new Set(['ADMIN', 'SUPERVISOR']);

let hasAccessTableCache = null;

function hasElevatedCollectionAccess(user) {
  return ELEVATED_ROLES.has(String(user?.role || '').toUpperCase());
}

async function supportsRegistryCollectionAccess(trx = db) {
  if (hasAccessTableCache === null) {
    hasAccessTableCache = await trx.schema.hasTable('registry_collection_access');
  }
  return hasAccessTableCache;
}

function resetRegistryCollectionAccessCache() {
  hasAccessTableCache = null;
}

async function getCollectionAccessUserIds(collectionIds, trx = db) {
  const ids = [...new Set(collectionIds.map(Number).filter(Number.isFinite))];
  if (ids.length === 0 || !(await supportsRegistryCollectionAccess(trx))) {
    return new Map();
  }

  const rows = await trx('registry_collection_access as rca')
    .leftJoin('users as u', 'u.id', 'rca.user_id')
    .select(
      'rca.collection_id',
      'rca.user_id',
      'u.full_name as user_name'
    )
    .whereIn('rca.collection_id', ids)
    .orderBy('u.full_name', 'asc');

  const map = new Map();
  for (const row of rows) {
    const key = Number(row.collection_id);
    if (!map.has(key)) {
      map.set(key, []);
    }
    map.get(key).push({
      id: Number(row.user_id),
      name: row.user_name || `User ${row.user_id}`
    });
  }
  return map;
}

async function canUserAccessRegistryCollection(collectionId, user, trx = db) {
  if (!collectionId) {
    return false;
  }
  if (hasElevatedCollectionAccess(user)) {
    return true;
  }
  if (!(await supportsRegistryCollectionAccess(trx))) {
    return true;
  }

  const restrictedEntry = await trx('registry_collection_access')
    .where({ collection_id: collectionId })
    .first();

  if (!restrictedEntry) {
    return true;
  }

  const allowed = await trx('registry_collection_access')
    .where({
      collection_id: collectionId,
      user_id: user.id
    })
    .first();

  return Boolean(allowed);
}

async function applyRegistryCollectionDataScope(query, user, {
  collectionAlias = 'rc',
  collectionIdColumn = 'id'
} = {}, trx = db) {
  if (hasElevatedCollectionAccess(user) || !(await supportsRegistryCollectionAccess(trx))) {
    return query;
  }

  query.where((builder) => {
    builder
      .whereNotExists(
        trx('registry_collection_access as rca')
          .select(trx.raw('1'))
          .whereRaw(`rca.collection_id = ${collectionAlias}.${collectionIdColumn}`)
      )
      .orWhereExists(
        trx('registry_collection_access as rca')
          .select(trx.raw('1'))
          .whereRaw(`rca.collection_id = ${collectionAlias}.${collectionIdColumn}`)
          .andWhere('rca.user_id', user.id)
      );
  });

  return query;
}

async function replaceCollectionAccess(collectionId, userIds, assignedBy, trx = db) {
  if (!(await supportsRegistryCollectionAccess(trx))) {
    return;
  }

  const ids = [...new Set((userIds || []).map(Number).filter(Number.isFinite))];
  await trx('registry_collection_access').where({ collection_id: collectionId }).del();

  if (ids.length === 0) {
    return;
  }

  const now = new Date().toISOString();
  await trx('registry_collection_access').insert(
    ids.map((userId) => ({
      collection_id: collectionId,
      user_id: userId,
      assigned_by: assignedBy || null,
      created_at: now
    }))
  );
}

module.exports = {
  applyRegistryCollectionDataScope,
  canUserAccessRegistryCollection,
  getCollectionAccessUserIds,
  hasElevatedCollectionAccess,
  replaceCollectionAccess,
  resetRegistryCollectionAccessCache,
  supportsRegistryCollectionAccess
};
