const express = require('express');
const {
  login,
  refresh,
  logout,
  updateOwnProfile,
  requestAdminPasswordReset,
  verifyAdminPasswordReset,
  completeAdminPasswordReset
} = require('../controllers/auth.controller');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.post('/login', login);
router.post('/admin-password-reset/request', requestAdminPasswordReset);
router.post('/admin-password-reset/verify', verifyAdminPasswordReset);
router.post('/admin-password-reset/complete', completeAdminPasswordReset);
router.post('/refresh', refresh);
router.post('/logout', requireAuth, logout);
router.patch('/me', requireAuth, updateOwnProfile);

module.exports = router;
