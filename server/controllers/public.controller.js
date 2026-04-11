const db = require('../config/database');
const { requestOtp, verifyOtp } = require('../services/otpService');
const { maskDocument } = require('../utils/maskDocument');
const { isSensitiveItemType, requireFields } = require('../utils/validators');
const { STRICT_APPROVAL_ITEM_TYPES } = require('../utils/constants');
const {
  ensurePublicBlurPhoto,
  resolveStoredPhotoPath
} = require('../services/publicPhotoService');
const {
  cleanString,
  normalizeDocumentNumber,
  parseDocumentDetails,
  compareSensitiveClaim,
  validateRequiredSensitiveClaimFields
} = require('../utils/documentDetails');
const { supportsCaseFreeze } = require('../utils/freezeSupport');
const { findRegistryMatch } = require('../services/matchingService');

function normalizeClaimIdentity(name, phone) {
  return {
    name: String(name || '').trim().toLowerCase(),
    phone: String(phone || '').replace(/\s+/g, '')
  };
}

function isDifferentClaimant(claim, claimant) {
  const existing = normalizeClaimIdentity(claim.claimer_name, claim.claimer_phone);
  return existing.phone !== claimant.phone || existing.name !== claimant.name;
}

function parseProofAnswers(value) {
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
    } catch (_) {
      return {};
    }
  }

  return {};
}

function requiresPublicOtp(caseRow) {
  return String(caseRow.item_type || '').toUpperCase() === 'NATIONAL_ID';
}

function applyVisiblePublicCaseScope(query, freezeSupported) {
  query.whereNull('deleted_at').whereNotIn('status', ['RESOLVED', 'ARCHIVED']);
  if (freezeSupported) {
    query.where((builder) => builder.whereNull('is_frozen').orWhere('is_frozen', 0));
  }
  return query;
}

function isFrozenCase(caseRow) {
  const value = caseRow?.is_frozen;
  if (value === undefined || value === null || value === '') {
    return false;
  }
  if (typeof value === 'boolean') {
    return value;
  }
  if (typeof value === 'number') {
    return value !== 0;
  }
  return ['true', '1', 'yes', 'on'].includes(String(value).trim().toLowerCase());
}

function toPublicCase(caseRow) {
  const sensitive =
    String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' ||
    isSensitiveItemType(caseRow.item_type);

  return {
    id: caseRow.id,
    reference_code: caseRow.reference_code,
    category: caseRow.category,
    item_type: caseRow.item_type,
    document_number: sensitive ? maskDocument(caseRow.document_number || '') : null,
    title: caseRow.title,
    description: caseRow.description,
    district: caseRow.district,
    sector: caseRow.sector,
    status: caseRow.status,
    pickup_point_name: caseRow.pickup_point_name,
    found_date: caseRow.found_date,
    posted_by_client_id: caseRow.posted_by_client_id || null,
    holder_location_text: sensitive ? null : (caseRow.holder_location_text || null),
    collection_id: caseRow.collection_id || null,
    collection_rules: caseRow.collection_id
      ? {
          document_number_max_length: caseRow.document_number_max_length,
          document_number_charset: caseRow.document_number_charset,
          requires_passport_expiry: Boolean(caseRow.requires_passport_expiry),
          requires_driving_categories: Boolean(caseRow.requires_driving_categories),
          requires_bank_account_number: Boolean(caseRow.requires_bank_account_number),
          bank_account_number_max_length: caseRow.bank_account_number_max_length
        }
      : null,
    photo_path: caseRow.photo_path
      ? (sensitive ? `/public/cases/${caseRow.id}/photo` : caseRow.photo_path)
      : null
  };
}

async function listRecentCases(req, res) {
  try {
    const limit = Math.min(Math.max(Number(req.query.limit || 12), 1), 50);
    const freezeSupported = await supportsCaseFreeze();
    const rows = await applyVisiblePublicCaseScope(
      db('found_cases as fc')
        .leftJoin('registry_collections as rc', 'rc.id', 'fc.collection_id')
        .select(
          'fc.*',
          'rc.document_number_max_length',
          'rc.document_number_charset',
          'rc.requires_passport_expiry',
          'rc.requires_driving_categories',
          'rc.requires_bank_account_number',
          'rc.bank_account_number_max_length'
        ),
      freezeSupported
    )
      .orderBy('fc.created_at', 'desc')
      .limit(limit);

    return res.json(rows.map(toPublicCase));
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load recent cases', error: error.message });
  }
}

// Province → districts mapping (mirrors rwanda_locations.dart)
const kRwandaProvinces = {
  KIGALI: ['Gasabo', 'Kicukiro', 'Nyarugenge'],
  NORTHERN: ['Burera', 'Gakenke', 'Gicumbi', 'Musanze', 'Rulindo'],
  SOUTHERN: ['Gisagara', 'Huye', 'Kamonyi', 'Muhanga', 'Nyamagabe', 'Nyanza', 'Nyaruguru', 'Ruhango'],
  EASTERN: ['Bugesera', 'Gatsibo', 'Kayonza', 'Kirehe', 'Ngoma', 'Nyagatare', 'Rwamagana'],
  WESTERN: ['Karongi', 'Ngororero', 'Nyabihu', 'Nyamasheke', 'Rubavu', 'Rusizi', 'Rutsiro']
};

async function searchCases(req, res) {
  try {
    const {
      document_number: documentNumber,
      reference_code: referenceCode,
      q,
      category,
      province,
      district,
      item_type: itemType,
      status
    } = req.query;

    const hasSearchTerm = Boolean(documentNumber || referenceCode || q);
    const hasFilters = Boolean(category || province || district || itemType || status);

    if (!hasSearchTerm && !hasFilters) {
      return res.status(400).json({
        message: 'Provide a search term or at least one filter'
      });
    }

    const freezeSupported = await supportsCaseFreeze();
    const query = applyVisiblePublicCaseScope(
      db('found_cases as fc')
        .leftJoin('registry_collections as rc', 'rc.id', 'fc.collection_id')
        .select(
          'fc.*',
          'rc.document_number_max_length',
          'rc.document_number_charset',
          'rc.requires_passport_expiry',
          'rc.requires_driving_categories',
          'rc.requires_bank_account_number',
          'rc.bank_account_number_max_length'
        ),
      freezeSupported
    );

    if (category) {
      query.where('category', String(category).toUpperCase());
    }
    if (province && !district) {
      const provinceKey = String(province).toUpperCase();
      const provinceDistricts = kRwandaProvinces[provinceKey];
      if (provinceDistricts && provinceDistricts.length > 0) {
        query.whereIn('district', provinceDistricts);
      }
    }
    if (district) {
      query.where('district', district);
    }
    if (itemType) {
      query.where('fc.item_type', String(itemType).toUpperCase());
    }
    if (status) {
      query.where('fc.status', String(status).toUpperCase());
    }

    if (hasSearchTerm) {
      query.andWhere((builder) => {
        if (documentNumber) {
          builder.orWhere('fc.document_number', documentNumber);
        }
        if (referenceCode) {
          builder.orWhere('fc.reference_code', referenceCode);
        }
        if (q) {
          builder
            .orWhere('fc.title', 'like', `%${q}%`)
            .orWhere('fc.description', 'like', `%${q}%`);
        }
      });
    }

    const rows = await query.orderBy('fc.created_at', 'desc').limit(50);
    return res.json(rows.map(toPublicCase));
  } catch (error) {
    return res.status(500).json({ message: 'Search failed', error: error.message });
  }
}

async function getPublicCasePhoto(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseQuery = db('found_cases')
      .where({ id: caseId })
      .whereNull('deleted_at')
      .whereNotIn('status', ['RESOLVED', 'ARCHIVED']);
    if (await supportsCaseFreeze()) {
      caseQuery.where((builder) => builder.whereNull('is_frozen').orWhere('is_frozen', 0));
    }
    const caseRow = await caseQuery.first();

    if (!caseRow?.photo_path) {
      return res.status(404).json({ message: 'Photo not found' });
    }

    const sensitive =
      String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' ||
      isSensitiveItemType(caseRow.item_type);

    const photo = sensitive
      ? await ensurePublicBlurPhoto(caseRow.photo_path)
      : {
          absolutePath: resolveStoredPhotoPath(caseRow.photo_path)
        };

    if (!photo?.absolutePath) {
      return res.status(404).json({ message: 'Photo not found' });
    }

    res.set('Cache-Control', 'public, max-age=3600');
    return res.sendFile(photo.absolutePath);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load photo', error: error.message });
  }
}

async function submitClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }
    if (isFrozenCase(caseRow)) {
      return res.status(403).json({ message: 'This item is not available for public claims.' });
    }

    const required = requireFields(req.body, ['claimer_name']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const sensitive =
      String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' ||
      isSensitiveItemType(caseRow.item_type);

    if (!sensitive && caseRow.posted_by_client_id) {
      return res.status(403).json({
        message: 'This citizen-held item requires an account claim. Sign in first and submit your ownership details.'
      });
    }

    const requiresOtp = requiresPublicOtp(caseRow);
    let otpEligible = false;
    const proofAnswers = req.body.proof_answers && typeof req.body.proof_answers === 'object'
      ? req.body.proof_answers
      : {};
    const normalizedItemType = String(caseRow.item_type || '').toUpperCase();
    const normalizedDocumentDetails = parseDocumentDetails(caseRow.document_details);
    const collection = caseRow.collection_id
      ? await db('registry_collections').where({ id: caseRow.collection_id }).first()
      : null;

    let claimerPhone = cleanString(req.body.claimer_phone) || '';
    let otpResult = null;
    let immediateStatus = 'CLAIM_SUBMITTED';
    let immediateClaimStatus = 'PENDING';
    let matchedRegistryPerson = null;

    if (!sensitive && !claimerPhone) {
      return res.status(400).json({ message: 'claimer_phone is required for general-item claims' });
    }

    if (sensitive) {
      const missingProof = validateRequiredSensitiveClaimFields(normalizedItemType, proofAnswers, {
        collectionRules: collection
      });
      if (missingProof.length > 0) {
        return res.status(400).json({
          message: 'Missing required verification fields',
          missing: missingProof
        });
      }

      if (!compareSensitiveClaim(caseRow, proofAnswers, { collectionRules: collection })) {
        return res.status(400).json({
          message: 'The provided document details do not match this item.'
        });
      }

      matchedRegistryPerson = await findRegistryMatch(
        normalizeDocumentNumber(proofAnswers.document_number),
        normalizedItemType,
        {
          collectionId: caseRow.collection_id || null,
          documentDetails: proofAnswers
        }
      );

      if (requiresOtp) {
        const registryPerson = matchedRegistryPerson || await db('people_registry')
          .where({
            document_number: normalizeDocumentNumber(proofAnswers.document_number),
            document_type: 'NATIONAL_ID'
          })
          .first();

        if (registryPerson?.phone) {
          claimerPhone = registryPerson.phone;
          otpEligible = true;
        } else {
          immediateStatus = 'CLAIM_SUBMITTED';
          immediateClaimStatus = 'PENDING';
        }
      } else {
        if (STRICT_APPROVAL_ITEM_TYPES.has(normalizedItemType)) {
          immediateStatus = 'VERIFIED';
          immediateClaimStatus = 'PENDING';
        } else {
          immediateStatus = 'READY_FOR_PICKUP';
          immediateClaimStatus = 'APPROVED';
        }
      }
    }

    const existingClaims = await db('claims')
      .where({ case_id: caseId })
      .whereNot({ status: 'REJECTED' });

    const claimPayload = {
      case_id: caseId,
      claimer_name: req.body.claimer_name,
      claimer_phone: claimerPhone,
      proof_answers: Object.keys(proofAnswers).length > 0 ? JSON.stringify(proofAnswers) : null,
      otp_verified: otpEligible ? false : (!requiresOtp && sensitive),
      status: immediateClaimStatus,
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    };

    const insertResult = await db('claims').insert(claimPayload);
    const claimId = Array.isArray(insertResult) ? insertResult[0] : insertResult;

    const totalActiveClaims = existingClaims.length + 1;
    const hasCompetingClaim = totalActiveClaims > 1;
    const nextStatus = hasCompetingClaim ? 'ESCALATED' : immediateStatus;

    const foundCaseUpdates = {
      status: nextStatus,
      updated_at: new Date().toISOString()
    };
    if (matchedRegistryPerson && !caseRow.matched_person_id) {
      foundCaseUpdates.matched_person_id = matchedRegistryPerson.id;
    }
    await db('found_cases').where({ id: caseId }).update(foundCaseUpdates);

    if (otpEligible && !hasCompetingClaim) {
      otpResult = await requestOtp({
          phone: claimerPhone,
          context: 'CLAIM_SUBMITTED',
          caseId
        });
    }

    await db('audit_log').insert({
      user_id: null,
      case_id: caseId,
      action: 'CLAIM_SUBMITTED',
      details: JSON.stringify({
        claim_id: claimId,
        conflict_escalated: hasCompetingClaim,
        requires_otp: otpEligible,
        manual_office_verification_required: requiresOtp && !otpEligible,
        matched_registry_person_id: matchedRegistryPerson?.id || null,
        item_type: normalizedItemType,
        document_details: normalizedDocumentDetails
      }),
      ip_address: req.ip,
      timestamp: new Date().toISOString()
    });

    if (hasCompetingClaim) {
      await db('audit_log').insert({
        user_id: null,
        case_id: caseId,
        action: 'CASE_ESCALATED',
        details: JSON.stringify({
          reason: 'Multiple different claimants submitted claims for the same item',
          claim_id: claimId
        }),
        ip_address: req.ip,
        timestamp: new Date().toISOString()
      });
    }

    return res.status(201).json({
      claim_id: claimId,
      otp: otpResult,
      case_status: nextStatus,
      requires_otp: otpEligible && !hasCompetingClaim,
      conflict_escalated: hasCompetingClaim,
      manual_office_verification_required: requiresOtp && !otpEligible
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to submit claim', error: error.message });
  }
}

async function publicOtpRequest(req, res) {
  try {
    const required = requireFields(req.body, ['phone']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const result = await requestOtp({
      phone: req.body.phone,
      context: req.body.context || 'GENERAL',
      caseId: req.body.case_id || null
    });

    return res.json(result);
  } catch (error) {
    return res.status(500).json({ message: 'OTP request failed', error: error.message });
  }
}

async function publicOtpVerify(req, res) {
  try {
    const required = requireFields(req.body, ['code']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    let phone = cleanString(req.body.phone);
    if (!phone && req.body.claim_id) {
      const otpClaim = await db('claims').where({ id: Number(req.body.claim_id) }).first();
      phone = otpClaim?.claimer_phone || null;
    }

    if (!phone) {
      return res.status(400).json({ message: 'phone or claim_id is required for OTP verification' });
    }

    const verification = await verifyOtp({
      phone,
      code: req.body.code
    });

    if (!verification.approved) {
      return res.status(400).json({ message: 'OTP verification failed', otp: verification });
    }

    let caseStatus = null;

    if (req.body.claim_id || req.body.case_id) {
      const claim = req.body.claim_id
        ? await db('claims').where({ id: Number(req.body.claim_id) }).first()
        : await db('claims').where({ case_id: Number(req.body.case_id) }).orderBy('created_at', 'desc').first();

      if (claim) {
        const caseRow = await db('found_cases').where({ id: claim.case_id }).whereNull('deleted_at').first();
        if (isFrozenCase(caseRow)) {
          return res.status(403).json({ message: 'This item is not available for public claims.' });
        }
        const activeClaims = await db('claims')
          .where({ case_id: claim.case_id })
          .whereNot({ status: 'REJECTED' });
        const hasCompetingClaim = activeClaims.length > 1;
        const requiresOtp = requiresPublicOtp(caseRow);

        if (!requiresOtp) {
          return res.status(400).json({
            message: 'OTP verification is only used for National ID claims.'
          });
        }

        caseStatus = hasCompetingClaim ? 'ESCALATED' : 'READY_FOR_PICKUP';

        await db.transaction(async (trx) => {
          await trx('claims').where({ id: claim.id }).update({
            otp_verified: true,
            status: hasCompetingClaim ? 'PENDING' : 'APPROVED',
            updated_at: new Date().toISOString()
          });

          await trx('found_cases').where({ id: claim.case_id }).update({
            status: caseStatus,
            updated_at: new Date().toISOString()
          });
        });

        await db('audit_log').insert({
          user_id: null,
          case_id: claim.case_id,
          action: 'OTP_VERIFIED',
          details: JSON.stringify({
            claim_id: claim.id,
            next_status: caseStatus,
            conflict_escalated: hasCompetingClaim
          }),
          ip_address: req.ip,
          timestamp: new Date().toISOString()
        });

        if (hasCompetingClaim) {
          await db('audit_log').insert({
            user_id: null,
            case_id: claim.case_id,
            action: 'CASE_ESCALATED',
            details: JSON.stringify({
              reason: 'Multiple different claimants verified claims for the same item',
              claim_id: claim.id
            }),
            ip_address: req.ip,
            timestamp: new Date().toISOString()
          });
        }
      }
    }

    return res.json({
      approved: true,
      next_status: caseStatus
    });
  } catch (error) {
    return res.status(500).json({ message: 'OTP verification failed', error: error.message });
  }
}

module.exports = {
  listRecentCases,
  searchCases,
  getPublicCasePhoto,
  submitClaim,
  publicOtpRequest,
  publicOtpVerify
};
