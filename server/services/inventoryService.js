const db = require('../config/database');

async function recordMovement({ caseId, movementType, handledBy = null, notes = null }) {
  await db('inventory_ledger').insert({
    case_id: caseId,
    movement_type: movementType,
    handled_by: handledBy,
    notes,
    timestamp: new Date().toISOString()
  });
}

async function getSummaryByItemType() {
  const rows = await db('inventory_ledger as l')
    .leftJoin('found_cases as c', 'c.id', 'l.case_id')
    .select('c.item_type', 'l.movement_type');

  const summary = {};
  for (const row of rows) {
    const key = row.item_type || 'UNKNOWN';
    if (!summary[key]) {
      summary[key] = {
        item_type: key,
        in_count: 0,
        out_count: 0,
        currently_in_storage: 0
      };
    }

    if (row.movement_type === 'IN') {
      summary[key].in_count += 1;
    }

    if (row.movement_type === 'OUT') {
      summary[key].out_count += 1;
    }

    summary[key].currently_in_storage = summary[key].in_count - summary[key].out_count;
  }

  return Object.values(summary);
}

module.exports = {
  recordMovement,
  getSummaryByItemType
};
