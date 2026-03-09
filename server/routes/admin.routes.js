const express = require('express');
const {
  listUsers,
  createUser,
  updateUser,
  deactivateUser
} = require('../controllers/admin.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const router = express.Router();

router.get('/admin/users', requireAuth, requireRole('ADMIN'), listUsers);
router.post('/admin/users', requireAuth, requireRole('ADMIN'), createUser);
router.patch('/admin/users/:id', requireAuth, requireRole('ADMIN'), updateUser);
router.delete('/admin/users/:id', requireAuth, requireRole('ADMIN'), deactivateUser);

module.exports = router;
