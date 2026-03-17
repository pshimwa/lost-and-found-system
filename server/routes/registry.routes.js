const express = require('express');
const multer = require('multer');
const {
  listRegistry,
  createRegistryEntry,
  updateRegistryEntry,
  deleteRegistryEntry,
  importRegistry
} = require('../controllers/registry.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const upload = multer({ storage: multer.memoryStorage() });

const router = express.Router();

router.get('/admin/registry', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), listRegistry);
router.post('/admin/registry', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), createRegistryEntry);
router.patch('/admin/registry/:id', requireAuth, requireRole('ADMIN'), updateRegistryEntry);
router.delete('/admin/registry/:id', requireAuth, requireRole('STAFF', 'ADMIN'), deleteRegistryEntry);
router.post('/admin/registry/import', requireAuth, requireRole('ADMIN'), upload.single('file'), importRegistry);

module.exports = router;
