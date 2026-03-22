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

async function determineFallbackStatus(trx, caseRow) {
  const [activeClaims, latestNotification] = await Promise.all([
    trx('claims').where({ case_id: caseRow.id }).whereNot({ status: 'REJECTED' }),
    trx('notifications').where({ case_id: caseRow.id }).orderBy('sent_at', 'desc').first()
  ]);
  const stillMatched = Boolean(caseRow.matched_person_id || caseRow.matched_lost_case_id);

  if (activeClaims.length > 1) {
    return 'ESCALATED';
  }

  if (activeClaims.length === 1) {
    return 'CLAIM_SUBMITTED';
  }

  if (latestNotification && stillMatched) {
    return 'NOTIFIED';
  }

  if (stillMatched) {
    return 'MATCHED';
  }

  return 'UNMATCHED';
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
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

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

      const nextStatus = await determineFallbackStatus(trx, caseRow);
      await trx('found_cases').where({ id: caseId }).update({
        status: nextStatus,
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

async function removeClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const claimId = Number(req.params.claimId);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const claim = await db('claims').where({ id: claimId, case_id: caseId }).first();
    if (!claim) {
      return res.status(404).json({ message: 'Claim not found for case' });
    }

    if (claim.status === 'REJECTED') {
      const nextStatus = await determineFallbackStatus(db, caseRow);
      if (caseRow.status !== nextStatus) {
        await db('found_cases').where({ id: caseId }).update({
          status: nextStatus,
          updated_at: new Date().toISOString()
        });
      }
      return res.json({
        claim_id: claimId,
        case_id: caseId,
        next_status: nextStatus,
        already_rejected: true
      });
    }

    let nextStatus = caseRow.status;
    await db.transaction(async (trx) => {
      await trx('claims').where({ id: claimId }).update({
        status: 'REJECTED',
        supervisor_approved_by: req.user.id,
        updated_at: new Date().toISOString()
      });

      nextStatus = await determineFallbackStatus(trx, caseRow);
      await trx('found_cases').where({ id: caseId }).update({
        status: nextStatus,
        updated_at: new Date().toISOString()
      });
    });

    if (req.audit) {
      await req.audit({
        caseId,
        action: 'CLAIM_REMOVED',
        details: {
          claim_id: claimId,
          removed_by: req.user.id,
          previous_case_status: caseRow.status,
          next_case_status: nextStatus,
          reason: req.body?.reason || 'Claim removed from admin review'
        }
      });
    }

    return res.json({
      claim_id: claimId,
      case_id: caseId,
      next_status: nextStatus
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to remove claim', error: error.message });
  }
}

module.exports = {
  approveClaim,
  rejectClaim,
  removeClaim
};
