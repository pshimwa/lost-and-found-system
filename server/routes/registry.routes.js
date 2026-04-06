const express = require('express');
const multer = require('multer');
const {
  listRegistry,
  createRegistryEntry,
  updateRegistryEntry,
  deleteRegistryEntry,
  importRegistry
} = require('../controllers/registry.controller');
const {
  listCollections,
  createCollection,
  updateCollection,
  deleteCollection
} = require('../controllers/registryCollections.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const upload = multer({ storage: multer.memoryStorage() });

const router = express.Router();

// ─── Registry Collections ─────────────────────────────────────────────────────
// Staff can create and manage their own collections (e.g. per-school student card batches)
router.get('/admin/registry/collections', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), listCollections);
router.post('/admin/registry/collections', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), createCollection);
router.patch('/admin/registry/collections/:id', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), updateCollection);
router.delete('/admin/registry/collections/:id', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), deleteCollection);

// ─── Registry Entries ─────────────────────────────────────────────────────────
router.get('/admin/registry', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), listRegistry);
router.post('/admin/registry', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), createRegistryEntry);
router.patch('/admin/registry/:id', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), updateRegistryEntry);
router.delete('/admin/registry/:id', requireAuth, requireRole('STAFF', 'SUPERVISOR', 'ADMIN'), deleteRegistryEntry);
router.post('/admin/registry/import', requireAuth, requireRole('ADMIN'), upload.single('file'), importRegistry);

module.exports = router;
