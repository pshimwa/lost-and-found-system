const db = require('../config/database');

function isCitizenHostedCase(caseRow) {
  return Boolean(caseRow?.posted_by_client_id);
}

async function hasApprovedCitizenClaim(caseId, clientId) {
  const claim = await db('claims')
    .where({
      case_id: Number(caseId),
      claimer_client_id: Number(clientId),
      status: 'APPROVED'
    })
    .first();
  return Boolean(claim);
}

async function canClientAccessCaseChat(caseId, clientId, existingCaseRow = null) {
  const normalizedCaseId = Number(caseId);
  const normalizedClientId = Number(clientId);

  if (!Number.isFinite(normalizedCaseId) || !Number.isFinite(normalizedClientId)) {
    return false;
  }

  const caseRow =
    existingCaseRow ||
    await db('found_cases')
      .where({ id: normalizedCaseId })
      .whereNull('deleted_at')
      .first();

  if (!caseRow) {
    return false;
  }

  if (Number(caseRow.posted_by_client_id) === normalizedClientId) {
    return true;
  }

  if (isCitizenHostedCase(caseRow)) {
    return hasApprovedCitizenClaim(normalizedCaseId, normalizedClientId);
  }

  const hasExistingMessages = await db('chat_messages')
    .where({ case_id: normalizedCaseId, sender_client_id: normalizedClientId })
    .first();

  return Boolean(hasExistingMessages);
}

module.exports = {
  canClientAccessCaseChat,
  hasApprovedCitizenClaim,
  isCitizenHostedCase
};
