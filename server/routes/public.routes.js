const express = require('express');
const rateLimit = require('express-rate-limit');
const {
  listRecentCases,
  searchCases,
  getPublicCasePhoto,
  submitClaim,
  publicOtpRequest,
  publicOtpVerify
} = require('../controllers/public.controller');

const router = express.Router();

const publicLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  limit: 120,
  standardHeaders: true,
  legacyHeaders: false
});

const otpLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  limit: 3,
  standardHeaders: true,
  legacyHeaders: false
});

router.use(publicLimiter);
router.get('/cases/recent', listRecentCases);
router.get('/cases/search', searchCases);
router.get('/cases/:id/photo', getPublicCasePhoto);
router.post('/cases/:id/claim', submitClaim);
router.post('/otp/request', otpLimiter, publicOtpRequest);
router.post('/otp/verify', otpLimiter, publicOtpVerify);

module.exports = router;
