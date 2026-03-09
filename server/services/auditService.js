const db = require('../config/database');

async function logAudit({ userId = null, caseId = null, action, details = null, ipAddress = null }) {
  if (!action) {
    return;
  }

  let detailsPayload = null;
  if (details !== null && details !== undefined) {
    detailsPayload = typeof details === 'string' ? details : JSON.stringify(details);
  }

  await db('audit_log').insert({
    user_id: userId,
    case_id: caseId,
    action,
    details: detailsPayload,
    ip_address: ipAddress,
    timestamp: new Date().toISOString()
  });
}

module.exports = {
  logAudit
};
