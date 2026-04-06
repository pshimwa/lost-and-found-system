function cleanString(value) {
  if (value === undefined || value === null) {
    return null;
  }

  const normalized = String(value).trim();
  return normalized ? normalized : null;
}

function normalizeDocumentNumber(value) {
  return String(value || '')
    .trim()
    .toUpperCase()
    .replace(/\s+/g, '');
}

function parseBooleanInput(value, fallback = false) {
  if (value === undefined || value === null || value === '') {
    return fallback;
  }
  if (typeof value === 'boolean') {
    return value;
  }
  if (typeof value === 'number') {
    return value !== 0;
  }
  return ['true', '1', 'yes', 'on'].includes(String(value).trim().toLowerCase());
}

function getCollectionClaimRules(itemType, collectionRules = null) {
  const normalizedType = String(itemType || '').toUpperCase();
  return {
    requiresPassportExpiry: normalizedType === 'PASSPORT'
      ? parseBooleanInput(collectionRules?.requires_passport_expiry, true)
      : false,
    requiresDrivingCategories: normalizedType === 'DRIVING_LICENCE'
      ? parseBooleanInput(collectionRules?.requires_driving_categories, true)
      : false,
    requiresBankAccountNumber: normalizedType === 'BANK_CARD'
      ? parseBooleanInput(collectionRules?.requires_bank_account_number, true)
      : false
  };
}

function validateSensitiveDocumentNumber(itemType, documentNumber) {
  const normalizedType = String(itemType || '').toUpperCase();
  const normalizedNumber = normalizeDocumentNumber(documentNumber);

  if (!normalizedNumber) {
    return {
      ok: false,
      message: 'Document number is required.'
    };
  }

  if (normalizedType === 'NATIONAL_ID' && !/^\d{16}$/.test(normalizedNumber)) {
    return {
      ok: false,
      message: 'National ID must be exactly 16 digits.'
    };
  }

  return {
    ok: true,
    message: null
  };
}

function normalizeDateOnly(value) {
  const raw = cleanString(value);
  if (!raw) {
    return null;
  }

  const parsed = new Date(raw);
  if (Number.isNaN(parsed.getTime())) {
    return null;
  }

  const month = `${parsed.getUTCMonth() + 1}`.padStart(2, '0');
  const day = `${parsed.getUTCDate()}`.padStart(2, '0');
  return `${parsed.getUTCFullYear()}-${month}-${day}`;
}

function normalizeDrivingCategories(value) {
  const items = Array.isArray(value)
    ? value
    : String(value || '')
        .split(',')
        .map((entry) => entry.trim())
        .filter(Boolean);

  const normalized = items
    .map((entry) => String(entry).trim().toUpperCase())
    .filter((entry) => ['A', 'B', 'C', 'D', 'E', 'F'].includes(entry));

  return Array.from(new Set(normalized)).sort();
}

function parseDocumentDetails(value) {
  if (!value) {
    return {};
  }

  if (typeof value === 'object') {
    return value;
  }

  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      return parsed && typeof parsed === 'object' ? parsed : {};
    } catch (_error) {
      return {};
    }
  }

  return {};
}

function normalizeSensitiveDocumentDetails(itemType, payload = {}) {
  const normalizedType = String(itemType || '').toUpperCase();
  const rawDetails = parseDocumentDetails(payload.document_details);
  const merged = {
    ...rawDetails,
    ...payload
  };

  const fallbackDocumentNumber = normalizeDocumentNumber(payload.document_number);
  const documentNames = cleanString(
    merged.document_names ||
      merged.document_name ||
      merged.names_on_document ||
      merged.full_name
  );

  switch (normalizedType) {
    case 'NATIONAL_ID':
      return {
        document_number: fallbackDocumentNumber,
        details: {
          document_names: documentNames
        }
      };
    case 'PASSPORT': {
      const documentNumber = normalizeDocumentNumber(
        merged.passport_number || fallbackDocumentNumber
      );
      return {
        document_number: documentNumber,
        details: {
          document_names: documentNames,
          expiry_date: normalizeDateOnly(merged.expiry_date)
        }
      };
    }
    case 'DRIVING_LICENCE': {
      const documentNumber = normalizeDocumentNumber(
        merged.licence_number || merged.license_number || fallbackDocumentNumber
      );
      return {
        document_number: documentNumber,
        details: {
          document_names: documentNames,
          categories: normalizeDrivingCategories(merged.categories)
        }
      };
    }
    case 'BANK_CARD': {
      const documentNumber = normalizeDocumentNumber(
        merged.card_number || fallbackDocumentNumber
      );
      return {
        document_number: documentNumber,
        details: {
          document_names: documentNames,
          bank_account_number: cleanString(merged.bank_account_number)
        }
      };
    }
    case 'STUDENT_CARD': {
      const documentNumber = normalizeDocumentNumber(
        merged.student_card_number || fallbackDocumentNumber
      );
      return {
        document_number: documentNumber,
        details: {
          document_names: documentNames,
          institution_name: cleanString(merged.institution_name)
        }
      };
    }
    default:
      return {
        document_number: fallbackDocumentNumber,
        details: {
          document_names: documentNames
        }
      };
  }
}

function serializeDocumentDetails(value) {
  return JSON.stringify(value || {});
}

function compareSensitiveClaim(caseRow, proofAnswers, options = {}) {
  const itemType = String(caseRow.item_type || '').toUpperCase();
  const caseDocumentNumber = normalizeDocumentNumber(caseRow.document_number);
  const caseDetails = parseDocumentDetails(caseRow.document_details);
  const claimDocumentNumber = normalizeDocumentNumber(proofAnswers.document_number);
  const claimRules = getCollectionClaimRules(itemType, options.collectionRules);

  if (!claimDocumentNumber || claimDocumentNumber !== caseDocumentNumber) {
    return false;
  }

  switch (itemType) {
    case 'PASSPORT':
      if (!claimRules.requiresPassportExpiry) {
        return true;
      }
      return (
        normalizeDateOnly(proofAnswers.expiry_date) ===
        normalizeDateOnly(caseDetails.expiry_date)
      );
    case 'DRIVING_LICENCE': {
      if (!claimRules.requiresDrivingCategories) {
        return true;
      }
      const caseCategories = normalizeDrivingCategories(caseDetails.categories);
      const claimCategories = normalizeDrivingCategories(proofAnswers.categories);
      return (
        caseCategories.length > 0 &&
        caseCategories.length === claimCategories.length &&
        caseCategories.every((entry, index) => entry === claimCategories[index])
      );
    }
    case 'BANK_CARD':
      if (!claimRules.requiresBankAccountNumber) {
        return true;
      }
      return (
        cleanString(proofAnswers.bank_account_number) ===
        cleanString(caseDetails.bank_account_number)
      );
    case 'STUDENT_CARD':
    case 'NATIONAL_ID':
      return true;
    default:
      return true;
  }
}

function validateRequiredSensitiveClaimFields(itemType, proofAnswers = {}, options = {}) {
  const normalizedType = String(itemType || '').toUpperCase();
  const claimRules = getCollectionClaimRules(normalizedType, options.collectionRules);
  const missing = [];

  if (!cleanString(proofAnswers.document_number)) {
    missing.push('document_number');
  }

  if (claimRules.requiresPassportExpiry && !cleanString(proofAnswers.expiry_date)) {
    missing.push('expiry_date');
  }

  if (
    claimRules.requiresDrivingCategories &&
    normalizeDrivingCategories(proofAnswers.categories).length === 0
  ) {
    missing.push('categories');
  }

  if (
    claimRules.requiresBankAccountNumber &&
    !cleanString(proofAnswers.bank_account_number)
  ) {
    missing.push('bank_account_number');
  }

  return missing;
}

module.exports = {
  cleanString,
  normalizeDocumentNumber,
  validateSensitiveDocumentNumber,
  normalizeDateOnly,
  normalizeDrivingCategories,
  parseDocumentDetails,
  normalizeSensitiveDocumentDetails,
  serializeDocumentDetails,
  compareSensitiveClaim,
  validateRequiredSensitiveClaimFields
};
