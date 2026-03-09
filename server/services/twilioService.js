const { createTwilioClient } = require('../config/twilio');

const client = createTwilioClient();
const fromNumber = process.env.TWILIO_PHONE_NUMBER;
const verifyServiceSid = process.env.TWILIO_VERIFY_SERVICE_SID;
const realNotifyEnabled = String(process.env.REAL_NOTIFY || 'false').toLowerCase() === 'true';

function buildMockSid(prefix) {
  return `${prefix}_mock_${Date.now()}_${Math.floor(Math.random() * 1000)}`;
}

async function makeVoiceCall({ to, twiml }) {
  if (!to) {
    return { sent: false, reason: 'no-recipient' };
  }

  if (!realNotifyEnabled || !client || !fromNumber) {
    return {
      sent: true,
      mock: true,
      sid: buildMockSid('voice')
    };
  }

  const result = await client.calls.create({
    to,
    from: fromNumber,
    twiml
  });

  return {
    sent: true,
    mock: false,
    sid: result.sid
  };
}

async function sendSms({ to, body }) {
  if (!to) {
    return { sent: false, reason: 'no-recipient' };
  }

  if (!realNotifyEnabled || !client || !fromNumber) {
    return {
      sent: true,
      mock: true,
      sid: buildMockSid('sms')
    };
  }

  const result = await client.messages.create({
    to,
    from: fromNumber,
    body
  });

  return {
    sent: true,
    mock: false,
    sid: result.sid
  };
}

async function requestVerifyOtp({ to }) {
  if (!to) {
    return { sent: false, reason: 'no-recipient' };
  }

  if (!realNotifyEnabled || !client || !verifyServiceSid) {
    return {
      sent: true,
      mock: true,
      sid: buildMockSid('otp')
    };
  }

  const result = await client.verify.v2.services(verifyServiceSid).verifications.create({
    to,
    channel: 'sms'
  });

  return {
    sent: true,
    mock: false,
    sid: result.sid,
    status: result.status
  };
}

async function verifyOtp({ to, code }) {
  if (!to || !code) {
    return { approved: false, reason: 'missing-input' };
  }

  if (!realNotifyEnabled || !client || !verifyServiceSid) {
    return {
      approved: false,
      mockUnsupported: true
    };
  }

  const result = await client.verify.v2.services(verifyServiceSid).verificationChecks.create({
    to,
    code
  });

  return {
    approved: result.status === 'approved',
    status: result.status
  };
}

module.exports = {
  makeVoiceCall,
  sendSms,
  requestVerifyOtp,
  verifyOtp
};
