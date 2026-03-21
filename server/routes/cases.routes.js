const express = require('express');
const {
  createCase,
  listCases,
  getCaseById,
  updateCase,
  triggerNotification,
  verifyCase,
  resolveCase,
  escalateCase,
  archiveCase,
  revertCase,
  setCaseStatus,
  setCaseFrozen,
  deleteCase,
  uploadCasePhoto,
  getCaseAudit
} = require('../controllers/cases.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');
const { upload } = require('../middleware/upload');

const router = express.Router();

router.use(requireAuth);
router.use(requireRole('STAFF', 'SUPERVISOR', 'ADMIN'));

router.post('/', createCase);
router.get('/', listCases);
router.get('/:id', getCaseById);
router.patch('/:id', updateCase);
router.post('/:id/notify', triggerNotification);
router.post('/:id/verify', verifyCase);
router.post('/:id/resolve', resolveCase);
router.post('/:id/escalate', escalateCase);
router.post('/:id/revert', revertCase);
router.post('/:id/status', requireRole('ADMIN'), setCaseStatus);
router.post('/:id/freeze', requireRole('ADMIN'), setCaseFrozen);
router.delete('/:id', deleteCase);
router.post('/:id/archive', requireRole('SUPERVISOR', 'ADMIN'), archiveCase);
router.post('/:id/photo', upload.single('photo'), uploadCasePhoto);
router.get('/:id/audit', requireRole('SUPERVISOR', 'ADMIN'), getCaseAudit);

module.exports = router;
