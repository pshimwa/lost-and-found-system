const express = require('express');
const {
  listUsers,
  createUser,
  updateUser,
  deactivateUser,
  listDeletedBackups,
  getDeletedBackup,
  restoreDeletedBackup,
  permanentlyDeleteDeletedBackup
} = require('../controllers/admin.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const router = express.Router();

router.get('/admin/users', requireAuth, requireRole('ADMIN'), listUsers);
router.post('/admin/users', requireAuth, requireRole('ADMIN'), createUser);
router.patch('/admin/users/:id', requireAuth, requireRole('ADMIN'), updateUser);
router.delete('/admin/users/:id', requireAuth, requireRole('ADMIN'), deactivateUser);
router.get('/admin/deleted-backups', requireAuth, requireRole('ADMIN'), listDeletedBackups);
router.get('/admin/deleted-backups/:id', requireAuth, requireRole('ADMIN'), getDeletedBackup);
router.post('/admin/deleted-backups/:id/restore', requireAuth, requireRole('ADMIN'), restoreDeletedBackup);
router.delete('/admin/deleted-backups/:id', requireAuth, requireRole('ADMIN'), permanentlyDeleteDeletedBackup);

module.exports = router;
