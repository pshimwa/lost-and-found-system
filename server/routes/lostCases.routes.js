const express = require('express');
const {
  createLostCase,
  listLostCases,
  getLostCaseById,
  updateLostCase,
  uploadLostCasePhoto
} = require('../controllers/lostCases.controller');
const { requireAuth } = require('../middleware/auth');
const { requireRole } = require('../middleware/role');
const { upload } = require('../middleware/upload');

const router = express.Router();

router.use(requireAuth);
router.use(requireRole('STAFF', 'SUPERVISOR', 'ADMIN'));

router.post('/', createLostCase);
router.get('/', listLostCases);
router.get('/:id', getLostCaseById);
router.patch('/:id', updateLostCase);
router.post('/:id/photo', upload.single('photo'), uploadLostCasePhoto);

module.exports = router;
