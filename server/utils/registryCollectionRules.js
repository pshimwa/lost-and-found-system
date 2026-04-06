const {
  cleanString,
  normalizeDateOnly,
  normalizeDrivingCategories,
  normalizeDocumentNumber,
  parseDocumentDetails
} = require('./documentDetails');

const CHARSETS = new Set(['NUMERIC_ONLY', 'ALPHANUMERIC']);

const DEFAULT_RULES_BY_TYPE = {
  NATIONAL_ID: {
    document_number_max_length: 16,
    document_number_charset: 'NUMERIC_ONLY',
    requires_passport_expiry: false,
    requires_driving_categories: false,
    requires_bank_account_number: false,
    bank_account_number_max_length: null
  },
  PASSPORT: {
    document_number_max_length: 9,
    document_number_charset: 'ALPHANUMERIC',
    requires_passport_expiry: true,
    requires_driving_categories: false,
    requires_bank_account_number: false,
    bank_account_number_max_length: null
  },
  DRIVING_LICENCE: {
    document_number_max_length: 16,
    document_number_charset: 'ALPHANUMERIC',
    requires_passport_expiry: false,
    requires_driving_categories: true,
    requires_bank_account_number: false,
    bank_account_number_max_length: null
  },
  BANK_CARD: {
    document_number_max_length: 19,
    document_number_charset: 'NUMERIC_ONLY',
    requires_passport_expiry: false,
    requires_driving_categories: false,
    requires_bank_account_number: true,
    bank_account_number_max_length: 16
  },
  STUDENT_CARD: {
    document_number_max_length: 20,
    document_number_charset: 'ALPHANUMERIC',
    requires_passport_expiry: false,
    requires_driving_categories: false,
    requires_bank_account_number: false,
    bank_account_number_max_length: null
  }
};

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

function parseNullablePositiveInteger(value, fallback = null) {
  if (value === undefined || value === null || value === '') {
    return fallback;
  }
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed <= 0) {
    return Number.NaN;
  }
  return parsed;
}

function baseRulesForType(itemType) {
  return DEFAULT_RULES_BY_TYPE[String(itemType || '').toUpperCase()] || {
    document_number_max_length: 50,
    document_number_charset: 'ALPHANUMERIC',
    requires_passport_expiry: false,
    requires_driving_categories: false,
    requires_bank_account_number: false,
    bank_account_number_max_length: null
  };
}

function normalizeCollectionRules(collectionOrRules = {}, explicitItemType = null) {
  const itemType = String(
    explicitItemType ||
      collectionOrRules.item_type ||
      collectionOrRules.itemType ||
      ''
  ).toUpperCase();
  const defaults = baseRulesForType(itemType);

  const documentNumberCharset = String(
    collectionOrRules.document_number_charset ||
      collectionOrRules.documentNumberCharset ||
      defaults.document_number_charset
  ).toUpperCase();

  return {
    item_type: itemType,
    document_number_max_length: parseNullablePositiveInteger(
      collectionOrRules.document_number_max_length ?? collectionOrRules.documentNumberMaxLength,
      defaults.document_number_max_length
    ),
    document_number_charset: CHARSETS.has(documentNumberCharset)
      ? documentNumberCharset
      : defaults.document_number_charset,
    requires_passport_expiry: itemType === 'PASSPORT'
      ? parseBooleanInput(
          collectionOrRules.requires_passport_expiry ?? collectionOrRules.requiresPassportExpiry,
          defaults.requires_passport_expiry
        )
      : false,
    requires_driving_categories: itemType === 'DRIVING_LICENCE'
      ? parseBooleanInput(
          collectionOrRules.requires_driving_categories ?? collectionOrRules.requiresDrivingCategories,
          defaults.requires_driving_categories
        )
      : false,
    requires_bank_account_number: itemType === 'BANK_CARD'
      ? parseBooleanInput(
          collectionOrRules.requires_bank_account_number ?? collectionOrRules.requiresBankAccountNumber,
          defaults.requires_bank_account_number
        )
      : false,
    bank_account_number_max_length: itemType === 'BANK_CARD'
      ? parseNullablePositiveInteger(
          collectionOrRules.bank_account_number_max_length ?? collectionOrRules.bankAccountNumberMaxLength,
          defaults.bank_account_number_max_length
        )
      : null
  };
}

function buildCollectionRuleUpdates(itemType, payload = {}, existingCollection = null) {
  return normalizeCollectionRules(
    existingCollection
      ? {
          ...normalizeCollectionRules(existingCollection, itemType),
          ...payload,
          item_type: itemType
        }
      : {
          ...payload,
          item_type: itemType
        },
    itemType
  );
}

function validateCollectionRuleConfig(rules) {
  const errors = [];

  if (!Number.isInteger(rules.document_number_max_length) || rules.document_number_max_length <= 0) {
    errors.push('document_number_max_length must be a positive whole number');
  }

  if (!CHARSETS.has(String(rules.document_number_charset || '').toUpperCase())) {
    errors.push('document_number_charset must be NUMERIC_ONLY or ALPHANUMERIC');
  }

  if (rules.requires_bank_account_number) {
    if (!Number.isInteger(rules.bank_account_number_max_length) || rules.bank_account_number_max_length <= 0) {
      errors.push('bank_account_number_max_length must be a positive whole number when bank number matching is enabled');
    }
  }

  return errors;
}

function validateDocumentNumberAgainstCollection(documentNumber, collectionOrRules) {
  const rules = normalizeCollectionRules(collectionOrRules);
  const normalized = normalizeDocumentNumber(documentNumber);

  if (!normalized) {
    return {
      ok: false,
      message: 'Document number is required.'
    };
  }

  if (rules.document_number_charset === 'NUMERIC_ONLY' && !/^\d+$/.test(normalized)) {
    return {
      ok: false,
      message: 'Document number must contain digits only.'
    };
  }

  if (rules.document_number_charset === 'ALPHANUMERIC' && !/^[A-Z0-9]+$/.test(normalized)) {
    return {
      ok: false,
      message: 'Document number must contain only letters and numbers.'
    };
  }

  if (rules.document_number_max_length && normalized.length > rules.document_number_max_length) {
    return {
      ok: false,
      message: `Document number must be at most ${rules.document_number_max_length} characters.`
    };
  }

  return {
    ok: true,
    message: null
  };
}

function normalizeRegistryEntryDocumentDetails(itemType, payload = {}) {
  const normalizedType = String(itemType || '').toUpperCase();
  const rawDetails = parseDocumentDetails(payload.document_details);
  const merged = {
    ...rawDetails,
    ...payload
  };

  switch (normalizedType) {
    case 'PASSPORT':
      return {
        expiry_date: normalizeDateOnly(merged.expiry_date)
      };
    case 'DRIVING_LICENCE':
      return {
        categories: normalizeDrivingCategories(merged.categories)
      };
    case 'BANK_CARD':
      return {
        bank_account_number: cleanString(merged.bank_account_number)
      };
    case 'STUDENT_CARD':
      return {
        institution_name: cleanString(merged.institution_name)
      };
    default:
      return {};
  }
}

function validateRegistryEntryDocumentDetails(itemType, details, collectionOrRules) {
  const rules = normalizeCollectionRules(collectionOrRules, itemType);
  const normalizedType = String(itemType || '').toUpperCase();
  const missing = [];

  if (normalizedType === 'PASSPORT' && rules.requires_passport_expiry && !cleanString(details.expiry_date)) {
    missing.push('expiry_date');
  }

  if (normalizedType === 'DRIVING_LICENCE' && rules.requires_driving_categories && normalizeDrivingCategories(details.categories).length === 0) {
    missing.push('categories');
  }

  if (normalizedType === 'BANK_CARD' && rules.requires_bank_account_number) {
    const bankNumber = cleanString(details.bank_account_number);
    if (!bankNumber) {
      missing.push('bank_account_number');
    } else if (rules.bank_account_number_max_length && bankNumber.length > rules.bank_account_number_max_length) {
      missing.push(`bank_account_number:max:${rules.bank_account_number_max_length}`);
    }
  }

  return missing;
}

function registryDetailsMatch(itemType, expectedDetails = {}, registryDetails = {}, collectionOrRules = null) {
  const normalizedType = String(itemType || '').toUpperCase();
  const rules = normalizeCollectionRules(collectionOrRules, itemType);

  if (normalizedType === 'PASSPORT' && rules.requires_passport_expiry) {
    return normalizeDateOnly(expectedDetails.expiry_date) === normalizeDateOnly(registryDetails.expiry_date);
  }

  if (normalizedType === 'DRIVING_LICENCE' && rules.requires_driving_categories) {
    const left = normalizeDrivingCategories(expectedDetails.categories);
    const right = normalizeDrivingCategories(registryDetails.categories);
    return left.length > 0 && left.length === right.length && left.every((value, index) => value === right[index]);
  }

  if (normalizedType === 'BANK_CARD' && rules.requires_bank_account_number) {
    return cleanString(expectedDetails.bank_account_number) === cleanString(registryDetails.bank_account_number);
  }

  return true;
}

module.exports = {
  DEFAULT_RULES_BY_TYPE,
  normalizeCollectionRules,
  buildCollectionRuleUpdates,
  validateCollectionRuleConfig,
  validateDocumentNumberAgainstCollection,
  normalizeRegistryEntryDocumentDetails,
  validateRegistryEntryDocumentDetails,
  registryDetailsMatch
};
