const express = require('express');
const {
  casesReport,
  inventoryReport,
  resolutionTimeReport
} = require('../controllers/reports.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const router = express.Router();

router.get('/reports/cases', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), casesReport);
router.get('/reports/inventory', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), inventoryReport);
router.get('/reports/resolution-time', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), resolutionTimeReport);

module.exports = router;
