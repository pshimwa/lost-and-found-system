const { requestVerifyOtp, verifyOtp: verifyTwilioOtp } = require('./twilioService');

const otpStore = new Map();
const OTP_EXPIRY_MS = 10 * 60 * 1000;
const OTP_MAX_ATTEMPTS = 3;

function generateCode() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

async function requestOtp({ phone, context = 'GENERAL', caseId = null }) {
  const twilioResult = await requestVerifyOtp({ to: phone });

  if (twilioResult.sent && !twilioResult.mock) {
    return {
      sent: true,
      mode: 'TWILIO',
      sid: twilioResult.sid
    };
  }

  const code = generateCode();
  otpStore.set(phone, {
    code,
    context,
    caseId,
    expiresAt: Date.now() + OTP_EXPIRY_MS,
    attempts: 0,
    locked: false
  });

  return {
    sent: true,
    mode: 'MOCK',
    debug_code: code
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

  const twilioResult = await verifyTwilioOtp({ to: phone, code });
  if (twilioResult.mockUnsupported) {
    return { approved: false, reason: 'no_pending_otp' };
  }

  return {
    approved: twilioResult.approved,
    mode: 'TWILIO',
    status: twilioResult.status
  };
}

module.exports = {
  requestOtp,
  verifyOtp
};
