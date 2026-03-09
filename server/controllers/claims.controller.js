const db = require('../config/database');

async function resolveClaimForCase(caseId, claimId = null) {
  if (claimId) {
    return db('claims').where({ id: claimId, case_id: caseId }).first();
  }

  return db('claims')
    .where({ case_id: caseId, status: 'PENDING' })
    .orderBy('created_at', 'desc')
    .first();
}

async function approveClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const claimId = req.body.claim_id ? Number(req.body.claim_id) : null;

    const claim = await resolveClaimForCase(caseId, claimId);
    if (!claim) {
      return res.status(404).json({ message: 'Pending claim not found for case' });
    }

    await db.transaction(async (trx) => {
      await trx('claims').where({ id: claim.id }).update({
        status: 'APPROVED',
        supervisor_approved_by: req.user.id,
        updated_at: new Date().toISOString()
      });

      await trx('found_cases').where({ id: caseId }).update({
        status: 'READY_FOR_PICKUP',
        updated_at: new Date().toISOString()
      });
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CLAIM_APPROVED',
        details: {
          claim_id: claim.id,
          supervisor_id: req.user.id
        }
      });
    }

    const updatedClaim = await db('claims').where({ id: claim.id }).first();
    return res.json(updatedClaim);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to approve claim', error: error.message });
  }
}

async function rejectClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const claimId = req.body.claim_id ? Number(req.body.claim_id) : null;

    const claim = await resolveClaimForCase(caseId, claimId);
    if (!claim) {
      return res.status(404).json({ message: 'Pending claim not found for case' });
    }

    await db.transaction(async (trx) => {
      await trx('claims').where({ id: claim.id }).update({
        status: 'REJECTED',
        supervisor_approved_by: req.user.id,
        updated_at: new Date().toISOString()
      });

      await trx('found_cases').where({ id: caseId }).update({
        status: 'ESCALATED',
        updated_at: new Date().toISOString()
      });
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CLAIM_REJECTED',
        details: {
          claim_id: claim.id,
          supervisor_id: req.user.id,
          reason: req.body.reason || null
        }
      });
    }

    const updatedClaim = await db('claims').where({ id: claim.id }).first();
    return res.json(updatedClaim);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to reject claim', error: error.message });
  }
}

module.exports = {
  approveClaim,
  rejectClaim
};
