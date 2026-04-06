require('dotenv').config({ quiet: true });

const knexConfig = require('../knexfile');
const knex = require('knex')(knexConfig[process.env.NODE_ENV || 'development']);
const { buildReferenceCode } = require('../utils/referenceCode');
const { serializeSnapshot } = require('../utils/personSnapshots');
const { serializeDocumentDetails } = require('../utils/documentDetails');

const now = new Date();

const registryEntries = [
  {
    document_number: '1199000011111111',
    document_type: 'NATIONAL_ID',
    full_name: 'Aline Uwase',
    phone: '+250780100101',
    email: 'aline.uwase.demo@example.com',
  },
  {
    document_number: '1199000011112222',
    document_type: 'NATIONAL_ID',
    full_name: 'Brian Nshimiyimana',
    phone: '+250780100102',
    email: 'brian.nshimiyimana.demo@example.com',
  },
  {
    document_number: '1199000011113333',
    document_type: 'NATIONAL_ID',
    full_name: 'Clarisse Ingabire',
    phone: '+250780100103',
    email: 'clarisse.ingabire.demo@example.com',
  },
  {
    document_number: '1199000011114444',
    document_type: 'NATIONAL_ID',
    full_name: 'Didier Hakizimana',
    phone: '+250780100104',
    email: 'didier.hakizimana.demo@example.com',
  },
  {
    document_number: 'PA7781001',
    document_type: 'PASSPORT',
    full_name: 'Esther Mukamana',
    phone: '+250780100105',
    email: 'esther.mukamana.demo@example.com',
  },
  {
    document_number: 'PA7781002',
    document_type: 'PASSPORT',
    full_name: 'Fabrice Ndayisaba',
    phone: '+250780100106',
    email: 'fabrice.ndayisaba.demo@example.com',
  },
  {
    document_number: 'DL-A100701',
    document_type: 'DRIVING_LICENCE',
    full_name: 'Grace Umutoni',
    phone: '+250780100107',
    email: 'grace.umutoni.demo@example.com',
  },
  {
    document_number: 'DL-B100702',
    document_type: 'DRIVING_LICENCE',
    full_name: 'Jean Claude Niyonsaba',
    phone: '+250780100108',
    email: 'jeanclaude.niyonsaba.demo@example.com',
  },
  {
    document_number: 'STC-440801',
    document_type: 'STUDENT_CARD',
    full_name: 'Kelly Uwera',
    phone: '+250780100109',
    email: 'kelly.uwera.demo@example.com',
  },
  {
    document_number: 'BC-551901',
    document_type: 'BANK_CARD',
    full_name: 'Lionel Mugisha',
    phone: '+250780100110',
    email: 'lionel.mugisha.demo@example.com',
  },
];

const lostCases = [
  {
    category: 'SENSITIVE_DOCUMENT',
    item_type: 'NATIONAL_ID',
    document_number: '1199555500001111',
    document_details: {
      document_names: 'Odette Uwimana',
    },
    title: 'National ID lost near Nyabugogo',
    description: 'Blue national ID holder lost while boarding a bus in Nyabugogo.',
    district: 'Nyarugenge',
    sector: 'Nyakabanda',
    lost_date: '2026-03-20',
    reporter_name: 'Odette Uwimana',
    reporter_phone: '+250781200301',
    reporter_email: 'odette.uwimana.demo@example.com',
    status: 'OPEN',
  },
  {
    category: 'GENERAL_ITEM',
    item_type: 'PHONE',
    document_number: null,
    document_details: null,
    title: 'Black Tecno phone lost at market',
    description: 'Black Tecno Spark phone with cracked back cover lost at Kimironko market.',
    district: 'Gasabo',
    sector: 'Kimironko',
    lost_date: '2026-03-19',
    reporter_name: 'Patrick Tuyisenge',
    reporter_phone: '+250781200302',
    reporter_email: 'patrick.tuyisenge.demo@example.com',
    status: 'OPEN',
  },
  {
    category: 'SENSITIVE_DOCUMENT',
    item_type: 'PASSPORT',
    document_number: 'PA9900444',
    document_details: {
      document_names: 'Sandrine Nyirahabimana',
      expiry_date: '2032-10-04',
    },
    title: 'Passport lost on airport road',
    description: 'Rwandan passport lost in a black sleeve while travelling to the airport.',
    district: 'Kicukiro',
    sector: 'Kanombe',
    lost_date: '2026-03-18',
    reporter_name: 'Sandrine Nyirahabimana',
    reporter_phone: '+250781200303',
    reporter_email: 'sandrine.nyirahabimana.demo@example.com',
    status: 'OPEN',
  },
];

const foundCases = [
  {
    category: 'GENERAL_ITEM',
    item_type: 'BAG',
    document_number: null,
    document_details: null,
    title: 'Brown leather handbag found at bus park',
    description: 'Medium brown leather handbag with metal clasp found on a bench at Remera bus park.',
    district: 'Gasabo',
    sector: 'Remera',
    pickup_point_name: 'Remera Sector Office',
    found_date: '2026-03-21',
    status: 'UNMATCHED',
    inventory_tracking_enabled: true,
    finder_details: {
      name: 'Ange Karake',
      phone: '+250782300401',
      email: 'ange.karake.demo@example.com',
      source: 'FINDER',
      source_label: 'Finder / Brought By',
      note: 'Brought to reception desk by a shop owner.',
    },
  },
  {
    category: 'SENSITIVE_DOCUMENT',
    item_type: 'DRIVING_LICENCE',
    document_number: 'DL-ZX778899',
    document_details: {
      document_names: 'Thierry Munezero',
      categories: ['B', 'C'],
    },
    title: 'Driving licence found near stadium gate',
    description: 'Driving licence found on the pavement outside Amahoro Stadium gate B.',
    district: 'Gasabo',
    sector: 'Kacyiru',
    pickup_point_name: 'Kacyiru Sector Office',
    found_date: '2026-03-22',
    status: 'UNMATCHED',
    inventory_tracking_enabled: true,
    finder_details: {
      name: 'Beatha Umulisa',
      phone: '+250782300402',
      email: 'beatha.umulisa.demo@example.com',
      source: 'FINDER',
      source_label: 'Finder / Brought By',
      note: 'Finder said the licence was under a parked motorcycle.',
    },
  },
];

async function getFirstUserId(trx) {
  const user = await trx('users').select('id').orderBy('id', 'asc').first();
  return user?.id ?? null;
}

async function insertRegistryEntries(trx, userId) {
  const timestamp = new Date().toISOString();
  const payload = registryEntries.map((entry) => ({
    ...entry,
    registered_by: userId,
    source: 'MANUAL',
    created_at: timestamp,
    updated_at: timestamp,
  }));
  await trx('people_registry').insert(payload);
  return payload.length;
}

async function insertLostCases(trx, userId) {
  let inserted = 0;
  for (const entry of lostCases) {
    const createdAt = new Date(now.getTime() + inserted * 60_000).toISOString();
    const insertPayload = {
      category: entry.category,
      item_type: entry.item_type,
      document_number: entry.document_number,
      document_details: entry.document_details
        ? serializeDocumentDetails(entry.document_details)
        : null,
      title: entry.title,
      description: entry.description,
      district: entry.district,
      sector: entry.sector,
      lost_date: entry.lost_date,
      reporter_name: entry.reporter_name,
      reporter_phone: entry.reporter_phone,
      reporter_email: entry.reporter_email,
      status: entry.status,
      matched_found_case_id: null,
      created_by: userId,
      resolved_at: null,
      notified_at: null,
      created_at: createdAt,
      updated_at: createdAt,
      reference_code: 'PENDING',
    };

    const insertResult = await trx('lost_cases').insert(insertPayload);
    const lostCaseId = Array.isArray(insertResult) ? insertResult[0] : insertResult;
    await trx('lost_cases').where({ id: lostCaseId }).update({
      reference_code: buildReferenceCode(lostCaseId, new Date(createdAt), 'RWL'),
      updated_at: createdAt,
    });
    inserted += 1;
  }
  return inserted;
}

async function insertFoundCases(trx, userId, supportsFreeze) {
  let inserted = 0;
  for (const entry of foundCases) {
    const createdAt = new Date(now.getTime() + (lostCases.length + inserted) * 60_000).toISOString();
    const insertPayload = {
      reference_code: 'PENDING',
      category: entry.category,
      item_type: entry.item_type,
      document_number: entry.document_number,
      title: entry.title,
      description: entry.description,
      district: entry.district,
      sector: entry.sector,
      pickup_point_name: entry.pickup_point_name,
      found_date: entry.found_date,
      status: entry.status,
      matched_person_id: null,
      photo_path: null,
      created_by: userId,
      resolved_by: null,
      resolved_at: null,
      created_at: createdAt,
      updated_at: createdAt,
      matched_lost_case_id: null,
      finder_details: serializeSnapshot(entry.finder_details),
      last_notified_details: null,
      resolution_details: null,
      document_details: entry.document_details
        ? serializeDocumentDetails(entry.document_details)
        : null,
      inventory_tracking_enabled: entry.inventory_tracking_enabled,
      deleted_at: null,
      deleted_by: null,
      delete_reason: null,
    };

    if (supportsFreeze) {
      insertPayload.is_frozen = false;
      insertPayload.frozen_by = null;
      insertPayload.frozen_at = null;
      insertPayload.freeze_reason = null;
    }

    const insertResult = await trx('found_cases').insert(insertPayload);
    const caseId = Array.isArray(insertResult) ? insertResult[0] : insertResult;
    await trx('found_cases').where({ id: caseId }).update({
      reference_code: buildReferenceCode(caseId, new Date(createdAt), 'RWF'),
      updated_at: createdAt,
    });

    if (entry.inventory_tracking_enabled) {
      await trx('inventory_ledger').insert({
        case_id: caseId,
        movement_type: 'IN',
        handled_by: userId,
        notes: 'Demo seed inventory entry',
        timestamp: createdAt,
      });
    }

    inserted += 1;
  }
  return inserted;
}

async function main() {
  const supportsFreeze = await knex.schema.hasColumn('found_cases', 'is_frozen');

  const summary = await knex.transaction(async (trx) => {
    const userId = await getFirstUserId(trx);
    const registryCount = await insertRegistryEntries(trx, userId);
    const lostCount = await insertLostCases(trx, userId);
    const foundCount = await insertFoundCases(trx, userId, supportsFreeze);

    return {
      registered_by: userId,
      registry_count: registryCount,
      lost_cases_count: lostCount,
      found_cases_count: foundCount,
      supports_freeze: supportsFreeze,
    };
  });

  console.log(JSON.stringify(summary, null, 2));
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await knex.destroy();
  });
