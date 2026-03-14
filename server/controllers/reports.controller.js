const db = require('../config/database');
const {
  getSummaryByItemType,
  getInventoryMovementRows
} = require('../services/inventoryService');

async function casesReport(req, res) {
  try {
    const groupBy = req.query.groupBy || 'district';
    const allowed = new Set(['district', 'sector', 'item_type', 'status']);
    const key = allowed.has(groupBy) ? groupBy : 'district';

    const query = db('found_cases').select(key).whereNull('deleted_at');
    if (req.query.date_from) {
      query.where('created_at', '>=', req.query.date_from);
    }
    if (req.query.date_to) {
      query.where('created_at', '<=', req.query.date_to);
    }

    const rows = await query;
    const summary = {};

    for (const row of rows) {
      const value = row[key] || 'UNKNOWN';
      summary[value] = (summary[value] || 0) + 1;
    }

    return res.json({
      groupBy: key,
      results: Object.entries(summary).map(([label, count]) => ({ label, count }))
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to generate cases report', error: error.message });
  }
}

async function inventoryReport(_req, res) {
  try {
    const summary = await getSummaryByItemType();
    return res.json(summary);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to generate inventory report', error: error.message });
  }
}

async function inventoryItemsReport(req, res) {
  try {
    const itemType = String(req.query.item_type || '').toUpperCase();
    if (!itemType) {
      return res.status(400).json({ message: 'item_type is required' });
    }

    const rows = await getInventoryMovementRows(itemType);
    return res.json(rows);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load inventory items', error: error.message });
  }
}

async function resolutionTimeReport(_req, res) {
  try {
    const rows = await db('found_cases')
      .whereNull('deleted_at')
      .whereNotNull('resolved_at')
      .select('item_type', 'district', 'created_at', 'resolved_at');

    const itemSummary = {};
    const districtSummary = {};

    for (const row of rows) {
      const created = new Date(row.created_at).getTime();
      const resolved = new Date(row.resolved_at).getTime();
      const days = (resolved - created) / (1000 * 60 * 60 * 24);

      if (!itemSummary[row.item_type]) {
        itemSummary[row.item_type] = { total_days: 0, count: 0 };
      }
      itemSummary[row.item_type].total_days += days;
      itemSummary[row.item_type].count += 1;

      if (!districtSummary[row.district]) {
        districtSummary[row.district] = { total_days: 0, count: 0 };
      }
      districtSummary[row.district].total_days += days;
      districtSummary[row.district].count += 1;
    }

    const byItemType = Object.entries(itemSummary).map(([item_type, val]) => ({
      item_type,
      avg_days: Number((val.total_days / val.count).toFixed(2)),
      count: val.count
    }));

    const byDistrict = Object.entries(districtSummary).map(([district, val]) => ({
      district,
      avg_days: Number((val.total_days / val.count).toFixed(2)),
      count: val.count
    }));

    return res.json({
      overall_avg_days: byItemType.length
        ? Number((byItemType.reduce((acc, it) => acc + it.avg_days * it.count, 0) / byItemType.reduce((acc, it) => acc + it.count, 0)).toFixed(2))
        : 0,
      by_item_type: byItemType,
      by_district: byDistrict
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to generate resolution analytics', error: error.message });
  }
}

module.exports = {
  casesReport,
  inventoryReport,
  inventoryItemsReport,
  resolutionTimeReport
};
