const db = require('../config/database');
const { requestOtp, verifyOtp } = require('../services/otpService');
const { maskDocument } = require('../utils/maskDocument');
const { isSensitiveItemType, requireFields } = require('../utils/validators');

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

function normalizeDocumentNumber(value) {
  return String(value || '')
    .trim()
    .toUpperCase()
    .replace(/\s+/g, '');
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
    photo_path: sensitive ? null : caseRow.photo_path
  };
}

async function listRecentCases(req, res) {
  try {
    const limit = Math.min(Math.max(Number(req.query.limit || 12), 1), 50);
    const rows = await db('found_cases')
      .select('*')
      .orderBy('created_at', 'desc')
      .limit(limit);

    return res.json(rows.map(toPublicCase));
  } catch (error) {
    return res.status(500).json({ message: 'Failed to load recent cases', error: error.message });
  }
}

async function searchCases(req, res) {
  try {
    const {
      document_number: documentNumber,
      reference_code: referenceCode,
      q,
      category,
      district,
      sector,
      item_type: itemType,
      status
    } = req.query;

    const hasSearchTerm = Boolean(documentNumber || referenceCode || q);
    const hasFilters = Boolean(category || district || sector || itemType || status);

    if (!hasSearchTerm && !hasFilters) {
      return res.status(400).json({
        message: 'Provide a search term or at least one filter'
      });
    }

    const query = db('found_cases').select('*');

    if (category) {
      query.where('category', String(category).toUpperCase());
    }
    if (district) {
      query.where('district', district);
    }
    if (sector) {
      query.where('sector', sector);
    }
    if (itemType) {
      query.where('item_type', String(itemType).toUpperCase());
    }
    if (status) {
      query.where('status', String(status).toUpperCase());
    }

    if (hasSearchTerm) {
      query.andWhere((builder) => {
        if (documentNumber) {
          builder.orWhere('document_number', documentNumber);
        }
        if (referenceCode) {
          builder.orWhere('reference_code', referenceCode);
        }
        if (q) {
          builder
            .orWhere('title', 'like', `%${q}%`)
            .orWhere('description', 'like', `%${q}%`);
        }
      });
    }

    const rows = await query.orderBy('created_at', 'desc').limit(50);
    return res.json(rows.map(toPublicCase));
  } catch (error) {
    return res.status(500).json({ message: 'Search failed', error: error.message });
  }
}

async function submitClaim(req, res) {
  try {
    const caseId = Number(req.params.id);
    const caseRow = await db('found_cases').where({ id: caseId }).first();
    if (!caseRow) {
      return res.status(404).json({ message: 'Case not found' });
    }

    const required = requireFields(req.body, ['claimer_name', 'claimer_phone']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const sensitive =
      String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' ||
      isSensitiveItemType(caseRow.item_type);
    const proofAnswers = req.body.proof_answers && typeof req.body.proof_answers === 'object'
      ? req.body.proof_answers
      : {};

    if (sensitive && !normalizeDocumentNumber(proofAnswers.document_number)) {
      return res.status(400).json({ message: 'Document number is required to claim this sensitive document' });
    }

    const claimant = normalizeClaimIdentity(req.body.claimer_name, req.body.claimer_phone);
    const existingClaims = await db('claims')
      .where({ case_id: caseId })
      .whereNot({ status: 'REJECTED' });
    const hasCompetingClaim = existingClaims.some((claim) => isDifferentClaimant(claim, claimant));

    const claimPayload = {
      case_id: caseId,
      claimer_name: req.body.claimer_name,
      claimer_phone: req.body.claimer_phone,
      proof_answers: Object.keys(proofAnswers).length > 0 ? JSON.stringify(proofAnswers) : null,
      otp_verified: false,
      status: 'PENDING',
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString()
    };

    const insertResult = await db('claims').insert(claimPayload);
    const claimId = Array.isArray(insertResult) ? insertResult[0] : insertResult;

    const nextStatus = hasCompetingClaim ? 'ESCALATED' : 'CLAIM_SUBMITTED';

    await db('found_cases').where({ id: caseId }).update({
      status: nextStatus,
      updated_at: new Date().toISOString()
    });

    const otpResult = await requestOtp({
      phone: req.body.claimer_phone,
      context: 'CLAIM_SUBMITTED',
      caseId
    });

    await db('audit_log').insert({
      user_id: null,
      case_id: caseId,
      action: 'CLAIM_SUBMITTED',
      details: JSON.stringify({ claim_id: claimId, conflict_escalated: hasCompetingClaim }),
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
      conflict_escalated: hasCompetingClaim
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
    const required = requireFields(req.body, ['phone', 'code']);
    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const verification = await verifyOtp({
      phone: req.body.phone,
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
        const caseRow = await db('found_cases').where({ id: claim.case_id }).first();
        const claimant = normalizeClaimIdentity(claim.claimer_name, claim.claimer_phone);
        const activeClaims = await db('claims')
          .where({ case_id: claim.case_id })
          .whereNot({ status: 'REJECTED' });
        const hasCompetingClaim = activeClaims.some((entry) => entry.id !== claim.id && isDifferentClaimant(entry, claimant));
        const sensitive =
          String(caseRow.category || '').toUpperCase() === 'SENSITIVE_DOCUMENT' ||
          isSensitiveItemType(caseRow.item_type);
        const proofAnswers = parseProofAnswers(claim.proof_answers);
        const claimedDocumentNumber = normalizeDocumentNumber(proofAnswers.document_number);
        const caseDocumentNumber = normalizeDocumentNumber(caseRow.document_number);
        const sensitiveDocumentMatch = sensitive && claimedDocumentNumber && caseDocumentNumber && claimedDocumentNumber === caseDocumentNumber;

        caseStatus = hasCompetingClaim
          ? 'ESCALATED'
          : (sensitiveDocumentMatch ? 'READY_FOR_PICKUP' : 'CLAIM_SUBMITTED');

        await db.transaction(async (trx) => {
          await trx('claims').where({ id: claim.id }).update({
            otp_verified: true,
            status: hasCompetingClaim ? 'PENDING' : (sensitiveDocumentMatch ? 'APPROVED' : 'PENDING'),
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
  submitClaim,
  publicOtpRequest,
  publicOtpVerify
};
