const twilio = require('twilio');

function createTwilioClient() {
  const sid = process.env.TWILIO_ACCOUNT_SID;
  const token = process.env.TWILIO_AUTH_TOKEN;

  if (!sid || !token) {
    return null;
  }

  return twilio(sid, token);
}

module.exports = {
  createTwilioClient
};
