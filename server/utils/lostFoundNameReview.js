const { isSensitiveItemType } = require('./validators');
const { normalizeDocumentNumber, parseDocumentDetails } = require('./documentDetails');
const { parseSnapshot } = require('./personSnapshots');

function normalizeNameTokens(value) {
  return Array.from(new Set(
    String(value || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .toUpperCase()
      .replace(/[^A-Z0-9\s]/g, ' ')
      .split(/\s+/)
      .map((token) => token.trim())
      .filter((token) => token.length >= 2)
  ));
}

function evaluateNameAlignment(leftName, rightName) {
  const leftTokens = normalizeNameTokens(leftName);
  const rightTokens = normalizeNameTokens(rightName);

  if (leftTokens.length === 0 || rightTokens.length === 0) {
    return {
      comparable: false,
      matches: false,
      overlapTokens: []
    };
  }

  const rightSet = new Set(rightTokens);
  const overlapTokens = leftTokens.filter((token) => rightSet.has(token));

  return {
    comparable: true,
    matches: overlapTokens.length > 0,
    overlapTokens
  };
}

function shouldRequireLostFoundNameReview(foundCase, lostCase) {
  const foundDocumentNumber = normalizeDocumentNumber(foundCase?.document_number);
  const lostDocumentNumber = normalizeDocumentNumber(lostCase?.document_number);

  return Boolean(
    isSensitiveItemType(foundCase?.item_type) &&
    isSensitiveItemType(lostCase?.item_type) &&
    foundDocumentNumber &&
    lostDocumentNumber &&
    foundDocumentNumber === lostDocumentNumber
  );
}

function getLostFoundNameReview(foundCase, lostCase) {
  const required = shouldRequireLostFoundNameReview(foundCase, lostCase);
  const foundDetails = parseDocumentDetails(foundCase?.document_details);
  const lostDetails = parseDocumentDetails(lostCase?.document_details);
  const foundSnapshot = parseSnapshot(foundCase?.finder_details);
  const foundName =
    String(foundDetails?.document_names || '').trim() ||
    foundSnapshot?.name ||
    null;
  const lostName =
    String(lostDetails?.document_names || '').trim() ||
    String(lostCase?.reporter_name || '').trim() ||
    null;

  if (!required) {
    return {
      required: false,
      comparable: false,
      matches: true,
      warning: null,
      foundName,
      lostName,
      overlapTokens: []
    };
  }

  const alignment = evaluateNameAlignment(foundName, lostName);
  return {
    required: true,
    comparable: alignment.comparable,
    matches: alignment.matches,
    warning: alignment.matches ? null : 'Names do not match',
    foundName,
    lostName,
    overlapTokens: alignment.overlapTokens
  };
}

module.exports = {
  normalizeNameTokens,
  evaluateNameAlignment,
  getLostFoundNameReview
};
