const express = require('express');
const { approveClaim, rejectClaim, removeClaim } = require('../controllers/claims.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');

const router = express.Router();

router.post('/cases/:id/claims/approve', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), approveClaim);
router.post('/cases/:id/claims/reject', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), rejectClaim);
router.delete('/cases/:id/claims/:claimId', requireAuth, requireRole('SUPERVISOR', 'ADMIN'), removeClaim);

module.exports = router;
