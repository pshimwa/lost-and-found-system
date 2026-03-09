const express = require('express');
const { twilioStatusWebhook } = require('../controllers/webhooks.controller');

const router = express.Router();

router.post('/webhooks/twilio/status', express.urlencoded({ extended: false }), twilioStatusWebhook);

module.exports = router;
