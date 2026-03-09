const express = require('express');
const { login, refresh, logout, updateOwnProfile } = require('../controllers/auth.controller');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();

router.post('/login', login);
router.post('/refresh', refresh);
router.post('/logout', requireAuth, logout);
router.patch('/me', requireAuth, updateOwnProfile);

module.exports = router;
