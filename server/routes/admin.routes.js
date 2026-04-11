const express = require('express');
const {
  listUsers,
  createUser,
  updateUser,
  deactivateUser,
  listClientUsers,
  setClientUserSuspension,
  deleteClientUser,
  getClientUserDetails,
  sendClientNotification,
  listClientNotifications,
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
router.get('/admin/client-users', requireAuth, requireRole('ADMIN'), listClientUsers);
router.get('/admin/client-users/:id', requireAuth, requireRole('ADMIN'), getClientUserDetails);
router.patch('/admin/client-users/:id/suspension', requireAuth, requireRole('ADMIN'), setClientUserSuspension);
router.delete('/admin/client-users/:id', requireAuth, requireRole('ADMIN'), deleteClientUser);
router.post('/admin/client-notifications', requireAuth, requireRole('ADMIN'), sendClientNotification);
router.get('/admin/client-notifications', requireAuth, requireRole('ADMIN'), listClientNotifications);
router.get('/admin/deleted-backups', requireAuth, requireRole('ADMIN'), listDeletedBackups);
router.get('/admin/deleted-backups/:id', requireAuth, requireRole('ADMIN'), getDeletedBackup);
router.post('/admin/deleted-backups/:id/restore', requireAuth, requireRole('ADMIN'), restoreDeletedBackup);
router.delete('/admin/deleted-backups/:id', requireAuth, requireRole('ADMIN'), permanentlyDeleteDeletedBackup);

module.exports = router;
