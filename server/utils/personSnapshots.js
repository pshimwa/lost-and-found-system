function cleanString(value) {
  if (value === undefined || value === null) {
    return null;
  }

  const normalized = String(value).trim();
  return normalized ? normalized : null;
}

function cleanNumber(value) {
  if (value === undefined || value === null || value === '') {
    return null;
  }

  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

function parseSnapshot(value) {
  if (!value) {
    return null;
  }

  if (typeof value === 'object') {
    return normalizeSnapshot(value);
  }

  if (typeof value === 'string') {
    try {
      return normalizeSnapshot(JSON.parse(value));
    } catch (_error) {
      return null;
    }
  }

  return null;
}

function normalizeSnapshot(value) {
  if (!value || typeof value !== 'object') {
    return null;
  }

  const snapshot = {
    name: cleanString(value.name),
    phone: cleanString(value.phone),
    email: cleanString(value.email),
    note: cleanString(value.note),
    source: cleanString(value.source),
    source_label: cleanString(value.source_label),
    reference_code: cleanString(value.reference_code),
    claim_id: cleanNumber(value.claim_id),
    registry_person_id: cleanNumber(value.registry_person_id),
    lost_case_id: cleanNumber(value.lost_case_id),
    user_id: cleanNumber(value.user_id)
  };

  const hasValue = Object.values(snapshot).some((entry) => entry !== null);
  return hasValue ? snapshot : null;
}

function serializeSnapshot(value) {
  const normalized = normalizeSnapshot(value);
  return normalized ? JSON.stringify(normalized) : null;
}

function buildRegistrySnapshot(person, extras = {}) {
  return normalizeSnapshot({
    name: person?.full_name,
    phone: person?.phone,
    email: person?.email,
    source: extras.source || 'REGISTRY',
    source_label: extras.source_label || 'Registry Match',
    reference_code: extras.reference_code,
    note: extras.note,
    registry_person_id: extras.registry_person_id || person?.id
  });
}

function buildClaimSnapshot(claim, extras = {}) {
  return normalizeSnapshot({
    name: claim?.claimer_name,
    phone: claim?.claimer_phone,
    email: claim?.claimer_email,
    source: extras.source || 'CLAIM',
    source_label: extras.source_label || 'Claimant',
    reference_code: extras.reference_code,
    note: extras.note,
    claim_id: extras.claim_id || claim?.id
  });
}

function buildLostReportSnapshot(lostCase, extras = {}) {
  return normalizeSnapshot({
    name: lostCase?.reporter_name,
    phone: lostCase?.reporter_phone,
    email: lostCase?.reporter_email,
    source: extras.source || 'LOST_REPORT',
    source_label: extras.source_label || 'Lost Report Owner',
    reference_code: extras.reference_code || lostCase?.reference_code,
    note: extras.note,
    lost_case_id: extras.lost_case_id || lostCase?.id
  });
}

function buildUserSnapshot(user, extras = {}) {
  return normalizeSnapshot({
    name: user?.full_name,
    phone: user?.phone,
    email: user?.email,
    source: extras.source || 'STAFF',
    source_label: extras.source_label || 'Recorded By Staff',
    reference_code: extras.reference_code,
    note: extras.note,
    user_id: extras.user_id || user?.id
  });
}

function buildManualSnapshot(payload, extras = {}) {
  return normalizeSnapshot({
    name: payload?.name,
    phone: payload?.phone,
    email: payload?.email,
    source: extras.source || payload?.source || 'MANUAL',
    source_label: extras.source_label || payload?.source_label || 'Manual Entry',
    reference_code: extras.reference_code || payload?.reference_code,
    note: extras.note || payload?.note,
    claim_id: payload?.claim_id,
    registry_person_id: payload?.registry_person_id,
    lost_case_id: payload?.lost_case_id,
    user_id: payload?.user_id
  });
}

module.exports = {
  cleanString,
  parseSnapshot,
  normalizeSnapshot,
  serializeSnapshot,
  buildRegistrySnapshot,
  buildClaimSnapshot,
  buildLostReportSnapshot,
  buildUserSnapshot,
  buildManualSnapshot
};
