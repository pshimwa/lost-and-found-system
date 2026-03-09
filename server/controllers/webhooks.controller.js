const db = require('../config/database');

async function twilioStatusWebhook(req, res) {
  try {
    const sid = req.body.MessageSid || req.body.CallSid || req.body.sid;
    const status = req.body.MessageStatus || req.body.CallStatus || req.body.status;

    if (!sid || !status) {
      return res.status(400).json({ message: 'sid and status are required' });
    }

    const normalized = String(status).toUpperCase();
    let mapped = 'SENT';

    if (['DELIVERED', 'COMPLETED'].includes(normalized)) {
      mapped = 'DELIVERED';
    } else if (['FAILED', 'UNDELIVERED', 'NO-ANSWER', 'BUSY', 'CANCELED'].includes(normalized)) {
      mapped = 'FAILED';
    }

    const updated = await db('notifications').where({ twilio_sid: sid }).update({
      status: mapped,
      updated_at: new Date().toISOString()
    });

    return res.json({ updated, sid, status: mapped });
  } catch (error) {
    return res.status(500).json({ message: 'Webhook handling failed', error: error.message });
  }
}

module.exports = {
  twilioStatusWebhook
};
