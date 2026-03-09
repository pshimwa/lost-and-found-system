const { logAudit } = require('../services/auditService');

function attachAuditHelpers(req, _res, next) {
  req.audit = async ({ action, caseId = null, details = null, userId = null }) => {
    await logAudit({
      userId: userId ?? req.user?.id ?? null,
      caseId,
      action,
      details,
      ipAddress: req.ip
    });
  };

  next();
}

module.exports = {
  attachAuditHelpers
};
