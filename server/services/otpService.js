const { sendSms } = require('./twilioService');

const otpStore = new Map();
const OTP_EXPIRY_MS = 10 * 60 * 1000;
const OTP_MAX_ATTEMPTS = 3;

function generateCode() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

async function requestOtp({ phone, context = 'GENERAL', caseId = null }) {
  const code = generateCode();
  otpStore.set(phone, {
    code,
    context,
    caseId,
    expiresAt: Date.now() + OTP_EXPIRY_MS,
    attempts: 0,
    locked: false
  });

  const message = `Your Rwanda Lost & Found OTP is ${code}. It expires in 10 minutes.`;
  const smsResult = await sendSms({ to: phone, body: message });

  if (smsResult.sent && !smsResult.mock) {
    return {
      sent: true,
      mode: 'SMS',
      sid: smsResult.sid
    };
  }

  if (smsResult.sent) {
    return {
      sent: true,
      mode: 'MOCK',
      sid: smsResult.sid,
      debug_code: code
    };
  }

  return {
    sent: false,
    mode: 'FAILED',
    reason: smsResult.reason || 'sms-send-failed'
  };
}

async function verifyOtp({ phone, code }) {
  const stored = otpStore.get(phone);
  if (stored) {
    if (stored.locked) {
      return { approved: false, reason: 'locked' };
    }

    if (Date.now() > stored.expiresAt) {
      otpStore.delete(phone);
      return { approved: false, reason: 'expired' };
    }

    if (stored.code !== code) {
      stored.attempts += 1;
      if (stored.attempts >= OTP_MAX_ATTEMPTS) {
        stored.locked = true;
      }
      otpStore.set(phone, stored);
      return { approved: false, reason: stored.locked ? 'locked' : 'invalid_code' };
    }

    otpStore.delete(phone);
    return { approved: true, mode: 'MOCK' };
  }

  return { approved: false, reason: 'no_pending_otp' };
}

module.exports = {
  requestOtp,
  verifyOtp
};
