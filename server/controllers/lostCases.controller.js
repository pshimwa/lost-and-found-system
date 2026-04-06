const db = require('../config/database');
const { buildReferenceCode } = require('../utils/referenceCode');
const { extractInsertId } = require('../utils/insertId');
const { requireFields, sanitizePagination, isSensitiveItemType } = require('../utils/validators');
const {
  queueFoundCaseMatch,
  queueLostCaseMatch,
  runFoundCaseMatchNow,
  runLostCaseMatchNow
} = require('../services/matchingQueueService');
const {
  cleanString,
  parseDocumentDetails,
  normalizeSensitiveDocumentDetails,
  serializeDocumentDetails,
  validateRequiredSensitiveClaimFields,
  validateSensitiveDocumentNumber
} = require('../utils/documentDetails');
const { parseSnapshot, buildManualSnapshot } = require('../utils/personSnapshots');
const { getLostFoundNameReview } = require('../utils/lostFoundNameReview');
const {
  buildSensitiveDuplicateError,
  findSensitiveDuplicate
} = require('../utils/sensitiveDuplicateGuard');

function comparableValue(value) {
  if (value === undefined || value === null) {
    return null;
  }

  if (typeof value === 'string') {
    return value.trim();
  }

  if (Array.isArray(value)) {
    return value.map(comparableValue);
  }

  if (typeof value === 'object') {
    return Object.keys(value)
      .sort()
      .reduce((result, key) => {
        result[key] = comparableValue(value[key]);
        return result;
      }, {});
  }

  return value;
}

function sameComparableValue(left, right) {
  return JSON.stringify(comparableValue(left)) === JSON.stringify(comparableValue(right));
}

function buildMatchedFoundFinderDetails(row) {
  const parsedFinder = parseSnapshot(row.matched_found_finder_details);
  if (row.matched_found_posted_by_client_id) {
    const location = cleanString(row.matched_found_holder_location_text);
    const note = [cleanString(parsedFinder?.note), location ? `Holding at ${location}` : null]
      .filter(Boolean)
      .join(' | ');
    return buildManualSnapshot(
      {
        name: row.matched_found_posted_by_client_name || parsedFinder?.name || 'Citizen Host',
        phone: row.matched_found_posted_by_client_phone || parsedFinder?.phone,
        email: row.matched_found_posted_by_client_email || parsedFinder?.email,
        note: note || null
      },
      {
        source: 'CITIZEN_HOST',
        source_label: 'Citizen Host'
      }
    );
  }
  return parsedFinder;
}

async function getLostCaseByIdInternal(lostCaseId) {
  const row = await db('lost_cases as lc')
    .leftJoin('found_cases as fc', 'fc.id', 'lc.matched_found_case_id')
    .leftJoin('client_users as poster', 'poster.id', 'fc.posted_by_client_id')
    .leftJoin('users as creator', 'creator.id', 'lc.created_by')
    .select(
      'lc.*',
      'fc.reference_code as matched_found_reference',
      'fc.status as matched_found_status',
      'fc.title as matched_found_title',
      'fc.item_type as matched_found_item_type',
      'fc.document_number as matched_found_document_number',
      'fc.document_details as matched_found_document_details',
      'fc.finder_details as matched_found_finder_details',
      'fc.posted_by_client_id as matched_found_posted_by_client_id',
      'fc.holder_location_text as matched_found_holder_location_text',
      'poster.full_name as matched_found_posted_by_client_name',
      'poster.phone as matched_found_posted_by_client_phone',
      'poster.email as matched_found_posted_by_client_email',
      'creator.full_name as created_by_name'
    )
    .where('lc.id', lostCaseId)
    .first();

  if (!row) {
    return null;
  }

  const matchedFoundFinderDetails = buildMatchedFoundFinderDetails(row);
  const matchReview = row.matched_found_case_id
    ? getLostFoundNameReview(
        {
          item_type: row.matched_found_item_type,
          document_number: row.matched_found_document_number,
          document_details: row.matched_found_document_details,
          finder_details: matchedFoundFinderDetails
        },
        row
      )
    : null;

  return {
    ...row,
    document_details: parseDocumentDetails(row.document_details),
    matched_found_finder_details: matchedFoundFinderDetails,
    matched_found_name_aligned: matchReview ? matchReview.matches : null,
    matched_found_name_warning: matchReview?.warning || null,
    matched_found_name_overlap_tokens: matchReview?.overlapTokens || [],
    matched_found_finder_name: matchedFoundFinderDetails?.name || null
  };
}

async function createLostCase(req, res) {
  try {
    const required = requireFields(req.body, [
      'category',
      'item_type',
      'title',
      'district',
      'sector',
      'reporter_name',
      'reporter_phone'
    ]);

    if (!required.ok) {
      return res.status(400).json({ message: 'Missing required fields', missing: required.missing });
    }

    const category = String(req.body.category).toUpperCase();
    const itemType = String(req.body.item_type).toUpperCase();
    const sensitive = isSensitiveItemType(itemType) || category === 'SENSITIVE_DOCUMENT';
    const normalizedDocument = normalizeSensitiveDocumentDetails(itemType, req.body);
    const missingDocumentFields = sensitive
      ? validateRequiredSensitiveClaimFields(itemType, {
          document_number: normalizedDocument.document_number,
          ...normalizedDocument.details
        })
      : [];

    if (sensitive && !cleanString(normalizedDocument.details.document_names)) {
      missingDocumentFields.push('document_names');
    }

    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: 'Missing required sensitive-document fields',
        missing: missingDocumentFields
      });
    }

    if (sensitive) {
      const documentValidation = validateSensitiveDocumentNumber(
        itemType,
        normalizedDocument.document_number
      );
      if (!documentValidation.ok) {
        return res.status(400).json({ message: documentValidation.message });
      }
    }

    const { lostCaseId, referenceCode } = await db.transaction(async (trx) => {
      const duplicate = await findSensitiveDuplicate(trx, 'lost_cases', {
        itemType,
        documentNumber: normalizedDocument.document_number,
        enabled: sensitive
      });
      if (duplicate) {
        throw buildSensitiveDuplicateError('lost reports', duplicate);
      }

      const insertResult = await trx('lost_cases').insert({
        reference_code: 'PENDING',
        category,
        item_type: itemType,
        document_number: sensitive ? normalizedDocument.document_number : (req.body.document_number || null),
        document_details: sensitive ? serializeDocumentDetails(normalizedDocument.details) : null,
        title: req.body.title,
        description: req.body.description || null,
        district: req.body.district,
        sector: req.body.sector,
        lost_date: req.body.lost_date || null,
        reporter_name: req.body.reporter_name,
        reporter_phone: req.body.reporter_phone,
        reporter_email: req.body.reporter_email || null,
        status: 'OPEN',
        created_by: req.user.id,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      });

      const createdLostCaseId = extractInsertId(insertResult);
      const createdReferenceCode = buildReferenceCode(createdLostCaseId, new Date(), 'RWL');

      await trx('lost_cases')
        .where({ id: createdLostCaseId })
        .update({
          reference_code: createdReferenceCode,
          updated_at: new Date().toISOString()
        });

      return {
        lostCaseId: createdLostCaseId,
        referenceCode: createdReferenceCode
      };
    });

    if (req.audit) {
      await req.audit({
        action: 'LOST_CASE_CREATED',
        details: {
          lost_case_id: lostCaseId,
          reference_code: referenceCode,
          category,
          item_type: itemType
        }
      });
    }

    queueLostCaseMatch(lostCaseId);

    const lostCase = await getLostCaseByIdInternal(lostCaseId);
    return res.status(201).json({
      case: lostCase,
      matching_queued: true
    });
  } catch (error) {
    if (error.statusCode) {
      return res.status(error.statusCode).json({
        message: error.message,
        duplicate_reference_code: error.referenceCode,
        duplicate_id: error.duplicateId
      });
    }
    return res.status(500).json({ message: 'Failed to create lost case', error: error.message });
  }
}

async function listLostCases(req, res) {
  try {
    const pagination = sanitizePagination(req.query);
    const query = db('lost_cases as lc')
      .leftJoin('found_cases as fc', 'fc.id', 'lc.matched_found_case_id')
      .leftJoin('client_users as poster', 'poster.id', 'fc.posted_by_client_id')
      .select(
        'lc.*',
        'fc.reference_code as matched_found_reference',
        'fc.status as matched_found_status',
        'fc.item_type as matched_found_item_type',
        'fc.document_number as matched_found_document_number',
        'fc.document_details as matched_found_document_details',
        'fc.finder_details as matched_found_finder_details',
        'fc.posted_by_client_id as matched_found_posted_by_client_id',
        'fc.holder_location_text as matched_found_holder_location_text',
        'poster.full_name as matched_found_posted_by_client_name',
        'poster.phone as matched_found_posted_by_client_phone',
        'poster.email as matched_found_posted_by_client_email'
      );

    if (req.query.status) {
      query.where('lc.status', req.query.status);
    }
    if (req.query.district) {
      query.where('lc.district', req.query.district);
    }
    if (req.query.sector) {
      query.where('lc.sector', req.query.sector);
    }
    if (req.query.item_type) {
      query.where('lc.item_type', req.query.item_type);
    }
    if (req.query.category) {
      query.where('lc.category', req.query.category);
    }

    const filteredCountQuery = query.clone().clearSelect().count({ count: 'lc.id' }).first();
    const rowsQuery = query
      .clone()
      .orderBy('lc.created_at', 'desc')
      .limit(pagination.pageSize)
      .offset(pagination.offset);

    const [countRow, rows] = await Promise.all([filteredCountQuery, rowsQuery]);
    return res.json({
      data: rows.map((row) => {
        const matchedFoundFinderDetails = buildMatchedFoundFinderDetails(row);
        const matchReview = row.matched_found_case_id
          ? getLostFoundNameReview(
              {
                item_type: row.matched_found_item_type,
                document_number: row.matched_found_document_number,
                document_details: row.matched_found_document_details,
                finder_details: matchedFoundFinderDetails
              },
              row
            )
          : null;

        return {
          ...row,
          document_details: parseDocumentDetails(row.document_details),
          matched_found_finder_details: matchedFoundFinderDetails,
          matched_found_name_aligned: matchReview ? matchReview.matches : null,
          matched_found_name_warning: matchReview?.warning || null,
          matched_found_name_overlap_tokens: matchReview?.overlapTokens || [],
          matched_found_finder_name: matchedFoundFinderDetails?.name || null
        };
      }),
      meta: {
        page: pagination.page,
        pageSize: pagination.pageSize,
        total: Number(countRow?.count || 0)
      }
    });
  } catch (error) {
    return res.status(500).json({ message: 'Failed to list lost cases', error: error.message });
  }
}

async function getLostCaseById(req, res) {
  try {
    const lostCaseId = Number(req.params.id);
    const lostCase = await getLostCaseByIdInternal(lostCaseId);
    if (!lostCase) {
      return res.status(404).json({ message: 'Lost case not found' });
    }

    return res.json(lostCase);
  } catch (error) {
    return res.status(500).json({ message: 'Failed to fetch lost case', error: error.message });
  }
}

async function updateLostCase(req, res) {
  try {
    const lostCaseId = Number(req.params.id);
    const existing = await db('lost_cases').where({ id: lostCaseId }).first();
    if (!existing) {
      return res.status(404).json({ message: 'Lost case not found' });
    }

    if (['RESOLVED', 'ARCHIVED'].includes(String(existing.status || '').toUpperCase())) {
      return res.status(400).json({
        message: 'Resolved or archived lost reports cannot be edited.'
      });
    }

    if (existing.matched_found_case_id) {
      const activeClaims = await db('claims')
        .where({ case_id: existing.matched_found_case_id })
        .whereNot({ status: 'REJECTED' });

      if (activeClaims.length > 0) {
        return res.status(400).json({
          message: 'This lost report is linked to a case with active claims. Clear the claims first, then edit and resubmit.'
        });
      }
    }

    const nextCategory = String(req.body.category || existing.category || '').toUpperCase();
    const nextItemType = String(req.body.item_type || existing.item_type || '').toUpperCase();
    const nextSensitive = isSensitiveItemType(nextItemType) || nextCategory === 'SENSITIVE_DOCUMENT';
    const normalizedDocument = nextSensitive
      ? normalizeSensitiveDocumentDetails(nextItemType, {
          document_number: req.body.document_number ?? existing.document_number,
          document_details: req.body.document_details ?? existing.document_details
        })
      : {
          document_number: req.body.document_number ?? existing.document_number ?? null,
          details: {}
        };

    const missingDocumentFields = nextSensitive
      ? validateRequiredSensitiveClaimFields(nextItemType, {
          document_number: normalizedDocument.document_number,
          ...normalizedDocument.details
        })
      : [];

    if (nextSensitive && !cleanString(normalizedDocument.details.document_names)) {
      missingDocumentFields.push('document_names');
    }

    if (missingDocumentFields.length > 0) {
      return res.status(400).json({
        message: 'Missing required sensitive-document fields',
        missing: missingDocumentFields
      });
    }

    if (nextSensitive) {
      const documentValidation = validateSensitiveDocumentNumber(
        nextItemType,
        normalizedDocument.document_number
      );
      if (!documentValidation.ok) {
        return res.status(400).json({ message: documentValidation.message });
      }
    }

    const updatePayload = {
      category: nextCategory,
      item_type: nextItemType,
      title: req.body.title ?? existing.title,
      description: req.body.description ?? existing.description,
      district: req.body.district ?? existing.district,
      sector: req.body.sector ?? existing.sector,
      lost_date: req.body.lost_date ?? existing.lost_date,
      reporter_name: req.body.reporter_name ?? existing.reporter_name,
      reporter_phone: req.body.reporter_phone ?? existing.reporter_phone,
      reporter_email: req.body.reporter_email ?? existing.reporter_email,
      document_number: normalizedDocument.document_number,
      document_details: nextSensitive ? serializeDocumentDetails(normalizedDocument.details) : null,
      updated_at: new Date().toISOString()
    };

    const matchingChanged =
      !sameComparableValue(existing.category, updatePayload.category) ||
      !sameComparableValue(existing.item_type, updatePayload.item_type) ||
      !sameComparableValue(existing.document_number, updatePayload.document_number) ||
      !sameComparableValue(parseDocumentDetails(existing.document_details), nextSensitive ? normalizedDocument.details : {}) ||
      !sameComparableValue(existing.title, updatePayload.title) ||
      !sameComparableValue(existing.description, updatePayload.description) ||
      !sameComparableValue(existing.district, updatePayload.district) ||
      !sameComparableValue(existing.sector, updatePayload.sector) ||
      !sameComparableValue(existing.lost_date, updatePayload.lost_date);

    const resetMatching = matchingChanged &&
      ['OPEN', 'MATCHED', 'NOTIFIED'].includes(String(existing.status || '').toUpperCase());

    await db.transaction(async (trx) => {
      const duplicate = await findSensitiveDuplicate(trx, 'lost_cases', {
        itemType: nextItemType,
        documentNumber: normalizedDocument.document_number,
        excludeId: lostCaseId,
        enabled: nextSensitive
      });
      if (duplicate) {
        throw buildSensitiveDuplicateError('lost reports', duplicate);
      }

      if (resetMatching && existing.matched_found_case_id) {
        const linkedFoundCase = await trx('found_cases')
          .where({ id: existing.matched_found_case_id })
          .whereNull('deleted_at')
          .first();

        if (linkedFoundCase) {
          await trx('found_cases')
            .where({ id: linkedFoundCase.id })
            .update({
              matched_lost_case_id: null,
              last_notified_details: null,
              status: linkedFoundCase.matched_person_id ? 'MATCHED' : 'UNMATCHED',
              updated_at: new Date().toISOString()
            });
        }
      }

      await trx('lost_cases')
        .where({ id: lostCaseId })
        .update({
          ...updatePayload,
          ...(resetMatching
            ? {
                matched_found_case_id: null,
                status: 'OPEN',
                notified_at: null
              }
            : {})
        });
    });

    if (req.audit) {
      await req.audit({
        action: 'LOST_CASE_UPDATED',
        details: {
          lost_case_id: lostCaseId,
          fields: Object.keys(updatePayload),
          matching_reset: resetMatching
        }
      });
    }

    const immediateMatchingRuns = [runLostCaseMatchNow(lostCaseId)];
    if (resetMatching && existing.matched_found_case_id) {
      immediateMatchingRuns.push(runFoundCaseMatchNow(existing.matched_found_case_id));
    }
    const immediateMatchingResults = await Promise.allSettled(immediateMatchingRuns);

    queueLostCaseMatch(lostCaseId);
    if (resetMatching && existing.matched_found_case_id) {
      queueFoundCaseMatch(existing.matched_found_case_id);
    }

    const immediateMatchingFailed = immediateMatchingResults.some(
      (result) => result.status === 'rejected'
    );
    if (immediateMatchingFailed) {
      for (const result of immediateMatchingResults) {
        if (result.status === 'rejected') {
          console.error('Immediate lost-case rematch failed:', result.reason);
        }
      }
    }

    const lostCase = await getLostCaseByIdInternal(lostCaseId);
    return res.json({
      case: lostCase,
      matching_queued: true,
      matching_reset: resetMatching,
      matching_processed_immediately: !immediateMatchingFailed
    });
  } catch (error) {
    if (error.statusCode) {
      return res.status(error.statusCode).json({
        message: error.message,
        duplicate_reference_code: error.referenceCode,
        duplicate_id: error.duplicateId
      });
    }
    return res.status(500).json({ message: 'Failed to update lost case', error: error.message });
  }
}

async function uploadLostCasePhoto(req, res) {
  try {
    const lostCaseId = Number(req.params.id);
    const lostCase = await db('lost_cases').where({ id: lostCaseId }).first();
    if (!lostCase) {
      return res.status(404).json({ message: 'Lost case not found' });
    }

    if (!req.file) {
      return res.status(400).json({ message: 'No file uploaded. Expected field: photo' });
    }

    const relativePath = req.file.path.replace(/\\/g, '/');
    await db('lost_cases').where({ id: lostCaseId }).update({
      photo_path: relativePath,
      updated_at: new Date().toISOString()
    });

    if (req.audit) {
      await req.audit({
        action: 'LOST_CASE_PHOTO_UPLOADED',
        details: {
          lost_case_id: lostCaseId,
          path: relativePath
        }
      });
    }

    queueLostCaseMatch(lostCaseId);

    return res.status(201).json({
      lost_case_id: lostCaseId,
      photo_path: relativePath
    });
  } catch (error) {
    return res.status(500).json({ message: 'Lost case photo upload failed', error: error.message });
  }
}

module.exports = {
  createLostCase,
  listLostCases,
  getLostCaseById,
  updateLostCase,
  uploadLostCasePhoto
};
