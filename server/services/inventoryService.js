const db = require('../config/database');
const { decryptPayload } = require('./deletedCaseBackupService');

async function recordMovement({ caseId, movementType, handledBy = null, notes = null }) {
  await db('inventory_ledger').insert({
    case_id: caseId,
    movement_type: movementType,
    handled_by: handledBy,
    notes,
    timestamp: new Date().toISOString()
  });
}

async function getDeletedBackupCaseIndex() {
  const backups = await db('deleted_case_backups')
    .select('*')
    .orderBy('deleted_at', 'desc');
  const index = new Map();

  for (const row of backups) {
    if (row.case_id && index.has(Number(row.case_id))) {
      continue;
    }

    try {
      const payload = decryptPayload(row);
      const caseData = payload.case || {};
      if (row.case_id) {
        index.set(Number(row.case_id), {
          backup_id: row.id,
          reference_code: caseData.reference_code || row.reference_code,
          item_type: caseData.item_type || 'UNKNOWN',
          title: caseData.title || '-',
          district: caseData.district || '-',
          sector: caseData.sector || '-',
          status: 'DELETED_BACKUP',
          deleted_at: row.deleted_at
        });
      }
    } catch (_error) {
      // Ignore unreadable backup rows in inventory aggregation.
    }
  }

  return index;
}

async function getInventoryMovementRows(itemType = null) {
  const rows = await db('inventory_ledger as l')
    .leftJoin('found_cases as c', 'c.id', 'l.case_id')
    .leftJoin('users as u', 'u.id', 'l.handled_by')
    .select(
      'l.id',
      'l.case_id',
      'l.movement_type',
      'l.notes',
      'l.timestamp',
      'c.reference_code',
      'c.item_type',
      'c.title',
      'c.district',
      'c.sector',
      'c.status',
      'c.deleted_at',
      'u.full_name as handled_by_name'
    )
    .orderBy('l.timestamp', 'desc');

  const backupIndex = await getDeletedBackupCaseIndex();

  const normalizedRows = rows.map((row) => {
    const backupCase = backupIndex.get(Number(row.case_id));
    return {
      ...row,
      reference_code: row.reference_code || backupCase?.reference_code || '-',
      backup_id: backupCase?.backup_id || null,
      item_type: row.item_type || backupCase?.item_type || 'UNKNOWN',
      title: row.title || backupCase?.title || '-',
      district: row.district || backupCase?.district || '-',
      sector: row.sector || backupCase?.sector || '-',
      status: row.status || backupCase?.status || 'UNKNOWN',
      deleted_at: row.deleted_at || backupCase?.deleted_at || null
    };
  }).filter((row) => {
    const wasSoftDeleted = row.deleted_at != null;
    const isBackedUpDeletedCase = row.backup_id != null;
    const missingLiveCaseData = !isBackedUpDeletedCase && (
      !row.reference_code ||
      row.reference_code === '-' ||
      String(row.item_type || '').toUpperCase() === 'UNKNOWN' ||
      String(row.status || '').toUpperCase() === 'UNKNOWN'
    );

    // Permanently purged deleted cases should disappear from inventory views.
    if (wasSoftDeleted && !isBackedUpDeletedCase) {
      return false;
    }

    // Orphaned ledger rows should not surface as "Unknown" inventory items.
    if (missingLiveCaseData) {
      return false;
    }

    return true;
  });

  if (!itemType) {
    return normalizedRows;
  }

  return normalizedRows.filter(
    (row) => String(row.item_type || '').toUpperCase() === String(itemType).toUpperCase()
  );
}

async function getSummaryByItemType() {
  const rows = await getInventoryMovementRows();

  const summary = {};
  for (const row of rows) {
    const key = row.item_type || 'UNKNOWN';
    if (!summary[key]) {
      summary[key] = {
        item_type: key,
        in_count: 0,
        out_count: 0,
        currently_in_storage: 0,
        total_movements: 0,
        last_movement_at: null
      };
    }

    summary[key].total_movements += 1;

    if (row.movement_type === 'IN') {
      summary[key].in_count += 1;
    }

    if (row.movement_type === 'OUT') {
      summary[key].out_count += 1;
    }

    summary[key].currently_in_storage = summary[key].in_count - summary[key].out_count;

    if (
      !summary[key].last_movement_at ||
      new Date(row.timestamp).getTime() >
          new Date(summary[key].last_movement_at).getTime()
    ) {
      summary[key].last_movement_at = row.timestamp;
    }
  }

  return Object.values(summary);
}

module.exports = {
  recordMovement,
  getSummaryByItemType,
  getInventoryMovementRows
};
